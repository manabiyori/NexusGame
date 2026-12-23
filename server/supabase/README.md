# みんなの世界（オンライン版の歴史）サーバーの準備

Supabase（無料枠）に「世界の歴史」の記録を置きます。ゲームに入れる鍵は **公開用の anon key だけ** です。
管理用の service role key はゲームにもリポジトリにも、どこにも書きません。

## 1. プロジェクトを作る
1. https://supabase.com にログイン（GitHub アカウントでよい）。
2. 「New project」でプロジェクトを作る（名前は自由、地域は Tokyo など近い所。DB のパスワードは自分だけが控える）。
3. 作ったら **Project Settings → API** で次の2つを控える：
   - Project URL（`https://xxxx.supabase.co`）
   - `anon` `public` の鍵（長い文字列）

## 2. 匿名ログインを有効にする
**Authentication → Sign In / Providers**（または Settings）で **Allow anonymous sign-ins** を ON にして保存。
（メールアドレスなしで、端末ごとに1人のユーザーができます）

## 3. SQL を流す
**SQL Editor** で、次の2つのファイルの中身を順に貼って「Run」。何度流しても大丈夫です。
1. `001_schema.sql`（表・行の権限）
2. `002_rpc.sql`（サーバー関数）

## 4. 世界を1つ作る
SQL Editor で、名前と合言葉を自分で決めて流します（合言葉はハッシュにして保存され、元の文字は残りません）。

```sql
insert into public.worlds (name, join_code_hash, seed, v, min_build)
values ('かぞくの世界', extensions.crypt('ここに合言葉', extensions.gen_salt('bf')), 20261212, 1, 1);
```

- `seed` はゲームの世界の種（`GameConfig.NEXUS_SEED` = 20261212）。
- `v` は記録の形の版（`HistoryData.RECORD_VERSION`）、`min_build` は参加できる最低のゲームの版（`OnlineConfig.BUILD`）。
  ゲームを大きく直して古い版を締め出したいときは `update public.worlds set min_build = 2;` のように上げる。
- 合言葉を変える：`update public.worlds set join_code_hash = extensions.crypt('新しい合言葉', extensions.gen_salt('bf')) where name = 'かぞくの世界';`

## 5. ゲームに URL と鍵を入れる
`server/supabase/config.example.cfg` を同じ場所に `config.cfg` という名前でコピーし、1 で控えた URL と anon key を書く。
`config.cfg` は .gitignore 済み（リポジトリには入らない）。書き出した exe には入る。

## 6. 困ったとき
- 1週間だれも使わないとプロジェクトが一時停止します。Supabase の画面の「Restore」で戻せます（記録は消えません）。
- 中身を見る：**Table Editor** の `records`（記録）、`members`（参加者）。
- 世界をやり直す：`delete from public.records where world_id = '…';`（参加者は残る）
- テストの世界の試し記録を消す：`cleanup_test_world.sql` を貼って Run（消すのはテストの世界の records だけ）

## 関数の一覧（ゲームが呼ぶもの）
| 関数 | 返すもの |
|---|---|
| `join_world(p_code, p_name, p_build)` | `{ok, reason, world_id, world_name, seed, v, min_build, actor_id, name, t}` |
| `server_now(p_world)` | 歴史の時計（世界を作ってからの秒） |
| `submit(p_world, p_rec)` | `{ok, reason, rec}`。先着の判定。同じ `rid` の再送は前の結果 |
| `pull(p_world, p_since)` | `p_since` より後の記録の配列（最大500） |
| `settle(p_world)` | 期限が来た研究・開通・施設を記録し、入れた数を返す |

`reason`：`duplicate` / `busy` / `locked` / `invalid` / `not_member` / `bad_code` / `rate_limited` / `old_build`
