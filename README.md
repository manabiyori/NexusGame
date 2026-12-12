# PROJECT: NEXUS — 第1段階 試作版

「まだ誰も知らない世界を、発見しよう。」

原初の森林（約1km四方）を三人称で探索し、霧の晴れる地図を埋め、30件の発見を図鑑に記録する試作版です。

## 起動

- デスクトップの `ゲーム開発\PROJECT_NEXUS\NEXUS を起動.bat` をダブルクリック
- または `C:\dev\tools\godot\Godot_v4.8-stable_win64.exe --path C:\dev\NexusGame`
- 起動後、世界の生成に10秒ほどかかります。

## 操作

| 操作 | キーボード・マウス | ゲームパッド |
|---|---|---|
| 移動 | WASD | 左スティック |
| カメラ | マウス | 右スティック |
| 走る（スタミナ消費） | Shift | 左スティック押し込み |
| 泳ぐ（深い水に入ると自動。スタミナが尽きると岸へ戻る） | 移動と同じ／Shift で速く | 移動と同じ |
| ジャンプ | Space | A |
| 調べる | E | X |
| 地図 | M | Back |
| 図鑑（Q/E で分類切り替え） | Tab | Y |
| メニュー（画質・保存してタイトルへ） | Esc | Start |

## 保存

自動で保存されます（発見したとき・60秒ごと・メニューを開いたとき・終了時）。
保存先: `%APPDATA%\Godot\app_userdata\PROJECT- NEXUS\save.json`

## 開発者向け

- テスト: `./run_tests.sh`（Git Bash）— 全件成功で終了コード0
- 確認用の起動オプション（`--` の後に指定）:
  `--quality=low|high` `--time=0..1` `--freeze-time` `--reset-save` `--teleport-to=<発見ID>`
  `--shot=<png> --delay=<秒>` `--fps-log=<txt>` `--press=action@開始-終了,...` `--tour=<log>`
  `--cam=x,y,z,tx,ty,tz` `--camrel=...`（高さは地面からの相対）`--title-action=new|continue` `--skip-title`（タイトルを飛ばす） `--place=x,z,tx,tz`（その場所に立たせる） `--trace=<path>`（主人公の状態を記録） `--no-capture`
- 設計書・計画: `デスクトップ\ゲーム開発\PROJECT_NEXUS\docs\`
- 素材の出典: `CREDITS.md`
