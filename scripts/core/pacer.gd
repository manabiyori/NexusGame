class_name Pacer
extends RefCounted
## 長い作業を区切る: 決めた時間を超えたら 1 フレーム待つ（画面とスマホの応答を止めない）。
## tree が null のときは待たない（テストや、そのまま全部やりたいとき）。
## 使い方: `if pacer and pacer.due(): await pacer.wait()`

var tree: SceneTree
var budget_usec := 40000
var _t0 := 0
## 待つたびに呼ぶ（進み具合の表示など）
var on_wait := Callable()

func _init(p_tree: SceneTree = null, budget_ms := 40.0) -> void:
	tree = p_tree
	budget_usec = int(budget_ms * 1000.0)
	_t0 = Time.get_ticks_usec()

func due() -> bool:
	return tree != null and Time.get_ticks_usec() - _t0 >= budget_usec

func wait() -> void:
	if on_wait.is_valid():
		on_wait.call()
	await tree.process_frame
	_t0 = Time.get_ticks_usec()
