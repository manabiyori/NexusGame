class_name BootTrace
extends RefCounted
## 起動の各段階（タイトル・はじめから・地形・木…）を記録する。
## スマホ（と --perf-trace）では段階ごとにメモリを [perf] でログに出し、user:// のファイルに書き残す。
## 次に起動したとき、前回が途中で止まっていたら、タイトルの隅に小さく知らせる（実機でログが取れないため）。

const PATH := "user://boot_trace.json"
## PC で確かめるとき（--mobile-sim・--perf-trace）は別のファイルに
const SIM_PATH := "user://boot_trace_sim.json"
## スマホ: 描いている途中で止まったら、次から OpenGL で描く（project.godot の project_settings_override）。
const RENDERER_CFG := "user://renderer.cfg"
## 描いている段階（ここで止まったら描き方を疑う）
const RENDER_STAGES := ["title", "new_game", "descend", "creator", "look_chosen", "play", "playing", "realm", "dungeon", "reload"]
## 今回の起動で描き方を OpenGL に替えた
static var switched_renderer := false

## 段階の表示名（ログとタイトルの知らせ）
const NAMES := {
	"boot": "起動", "world": "世界の準備", "terrain": "地形", "landmarks": "目印", "dungeons": "ダンジョンの入口",
	"realms": "領域の門", "vegetation": "木と草", "discoveries": "発見物", "adventure": "魔物と冒険",
	"story": "物語", "restore": "記録の読み込み", "title": "タイトル", "new_game": "はじめから",
	"descend": "タイトルから降りる", "creator": "外見選び", "look_chosen": "外見を決めた", "play": "遊び始め",
	"playing": "遊んでいる途中", "prep": "高さと場所の計算", "village": "里", "menus": "メニュー", "building": "建築",
	"studies": "研究", "history": "世界の歴史", "base": "拠点", "eco": "生き物", "realm": "領域に入る", "dungeon": "ダンジョンに入る", "reload": "世界を作り直す",
}

## テスト用: -1 = 自動、0 = 記録しない、1 = 記録する
static var force := -1
## 今回の起動で最も大きかったメモリ（MB）
static var peak_mb := 0.0
static var stage := ""
## 前回の起動の記録（起動して最初の mark の前に読む）
static var _previous: Dictionary = {}
static var _read_previous := false

static func enabled() -> bool:
	if force >= 0:
		return force == 1
	return Mobile.active() or OS.get_cmdline_user_args().has("--perf-trace")

## Godot が確保しているメモリ＋描画のメモリ（スマホでは描画のメモリも本体の RAM）
static func memory_mb() -> float:
	return (Performance.get_monitor(Performance.MEMORY_STATIC) + Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0

static func sample() -> Dictionary:
	var mb := 1048576.0
	var d := {
		"static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / mb, 0.1),
		"video_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / mb, 0.1),
		"texture_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / mb, 0.1),
		"buffer_mb": snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / mb, 0.1),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"fps": int(Performance.get_monitor(Performance.TIME_FPS)),
	}
	var info := OS.get_memory_info()
	if info.get("available", -1) > 0:
		d["os_free_mb"] = int(info["available"] / mb)
	return d

## 段階 `id` に入った（その段階の途中で止まれば、次の起動で知らせる）。
static func mark(id: String) -> void:
	stage = id # 段階の名前は PC でも（世界をつくる画面の表示）
	if not enabled():
		return
	_load_previous()
	var s := sample()
	var total: float = s["static_mb"] + s["video_mb"]
	peak_mb = maxf(peak_mb, total)
	print("[perf] %-12s t=%.1fs total=%.0fMB static=%.0f video=%.0f tex=%.0f buf=%.0f objects=%d nodes=%d res=%d draws=%d prims=%d fps=%d%s" % [
		id, Time.get_ticks_msec() / 1000.0, total, s["static_mb"], s["video_mb"], s["texture_mb"], s["buffer_mb"], s["objects"], s["nodes"],
		s["resources"], s["draws"], s["prims"], s["fps"], (" os_free=%dMB" % s["os_free_mb"]) if s.has("os_free_mb") else ""])
	_write(false)

static var _lap_usec := 0
## 開発用: 前の lap からの時間（40ms 以上なら [lap] でログに）
static func lap(name: String) -> void:
	var now := Time.get_ticks_usec()
	if _lap_usec > 0 and now - _lap_usec > 40000 and OS.get_cmdline_user_args().has("--perf-trace"):
		print("[lap] %-14s %d ms" % [name, (now - _lap_usec) / 1000])
	_lap_usec = now

## 遊んでいる途中のメモリを時々書き足す（ピークが分かるように）。段階は変えない。
static func tick() -> void:
	if not enabled() or stage == "":
		return
	peak_mb = maxf(peak_mb, memory_mb())
	_write(false)

## きちんと終わった・裏へ回った（スマホでは裏で止められても「途中で止まった」にしない）。
static func finish() -> void:
	if not enabled() or stage == "":
		return
	_write(true)

static func _write(clean: bool) -> void:
	var f := FileAccess.open(_path(), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"stage": stage, "mem_mb": int(memory_mb()), "peak_mb": int(peak_mb), "clean": clean,
		"time": Time.get_datetime_string_from_system()}))
	f.close()

static func _path() -> String:
	return PATH if OS.has_feature("mobile") else SIM_PATH

static func _load_previous() -> void:
	if _read_previous:
		return
	_read_previous = true
	_previous = {}
	if not FileAccess.file_exists(_path()):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(_path()))
	if d is Dictionary:
		_previous = d
	if OS.has_feature("android") and wants_gl_fallback(_previous, RenderingServer.get_current_rendering_method()):
		switch_to_gl()

## 前回が描いている途中で止まり、今が OpenGL でなければ、OpenGL に替える。
static func wants_gl_fallback(prev: Dictionary, method: String) -> bool:
	return not prev.is_empty() and not prev.get("clean", true) and String(prev.get("stage", "")) in RENDER_STAGES \
		and method != "gl_compatibility"

static func switch_to_gl() -> void:
	var f := FileAccess.open(RENDERER_CFG, FileAccess.WRITE)
	if f == null:
		return
	f.store_string("[rendering]\n\nrenderer/rendering_method=\"gl_compatibility\"\nrenderer/rendering_method.mobile=\"gl_compatibility\"\n")
	f.close()
	switched_renderer = true

## 前回が途中で止まっていたら、その知らせ（止まっていなければ ""）。
static func previous_failure() -> String:
	if not enabled():
		return ""
	_load_previous()
	return failure_text(_previous, switched_renderer)

static func failure_text(d: Dictionary, switched := false) -> String:
	if d.is_empty() or d.get("clean", true) or String(d.get("stage", "")) == "":
		return ""
	var st := String(d["stage"])
	var s := "前回は「%s」の途中で止まりました（メモリ %dMB・最大 %dMB）" % [NAMES.get(st, st), int(d.get("mem_mb", 0)), int(d.get("peak_mb", 0))]
	if switched:
		s += "\n描き方を替えました。一度アプリを閉じて、開き直してください"
	return s
