#!/usr/bin/env bash
# Run all GDScript tests headless. Exit code 0 = all pass.
cd "$(dirname "$0")"
/c/dev/tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd 2>&1
