extends Node
## 起動の最初の場面: すぐに「世界をつくっています…」を出し、世界の場面（world.tscn）を別のスレッドで
## 読み込み、重い素材（主人公の人形・地形の模様など）を 1 フレームに 1 つずつ読んでから切り替える
## （読み込みで画面が長く止まらない）。

const WORLD := "res://scenes/world.tscn"

## DevCapture などが「まだ世界ができていない」と分かるように
var loading := true
var _loader: LoadingScreen
## 読み終えた素材（切り替えるまで持っておく。キャッシュから消えないように）
var _keep: Array = []

func _ready() -> void:
	_loader = LoadingScreen.new()
	add_child(_loader)
	_loader.show_progress(0.0, "読み込み")
	ResourceLoader.load_threaded_request(WORLD)
	while ResourceLoader.load_threaded_get_status(WORLD) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(WORLD) as PackedScene
	if scene == null: # 読めなければいつもの読み方で
		scene = load(WORLD)
	# 場面のスクリプトを読み終えてから、素材の一覧をもらう
	var paths: Array = (load("res://scripts/world/world.gd") as GDScript).call("preload_paths")
	for p in paths:
		await get_tree().process_frame
		_keep.append(load(p))
	# 人形の動きと体の隠し方も前もって作っておく（主人公と里の人が止まらずに出る）
	await get_tree().process_frame
	HeroModel._anim_library()
	for lk in warm_looks(): # 1 体ずつ、1 フレームずつ
		await get_tree().process_frame
		HeroModel.warm([lk])
	await get_tree().process_frame
	get_tree().change_scene_to_packed(scene)

## 前もって作る人形: 主人公（どちらの性別も旅人の服）と里の人
static func warm_looks() -> Array:
	var looks := [[&"male", &"traveler_coat"], [&"female", &"traveler_coat"]]
	for k in Village.KEEPER_LOOKS:
		looks.append([k[0], k[3]])
	looks.append([&"male", &"elder_robe"])
	return looks
