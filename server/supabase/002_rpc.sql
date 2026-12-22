-- PROJECT: NEXUS 世界の歴史 オンライン版：サーバー関数（RPC）
-- 001_schema.sql のあとに流す。読み書きはすべてここを通る（security definer）。
-- 返す reason は 4-2 と同じ語（duplicate / busy / locked / invalid）＋ not_member / bad_code / rate_limited / old_build。
-- ゲーム側の対応：scripts/online/fake_supabase.gd が同じ判定をメモリで行う（テスト用）。

-- 記録者の id：'p-' + ユーザーID（ハイフン無し）。ゲームの actor.id と同じ
create or replace function public._actor_id(p_user uuid) returns text
language sql immutable as $$ select 'p-' || replace(p_user::text, '-', '') $$;

-- 歴史の時計：世界を作った時刻からの秒（実時間で進み、だれも遊んでいなくても止まらない）
create or replace function public._world_t(p_world uuid) returns float8
language sql stable security definer set search_path = public as $$
  select extract(epoch from (clock_timestamp() - w.created_at))::float8 from public.worlds w where w.id = p_world;
$$;

-- 表の1行 → ゲームの記録（6-2 の形）
create or replace function public._rec_json(r public.records, p_seed bigint, p_v int) returns jsonb
language sql immutable as $$
  select jsonb_build_object('v', p_v, 'rid', r.rid, 'seq', r.seq, 'world', p_seed,
    'actor', jsonb_build_object('id', r.actor_id, 'name', r.actor_name, 'kind', r.actor_kind),
    'kind', r.kind, 'subject', r.subject, 't', r.t, 'at', r.at, 'data', r.data);
$$;

create or replace function public._res(p_ok boolean, p_reason text, p_rec jsonb default '{}'::jsonb) returns json
language sql immutable as $$ select json_build_object('ok', p_ok, 'reason', p_reason, 'rec', p_rec) $$;

-- 合言葉で世界に入る。同じユーザーは1分に5回まで。p_build が min_build より古いと old_build
create or replace function public.join_world(p_code text, p_name text, p_build int default 0) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare
  uid uuid := auth.uid();
  w public.worlds;
  tries int;
  nm text := left(btrim(coalesce(p_name, '')), 12);
begin
  if uid is null then
    return json_build_object('ok', false, 'reason', 'not_member');
  end if;
  select count(*) into tries from public.join_attempts a where a.user_id = uid and a.at > now() - interval '1 minute';
  if tries >= 5 then
    return json_build_object('ok', false, 'reason', 'rate_limited');
  end if;
  insert into public.join_attempts (user_id) values (uid);
  if nm = '' then
    return json_build_object('ok', false, 'reason', 'invalid');
  end if;
  select * into w from public.worlds x where x.join_code_hash = extensions.crypt(coalesce(p_code, ''), x.join_code_hash) limit 1;
  if not found then
    return json_build_object('ok', false, 'reason', 'bad_code');
  end if;
  if coalesce(p_build, 0) < w.min_build then
    return json_build_object('ok', false, 'reason', 'old_build', 'seed', w.seed, 'v', w.v, 'min_build', w.min_build);
  end if;
  insert into public.members (world_id, user_id, name) values (w.id, uid, nm)
    on conflict (world_id, user_id) do update set name = excluded.name;
  return json_build_object('ok', true, 'reason', '', 'world_id', w.id, 'world_name', w.name, 'seed', w.seed, 'v', w.v,
    'min_build', w.min_build, 'actor_id', public._actor_id(uid), 'name', nm, 't', public._world_t(w.id));
end $$;

-- 歴史の時計（メンバーでなければ null）
create or replace function public.server_now(p_world uuid) returns float8
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_member(p_world) then
    return null;
  end if;
  return public._world_t(p_world);
end $$;

-- 研究中：その対象の study_start のうち、同じ人の study_done / study_yield がまだ後ろに無いもの
create or replace function public._studying(p_world uuid, p_subject text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.records s
    where s.world_id = p_world and s.kind = 'study_start' and s.subject = p_subject
      and not exists (select 1 from public.records e where e.world_id = p_world and e.subject = p_subject
        and e.kind in ('study_done', 'study_yield') and e.actor_id = s.actor_id and e.seq > s.seq));
$$;

create or replace function public._has(p_world uuid, p_kind text, p_subject text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.records r where r.world_id = p_world and r.kind = p_kind and r.subject = p_subject);
$$;

-- 記録を1つ入れる。先着の判定はここ。seq / t / at と記録者はサーバーが付ける。
-- 同じ rid の再送は前の結果（ok と記録）を返す（送信中にゲームを閉じても二重にならない）。
-- rec: {v, build, rid, kind, subject, data}。study_start は data.duration（秒。席・研究所はゲーム側で計算）
create or replace function public.submit(p_world uuid, p_rec jsonb) returns json
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  w public.worlds;
  m public.members;
  r public.records;
  aid text;
  k text := coalesce(p_rec->>'kind', '');
  subj text := coalesce(p_rec->>'subject', '');
  v_rid text := coalesce(p_rec->>'rid', '');
  d jsonb := case when jsonb_typeof(p_rec->'data') = 'object' then p_rec->'data' else '{}'::jsonb end;
  nowt float8;
  dur float8;
begin
  select * into m from public.members x where x.world_id = p_world and x.user_id = uid;
  if not found then
    return public._res(false, 'not_member');
  end if;
  select * into w from public.worlds x where x.id = p_world;
  if coalesce((p_rec->>'v')::int, 0) <> w.v or coalesce((p_rec->>'build')::int, 0) < w.min_build then
    return public._res(false, 'old_build');
  end if;
  -- 同じ世界の書き込みと settle を一列に並べる（数人なので待ちは無視できる）
  perform pg_advisory_xact_lock(hashtextextended(p_world::text, 0));
  aid := public._actor_id(uid);
  if v_rid = '' or char_length(v_rid) > 80 then
    return public._res(false, 'invalid');
  end if;
  select * into r from public.records x where x.world_id = p_world and x.rid = v_rid;
  if found then
    if r.actor_id = aid then
      return public._res(true, '', public._rec_json(r, w.seed, w.v));
    end if;
    return public._res(false, 'invalid');
  end if;
  if k not in ('found', 'study_start', 'route_walked', 'milestone', 'ecology') then
    return public._res(false, 'invalid');
  end if;
  nowt := public._world_t(p_world);
  if k = 'found' then
    if subj = '' then
      return public._res(false, 'invalid');
    end if;
    if public._has(p_world, 'found', subj) then
      return public._res(false, 'duplicate');
    end if;
  elsif k = 'study_start' then
    if not public._has(p_world, 'found', subj) then
      return public._res(false, 'locked');
    end if;
    if public._has(p_world, 'listed', subj) then
      return public._res(false, 'duplicate');
    end if;
    if public._studying(p_world, subj) then
      return public._res(false, 'busy');
    end if;
    if coalesce(jsonb_typeof(d->'duration'), '') <> 'number' then  -- 無い（null）ときも弾く
      return public._res(false, 'invalid');
    end if;
    dur := least(greatest((d->>'duration')::float8, 0), 86400);
    d := jsonb_build_object('ready_t', nowt + dur, 'actor_xp', true, 'duration', dur);
  elsif k = 'route_walked' then
    if not public._has(p_world, 'route_open', subj) then
      return public._res(false, 'locked');
    end if;
    if exists (select 1 from public.records x where x.world_id = p_world and x.kind = 'route_walked' and x.subject = subj and x.actor_id = aid) then
      return public._res(false, 'duplicate');
    end if;
  else
    subj := '';  -- milestone / ecology は subject を持たない（ecology は種 id を持つ）
    if k = 'ecology' then
      subj := coalesce(p_rec->>'subject', '');
    end if;
  end if;
  insert into public.records (world_id, rid, actor_id, actor_name, actor_kind, user_id, kind, subject, t, at, data)
    values (p_world, v_rid, aid, m.name, 'player', uid, k, subj, nowt, extract(epoch from now())::bigint, d)
    returning * into r;
  return public._res(true, '', public._rec_json(r, w.seed, w.v));
end $$;

-- 差分（since_seq より後、最大 500 件）。メンバーでなければ null
create or replace function public.pull(p_world uuid, p_since bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  w public.worlds;
  res jsonb;
begin
  if not public.is_member(p_world) then
    return null;
  end if;
  select * into w from public.worlds x where x.id = p_world;
  select coalesce(jsonb_agg(public._rec_json(r, w.seed, w.v) order by r.seq), '[]'::jsonb) into res
    from (select * from public.records x where x.world_id = p_world and x.seq > coalesce(p_since, 0) order by x.seq limit 500) r;
  return res;
end $$;

-- 期限が来たものを記録する（遊んでいる誰かの pull のたびに呼ぶ。何度呼んでも増えない）。
-- 4-2 の LocalHistoryService._next_due / _fire と同じ条件：
--   研究：study_start の ready_t <= 今 → study_done（研究した人）＋ listed（世界。solver / solver_name / key）。t は ready_t
--   開通：ルートの keys がすべて listed、最後の listed の t + route_open_delay <= 今 → route_open（t はその時刻）
--   施設：開通済みで最初の route_walked の t + facility_delay <= 今 → facility_built（t はその時刻）
-- 返り値：入れた記録の数
create or replace function public.settle(p_world uuid) returns int
language plpgsql security definer set search_path = public as $$
declare
  route_open_delay constant float8 := 120;  -- HistoryData.ROUTE_OPEN_DELAY
  facility_delay constant float8 := 180;    -- HistoryData.FACILITY_DELAY
  w public.worlds;
  s public.records;
  rd public.route_defs;
  nowt float8;
  rt float8;
  n int;
  lt float8;
  ft float8;
  cnt int := 0;
begin
  if not public.is_member(p_world) then
    return 0;
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_world::text, 0));
  select * into w from public.worlds x where x.id = p_world;
  nowt := public._world_t(p_world);
  for s in
    select st.* from public.records st
    where st.world_id = p_world and st.kind = 'study_start' and (st.data->>'ready_t')::float8 <= nowt
      and not exists (select 1 from public.records e where e.world_id = p_world and e.subject = st.subject
        and e.kind in ('study_done', 'study_yield') and e.actor_id = st.actor_id and e.seq > st.seq)
    order by (st.data->>'ready_t')::float8, st.seq
  loop
    rt := (s.data->>'ready_t')::float8;
    insert into public.records (world_id, rid, actor_id, actor_name, actor_kind, user_id, kind, subject, t, at, data)
      values (p_world, format('%s-w%s-done', w.seed, s.seq), s.actor_id, s.actor_name, 'player', s.user_id, 'study_done', s.subject, rt,
        extract(epoch from now())::bigint, '{}'::jsonb)
      on conflict do nothing;
    if found then
      cnt := cnt + 1;
    end if;
    insert into public.records (world_id, rid, actor_id, actor_name, actor_kind, kind, subject, t, at, data)
      values (p_world, format('%s-w%s-listed', w.seed, s.seq), 'world', '世界', 'world', 'listed', s.subject, rt,
        extract(epoch from now())::bigint, jsonb_build_object('solver', s.actor_id, 'solver_name', s.actor_name, 'key', s.subject))
      on conflict do nothing;
    if found then
      cnt := cnt + 1;
    end if;
  end loop;
  for rd in select * from public.route_defs order by id loop
    if not public._has(p_world, 'route_open', rd.id) then
      select count(distinct x.subject), max(x.t) into n, lt from public.records x
        where x.world_id = p_world and x.kind = 'listed' and x.subject = any(rd.keys);
      if n = array_length(rd.keys, 1) and lt + route_open_delay <= nowt then
        insert into public.records (world_id, rid, actor_id, actor_name, actor_kind, kind, subject, t, at, data)
          values (p_world, format('%s-w-open-%s', w.seed, rd.id), 'world', '世界', 'world', 'route_open', rd.id, lt + route_open_delay,
            extract(epoch from now())::bigint, jsonb_build_object('variant', rd.variant))
          on conflict do nothing;
        if found then
          cnt := cnt + 1;
        end if;
      end if;
    elsif not public._has(p_world, 'facility_built', rd.id) then
      select min(x.t) into ft from public.records x where x.world_id = p_world and x.kind = 'route_walked' and x.subject = rd.id;
      if ft is not null and ft + facility_delay <= nowt then
        insert into public.records (world_id, rid, actor_id, actor_name, actor_kind, kind, subject, t, at, data)
          values (p_world, format('%s-w-built-%s', w.seed, rd.id), 'world', '世界', 'world', 'facility_built', rd.id, ft + facility_delay,
            extract(epoch from now())::bigint, jsonb_build_object('facility', rd.facility))
          on conflict do nothing;
        if found then
          cnt := cnt + 1;
        end if;
      end if;
    end if;
  end loop;
  return cnt;
end $$;

-- 呼べるのはログインした人（匿名ログインを含む）だけ。中の _関数は直接呼ばせない
revoke all on function public._actor_id(uuid), public._world_t(uuid), public._rec_json(public.records, bigint, int),
  public._res(boolean, text, jsonb), public._studying(uuid, text), public._has(uuid, text, text) from public, anon, authenticated;
revoke all on function public.join_world(text, text, int), public.server_now(uuid), public.submit(uuid, jsonb),
  public.pull(uuid, bigint), public.settle(uuid) from public, anon;
grant execute on function public.join_world(text, text, int), public.server_now(uuid), public.submit(uuid, jsonb),
  public.pull(uuid, bigint), public.settle(uuid) to authenticated;
