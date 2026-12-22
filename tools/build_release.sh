#!/usr/bin/env bash
# 友だちに渡す Windows 版を書き出す（build/NexusGame.exe。exe はコミットしない）。
# 使い方: ./tools/build_release.sh            … 書き出し
#         ./tools/build_release.sh --install  … 先に書き出しテンプレート（Windows x86_64 だけ、約200MB）を入れる
set -e
cd "$(dirname "$0")/.."
G=/c/dev/tools/godot/Godot_v4.8-stable_win64_console.exe
TPL="$APPDATA/Godot/export_templates/4.8.stable"

if [ "$1" = "--install" ]; then
  FREE_MB=$(df -m /c | tail -1 | awk '{print $4}')
  if [ "$FREE_MB" -lt 1024 ]; then
    echo "ディスクの空きが ${FREE_MB}MB しかありません（1GB 以上空けてから）"; exit 1
  fi
  python -I tools/fetch_templates.py "$TPL"
fi
if [ ! -f "$TPL/windows_release_x86_64.exe" ]; then
  echo "書き出しテンプレートがありません: $TPL"
  echo "  ./tools/build_release.sh --install で入れる（Windows x86_64 だけ、約200MB）"; exit 1
fi
if [ ! -f server/supabase/config.cfg ]; then
  echo "注意: server/supabase/config.cfg がありません。みんなの世界にはつながらない版になります（ひとりの世界は遊べる）"
fi
if grep -qi "service_role" server/supabase/config.cfg 2>/dev/null; then
  echo "server/supabase/config.cfg に service role key らしきものがあります。anon key だけにしてください"; exit 1
fi
mkdir -p build
$G --headless --path . --import >/dev/null 2>&1
$G --headless --path . --export-release "Windows Desktop" build/NexusGame.exe
ls -la build/
echo "できました: build/NexusGame.exe（と NexusGame.console.exe）。確かめる: build/NexusGame.exe -- --save=rel_test --shared=fake"
