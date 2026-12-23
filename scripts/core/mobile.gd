class_name Mobile
extends RefCounted
## スマホ（Android）で遊ぶときの切り替え。PC 版は何も変わらない。
## スマホ判定: OS.has_feature("mobile")、または PC で `--mobile-sim`（スマホの画面比・マウスで指をまねる）。

## UI の基準の大きさ。PC の 1280x720 より少し小さくして、文字とボタンを大きく見せる。
const UI_BASE := Vector2i(1152, 648)
## --mobile-sim の窓（20:9 のスマホの横画面）
const SIM_WINDOW := Vector2i(1600, 720)

## テスト用: -1 = 自動、0 = PC、1 = スマホ
static var force := -1

static func active() -> bool:
	if force >= 0:
		return force == 1
	return OS.has_feature("mobile") or sim()

static func sim() -> bool:
	return OS.get_cmdline_user_args().has("--mobile-sim")

## 起動時に一度（InputSetup から）。
static func setup(root: Window) -> void:
	if not active():
		return
	strip_mouse_buttons()
	TranslationServer.add_translation(MobileHints.new())
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = UI_BASE
	if sim() and DisplayServer.get_name() != "headless":
		Input.emulate_touch_from_mouse = true
		DisplayServer.window_set_size(SIM_WINDOW)
		var screen := DisplayServer.screen_get_usable_rect()
		DisplayServer.window_set_position(screen.position + (screen.size - SIM_WINDOW) / 2)

## 指で画面に触れるとマウスの左クリックにもなるので、攻撃・回避からマウスのボタンを外す
## （攻撃・回避は画面のボタンで）。
static func strip_mouse_buttons() -> void:
	for action in InputMap.get_actions():
		for e in InputMap.action_get_events(action):
			if e is InputEventMouseButton:
				InputMap.action_erase_event(action, e)

## マウスをつかまえるか（スマホではつかまえない）。
static func capture_mouse() -> bool:
	return not active() and not OS.get_cmdline_user_args().has("--no-capture")

## キーの案内 → 指のボタンの名前（メニューの近道の名前と同じ）。長いものから先に。
const HINTS := [
	["［W A S D］", "［左のスティック］"], ["［左クリック］", "［攻撃］"], ["［右クリック］", "［回避］"],
	["［Space］", "［ジャンプ］"], ["［Shift］", "［スティックを端まで］"], ["［Esc］", "［メニュー］"],
	["［Tab］", "［記録］"], ["［Q / E］", "上の見出しを押して"], ["［E］", "［調べる］"], ["［M］", "［地図］"],
	["［G］", "［道具］"], ["［T］", "［道具を替える］"], ["［F］", "［力］"], ["［I］", "［持ち物］"],
	["［K］", "［技］"], ["［J］", "［旅］"], ["［L］", "［研究］"], ["［H］", "［馬を呼ぶ］"],
	["技［1］", "［技1］"], ["技［2］", "［技2］"], ["技［3］", "［技3］"],
	["［W］", "［スティック］"], ["［1］", "［技1］"], ["［2］", "［技2］"], ["［3］", "［技3］"],
	["マウスで見回す", "右半分をなぞって見回す"], ["（Kでスキル）", "（メニューの「技」で）"],
	["Enter / クリック：", "指で押す："], ["I / Esc：閉じる", "右上の「閉じる」"], ["Esc：", "右上の「閉じる」："],
]

static func hint_text(s: String) -> String:
	for h in HINTS:
		s = s.replace(h[0], h[1])
	return s
