class_name WorldPrep
extends RefCounted
## 世界づくりのうち、ノードを作らない計算（高さ・歩ける所・目印・ダンジョンと領域の場所・草木の点）を
## 別のスレッドでまとめて行う。そのあいだ画面は止まらず、進み具合を出せる。
## 結果は同じ関数を同じ順で呼ぶので、スレッドなしで呼んでも同じ（同じ種で同じ世界）。

## 段階の名前（進み具合の表示）と、全体のうちの割合の目安
const STEPS := [["高さ", 0.2], ["歩ける所", 0.2], ["目印", 0.06], ["ダンジョン", 0.06], ["草木", 0.4], ["発見物と地図", 0.08]]
## 草木を空ける半径（Vegetation.build と同じ）
const CLEAR_RADIUS := 26.0

var gen: TerrainGen
## 終わった段階の数（別のスレッドが書き、表示が読む）
var done_steps := 0
var result := {}
var _defs: Array[DiscoveryDef] = []

## defs: 発見物の定義（Discovery.all_defs()。スレッドの外で受け取っておく）
func _init(p_gen: TerrainGen, defs: Array[DiscoveryDef] = []) -> void:
	gen = p_gen
	_defs = defs

## 草木を空ける所: 目印・里・ダンジョンと（使える）領域の入口（world と同じ順）
static func clear_spots(landmarks: Dictionary, dungeon_sites: Array, realm_sites: Array) -> Array:
	var out: Array = landmarks.values() + [Village.CENTER]
	for s in dungeon_sites + realm_sites.filter(func(s): return s["kind"] in RealmData.ENABLED):
		out.append(s["pos"])
	return out

## 全部を計算する（別スレッドからでも、そのままでも）。
func run() -> void:
	var r := {}
	r["slope"] = Terrain.slope_image(gen.heights())
	done_steps = 1
	r["walk"] = Walkability.new(gen)
	done_steps = 2
	r["landmarks"] = Landmarks.compute(gen, r["walk"])
	done_steps = 3
	r["dungeon_sites"] = DungeonSites.plan(gen, r["walk"], r["landmarks"].values())
	r["realm_sites"] = RealmSites.plan(gen, r["walk"], r["landmarks"].values(), r["dungeon_sites"])
	done_steps = 4
	var spots := clear_spots(r["landmarks"], r["dungeon_sites"], r["realm_sites"])
	var pts := {}
	for kind in Vegetation.KINDS:
		pts[kind] = Scatter.points(gen, kind, GameConfig.NEXUS_SEED)
		if kind in [&"tree", &"rock"]:
			pts[kind] = Vegetation._without_clearings(pts[kind], spots, CLEAR_RADIUS)
	r["scatter"] = pts
	done_steps = 5
	if not _defs.is_empty():
		r["discoveries"] = DiscoveryPlacer.place(_defs, gen, r["landmarks"], pts, r["walk"])
	r["map_base"] = MapArt.base_image(gen)
	result = r
	done_steps = 6

## 0..1 の進み具合
func progress() -> float:
	var p := 0.0
	for i in mini(done_steps, STEPS.size()):
		p += STEPS[i][1]
	return p

func step_name() -> String:
	return STEPS[mini(done_steps, STEPS.size() - 1)][0]

## 別のスレッドで計算し、終わるまで毎フレーム `on_wait` を呼んで待つ。
func run_async(tree: SceneTree, on_wait: Callable) -> void:
	var task := WorkerThreadPool.add_task(run, true, "WorldPrep")
	while not WorkerThreadPool.is_task_completed(task):
		on_wait.call()
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
