-- テストの世界の試し記録を消す（記録 records だけ。世界・参加者・ほかの世界には触れない）
-- SQL Editor に貼って Run。何度流しても大丈夫（消すものが無ければ 0 件）。
-- 消したあと、テストの世界に参加しているゲームは、次に開いたとき年代記が空から始まらないことがある
-- （手元のセーブに前の記録が残るため）。試しのセーブは捨てるか、入り直してください。

delete from public.records
where world_id in (select id from public.worlds where name = 'テストの世界');

-- 消えたことの確認（0 になる）
select count(*) as test_world_records
from public.records
where world_id in (select id from public.worlds where name = 'テストの世界');
