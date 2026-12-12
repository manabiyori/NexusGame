extends SceneTree
## Headless test runner: loads tests/test_*.gd, runs test_* methods.
## Optional filter: -- --only=<file substring>

func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var passed := 0
	var failed := 0
	var files := DirAccess.get_files_at("res://tests")
	files.sort()
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f == "test_case.gd":
			continue
		if only != "" and not f.contains(only):
			continue
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			print("LOAD FAIL ", f)
			failed += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t: TestCase = script.new()
			t.before_each()
			t.call(name)
			t.after_each()
			if t.failures.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAIL %s::%s\n    %s" % [f, name, "\n    ".join(t.failures)])
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
