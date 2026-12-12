#!/usr/bin/env bash
# Run all GDScript tests headless. Exit code 0 = all pass.
# Usage: ./run_tests.sh [file-substring]
cd "$(dirname "$0")"
G=/c/dev/tools/godot/Godot_v4.8-stable_win64_console.exe
$G --headless --path . --import >/dev/null 2>&1
if [ -n "$1" ]; then
  $G --headless --path . --script res://tests/run_tests.gd -- --only="$1" 2>&1
else
  $G --headless --path . --script res://tests/run_tests.gd 2>&1
fi
