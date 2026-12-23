#!/usr/bin/env bash
# 友だちに渡す Windows 版を書き出す（build/NexusGame.exe。exe はコミットしない）。
# 使い方: ./tools/build_release.sh                      … 書き出し
#         ./tools/build_release.sh --install            … 先に書き出しテンプレート（Windows x86_64 だけ、約200MB）を入れる
#         ./tools/build_release.sh android              … スマホ版（build/NexusGame.apk、arm64、開発用の鍵で署名）
#         ./tools/build_release.sh android --install    … 先に Android 用テンプレート（約220MB）を入れる
# スマホ版の道具: C:\dev\tools\jdk17（Java 17）、C:\dev\tools\android-sdk（build-tools 36.1.0・platform-tools・
#   platforms/android-36・cmdline-tools/latest）、鍵 C:\dev\tools\android-keys\debug.keystore（パスワード android）。
#   場所は Godot のエディタ設定（export/android/*）に書いてある。
set -e
cd "$(dirname "$0")/.."
G=/c/dev/tools/godot/Godot_v4.8-stable_win64_console.exe
TPL="$APPDATA/Godot/export_templates/4.8.stable"

ANDROID=0
if [ "$1" = "android" ]; then ANDROID=1; shift; fi

if [ "$1" = "--install" ]; then
  FREE_MB=$(df -m /c | tail -1 | awk '{print $4}')
  if [ "$FREE_MB" -lt 1024 ]; then
    echo "ディスクの空きが ${FREE_MB}MB しかありません（1GB 以上空けてから）"; exit 1
  fi
  if [ $ANDROID = 1 ]; then python -I tools/fetch_templates.py "$TPL" --android; else python -I tools/fetch_templates.py "$TPL"; fi
fi
if [ $ANDROID = 1 ] && [ ! -f "$TPL/android_release.apk" ]; then
  echo "Android 用の書き出しテンプレートがありません: $TPL"
  echo "  ./tools/build_release.sh android --install で入れる（約220MB）"; exit 1
fi
if [ $ANDROID = 0 ] && [ ! -f "$TPL/windows_release_x86_64.exe" ]; then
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
if [ $ANDROID = 1 ]; then
  # 配る版（release）を開発用の鍵（debug.keystore）で署名する。Google Play には出さない。
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-C:/dev/tools/android-keys/debug.keystore}"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-androiddebugkey}"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-android}"
  rm -f build/NexusGame.apk build/NexusGame.apk.idsig
  $G --headless --path . --export-release "Android" build/NexusGame.apk
  ls -la build/NexusGame.apk
  echo "できました: build/NexusGame.apk。LINE や Google ドライブでスマホに送り、「提供元不明のアプリ」を許可して入れる"
  exit 0
fi
$G --headless --path . --export-release "Windows Desktop" build/NexusGame.exe
ls -la build/
echo "できました: build/NexusGame.exe。確かめる: build/NexusGame.exe -- --save=rel_test --shared=fake"
