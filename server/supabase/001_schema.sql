-- PROJECT: NEXUS 世界の歴史 オンライン版：表と行の権限（RLS）
-- Supabase の SQL Editor で 001 → 002 の順に流す。何度流しても同じになるように書いてある。
-- 記録の形は docs/design/2026-12-15-history-design.md 6-2、決まりは 2026-12-23-online-history-design.md 5 章。

create extension if not exists pgcrypto with schema extensions;

-- 世界（合言葉はハッシュだけを持つ。seed / v / min_build が合わないゲームは参加・書き込みできない）
create table if not exists public.worlds (
  id             uuid primary key default gen_random_uuid(),
  name           text not null,
  join_code_hash text not null,
  seed           bigint not null,               -- GameConfig.NEXUS_SEED
  v              int not null default 1,        -- HistoryData.RECORD_VERSION
  min_build      int not null default 1,        -- OnlineConfig.BUILD の最低
  created_at     timestamptz not null default now()
);

-- 参加者（匿名ログインのユーザー1人＝1人）
create table if not exists public.members (
  world_id  uuid not null references public.worlds(id) on delete cascade,
  user_id   uuid not null,
  name      text not null check (char_length(name) between 1 and 12),
  joined_at timestamptz not null default now(),
  primary key (world_id, user_id)
);

-- 記録（6-2 の形を列に分けたもの）。seq はサーバーが付ける順番（世界をまたいで増えるので飛び番がある）
create table if not exists public.records (
  seq        bigserial primary key,
  world_id   uuid not null references public.worlds(id) on delete cascade,
  rid        text not null,
  actor_id   text not null,
  actor_name text not null,
  actor_kind text not null check (actor_kind in ('player', 'world')),
  user_id    uuid,                               -- 書いた人（world の記録は null）
  kind       text not null,
  subject    text not null default '',
  t          float8 not null,                    -- 歴史の時計（世界を作った時刻からの秒）
  at         bigint not null,                    -- 実時刻（unix 秒）
  data       jsonb not null default '{}'::jsonb,
  constraint records_rid_unique unique (world_id, rid)
);

-- 先着1人：同じ対象の found / listed、同じルートの route_open / facility_built は世界に1つだけ
create unique index if not exists records_first_once
  on public.records (world_id, kind, subject)
  where kind in ('found', 'listed', 'route_open', 'facility_built');
-- ルートを初めて通るのは1人1回
create unique index if not exists records_walk_once
  on public.records (world_id, subject, actor_id)
  where kind = 'route_walked';
create index if not exists records_pull on public.records (world_id, seq);

-- 合言葉の試行（同じユーザーは1分に5回まで）
create table if not exists public.join_attempts (
  id      bigserial primary key,
  user_id uuid not null,
  at      timestamptz not null default now()
);
create index if not exists join_attempts_user on public.join_attempts (user_id, at);

-- ルートの表（HistoryData.ROUTES と同じ。tests/test_online_sql.gd が食い違いを見つける）
create table if not exists public.route_defs (
  id       text primary key,
  keys     text[] not null,
  facility text not null,
  variant  text not null default 'trail'          -- ゲームは地形から決め直す（どの PC でも同じ）
);
alter table public.route_defs add column if not exists variant text not null default 'trail';
insert into public.route_defs (id, keys, facility, variant) values
  ('wind_road',       array['stone_circle', 'broken_tablet'],             'rest_hut', 'trail'),
  ('old_tree_road',   array['giant_tree', 'firefly_bulb', 'sporelamp'],   'rest_hut', 'trail'),
  ('aqueduct_bridge', array['old_aqueduct', 'singing_sandbar'],           'rest_hut', 'bridge'),
  ('sky_road',        array['sky_obelisk', 'duskwing'],                   'lab',      'trail')
on conflict (id) do update set keys = excluded.keys, facility = excluded.facility, variant = excluded.variant;

-- 行の権限：表へ直接は書かせない（書き込みは 002 の関数＝security definer だけ）
alter table public.worlds        enable row level security;
alter table public.members       enable row level security;
alter table public.records       enable row level security;
alter table public.join_attempts enable row level security;
alter table public.route_defs    enable row level security;

revoke all on public.worlds, public.members, public.records, public.join_attempts, public.route_defs from anon, authenticated;
grant select on public.records, public.members to authenticated;

-- メンバーかどうか（policy から members を直接読むと自分自身を参照して止まらなくなるので関数にする）
create or replace function public.is_member(p_world uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members m where m.world_id = p_world and m.user_id = auth.uid());
$$;
revoke all on function public.is_member(uuid) from public, anon;
grant execute on function public.is_member(uuid) to authenticated;

drop policy if exists records_members_read on public.records;
create policy records_members_read on public.records for select to authenticated
  using (public.is_member(world_id));

drop policy if exists members_members_read on public.members;
create policy members_members_read on public.members for select to authenticated
  using (public.is_member(world_id));
