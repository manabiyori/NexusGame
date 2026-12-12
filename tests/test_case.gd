class_name TestCase
extends RefCounted
## Minimal test base. Test files extend this and define test_* methods.

var failures: Array[String] = []

func assert_eq(a: Variant, b: Variant, msg := "") -> void:
	if typeof(a) != typeof(b) or a != b:
		failures.append("expected %s == %s %s" % [str(a), str(b), msg])

func assert_true(c: bool, msg := "") -> void:
	if not c:
		failures.append("expected true %s" % msg)

func assert_near(a: float, b: float, eps := 0.001, msg := "") -> void:
	if absf(a - b) > eps:
		failures.append("expected %f ≈ %f (±%f) %s" % [a, b, eps, msg])

## Optional hooks.
func before_each() -> void:
	pass

func after_each() -> void:
	pass
