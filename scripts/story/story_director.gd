class_name StoryDirector
extends Node
## Runs the story in the world: the opening narration, the elder's words, the beginner hints,
## the objective line, the J menu and the ending when the four powers are brought home.

const INTRO := [
	"風見の里――島の真ん中で、風の柱が回りつづけてきた小さな里。",
	"旅に出たばかりのあなたは、この里で目を覚ました。",
	"けれど、いつもは勢いよく回る柱の風車が、今日はどこか弱々しい……。",
]
const ELDER_FIRST := [
	"おお、目を覚ましたか、旅の人。わしはこの風見の里の長老、オルドじゃ。",
	"見てのとおり、風見の柱の回りがにぶっておる。この島の風が弱まっておるのじゃ。",
	"島の四つの地には、それぞれ大きなダンジョンがある。その奥に棲む主たちが、風の力を抱えこんでしまった。",
	"主を倒せば、その力はおぬしのものになる。根を渡る力、風に乗る力、水に息する力、結晶で身を守る力……。",
	"力があれば、今は行けぬ場所にも行けるようになるじゃろう。島のあちこちに小さなダンジョンもある。",
	"四つの力を集めて、柱に風を取り戻してはくれんか。まずは森の「根の大洞」を目指すとよい。地図に印をつけておこう。",
	"魔物は手強い。里の店で装備を整え、強くなったら［K］で技を覚えるのじゃぞ。",
]
const ELDER_HORSE := [
	"おお、戻ったか！　森の主を倒したそうじゃな。見事なものじゃ。",
	"この先のダンジョンは、里からずっと遠い。歩いていては日が暮れてしまうじゃろう。",
	"そこで、これを授けよう。里でいちばん足の速い栗毛の馬じゃ。",
	"［H］の口笛で呼べば、どこにいても駆けつけてくれる。［E］で乗り降りじゃ。",
	"ただし馬の上では剣は振れん。戦うときは降りるのじゃぞ。",
]
const ELDER_FINALE := [
	"おお……！　その力、まさか四つすべてを……！",
	"見よ、柱が……回り出した！　島に風が戻ってきたぞ！",
	"ありがとう、旅の人。これからも、まだ見ぬ島のすみずみを旅するとよい。",
]

var world: Node3D
var player: Player
var story := Story.new()
var dialogue: DialogueBox
var journey: JourneyMenu
var _walked := 0.0
var _last := Vector3.INF
var _menus_t := 0.0
var _hints_btn: Button
var _entered_any := false

func setup(w: Node3D) -> void:
	world = w
	player = w.player
	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	dialogue.player = player
	add_child(dialogue)
	journey = JourneyMenu.new()
	journey.name = "JourneyMenu"
	journey.combat = player.combat
	journey.story = story
	journey.dungeons = w.dungeons
	journey.realms = w.realms
	add_child(journey)
	w.village.elder_talked.connect(_on_elder)
	w.dungeons.entered.connect(func(_s): _entered_any = true)
	w.dungeons.power_gained.connect(func(_p): _update_wind())
	_hints_btn = MenuStyle.button(_hints_label(), func():
		story.hints_on = not story.hints_on
		_hints_btn.text = _hints_label())
	w.get_node("PauseMenu").add_button(_hints_btn, 2)

func _hints_label() -> String:
	return "操作のヒント：" + ("表示する" if story.hints_on else "表示しない")

## `legacy`: a save made before the story existed.
func restore(d: Dictionary, legacy: bool) -> void:
	story.from_dict(d, legacy)
	_hints_btn.text = _hints_label()
	_update_wind()

func to_dict() -> Dictionary:
	return story.to_dict()

## The game proper starts (look chosen, title closed): tell the opening once.
func begin() -> void:
	if story.intro_seen or dialogue.is_open():
		return
	dialogue.say("", INTRO, func():
		story.intro_seen = true
		world.save_game())

func _update_wind() -> void:
	var n := player.combat.powers.count()
	world.village.set_wind(1.0 if story.finale_seen else n / 4.0 * 0.55)

func _on_elder() -> void:
	var n := player.combat.powers.count()
	if not story.talked_elder:
		dialogue.say(Village.ELDER_NAME, ELDER_FIRST, func():
			story.talked_elder = true
			story.complete_step(&"elder")
			world.dungeons.state(&"big_forest")["found"] = true
			world.combat_hud.toast("地図に「根の大洞」が記された（［M］で地図）")
			world.save_game())
	elif story.horse_ready(n):
		dialogue.say(Village.ELDER_NAME, ELDER_HORSE, func():
			story.horse_given = true
			world.spawn_horse(world.village.horse_spot())
			world.combat_hud.banner("馬を手に入れた", "［H］口笛で呼ぶ　［E］乗る・降りる\n［W］並足　［Shift］駆け足　［Space］跳ぶ", Color(0.95, 0.8, 0.55), 6.0)
			world.save_game())
	elif n < 4:
		var next := Story.next_site(player.combat.powers.owned)
		var s: Dictionary = world.dungeons.site(next)
		var lines := ["力は %d つ集まったな。よくやっておる。" % n if n > 0 else "まだ力は手に入れておらんようじゃな。焦らずともよい。"]
		lines.append("次は「%s」を目指すとよい。%s" % [s.get("name", "?"), "地図に印をつけておこう。" if not world.dungeons.state(next)["found"] else ""])
		if n > 0:
			lines.append("授かった力は［J］で確かめられる。力があれば、前は行けなかった場所にも行けるはずじゃ。")
		var sky := _sky_lines(lines)
		var deep := _deep_lines(lines)
		dialogue.say(Village.ELDER_NAME, lines, func():
			world.dungeons.state(next)["found"] = true
			if sky:
				_mark_sky_gate()
			if deep:
				_mark_deep_gate()
			world.save_game())
	elif not story.finale_seen:
		var fl: Array = ELDER_FINALE.duplicate()
		var city_f := _city_lines(fl)
		dialogue.say(Village.ELDER_NAME, fl, func():
			if city_f:
				_mark_city_gate()
			story.finale_seen = true
			_update_wind()
			player.combat.inv.coins += 1000
			world.combat_hud.banner("島に風が戻った", "風見の柱が力強く回りはじめた\n長老からのお礼：1000 晶貨", Color(1.0, 0.9, 0.6), 5.5)
			for i in 6:
				Burst.spawn(world, world.village.elder_position() + Vector3(randf_range(-4, 4), 3.0 + i, randf_range(-4, 4) - 3.0), Color(0.75, 0.9, 1.0), 30)
			world.save_game())
	elif _marks_due():
		dialogue.say(Village.ELDER_NAME, ELDER_MARKS, _give_marks_thanks)
	else:
		var lines := ["風が気持ちよいのう。おぬしのおかげじゃ。", "島のどこかには、まだ見ぬ場所が眠っておるはずじゃよ。"]
		var sky := _sky_lines(lines)
		var deep := _deep_lines(lines)
		var city := story.finale_seen and _city_lines(lines)
		dialogue.say(Village.ELDER_NAME, lines, func():
			if sky:
				_mark_sky_gate()
			if deep:
				_mark_deep_gate()
			if city:
				_mark_city_gate()
			if sky or deep or city:
				world.save_game())

## 4-6 (B-1): after the four powers, the elder tells of the city in the mist, once.
const ELDER_CITY := ["風が戻ったからか、島のはずれの霧が薄れておる。昔、あそこには名のない都があったという。",
	"考古の目を持つ者なら、門の霧を晴らせるかもしれん。……名を忘れた都に何があるのか、わしも知りたいのじゃ。"]

func _city_lines(lines: Array) -> bool:
	var rr: RealmRun = world.realms
	if rr == null or not &"city" in RealmData.ENABLED or &"elder_city" in rr.progress.seen:
		return false
	lines.append_array(ELDER_CITY)
	return true

func _mark_city_gate() -> void:
	var rr: RealmRun = world.realms
	rr.progress.first(&"elder_city")
	if not rr.state(&"city")["found"]:
		rr.mark_found(rr.site(&"city").get("id", &""), true)
		world.combat_hud.toast("地図に「%s」が記された（［M］で地図）" % RealmData.GATE_NAMES[&"city"])

## 4-7 (B-1): once the hero breathes under water, the elder tells of the whirl in the river, once.
const ELDER_DEEP := ["水の息を得たなら、川の深みに、渦の巻く所を探すがよい。底には、鍵のない扉があると聞く。",
	"深くなるほど、息は長くもたぬ。泡の立つ所を見つけたら、そこでひと息つくのじゃぞ。"]

func _deep_lines(lines: Array) -> bool:
	var rr: RealmRun = world.realms
	if rr == null or not &"deep" in RealmData.ENABLED or not player.combat.powers.has(&"water_breath") or &"elder_deep" in rr.progress.seen:
		return false
	lines.append_array(ELDER_DEEP)
	return true

func _mark_deep_gate() -> void:
	var rr: RealmRun = world.realms
	rr.progress.first(&"elder_deep")
	if not rr.state(&"deep")["found"]:
		rr.mark_found(rr.site(&"deep").get("id", &""), true)
		world.combat_hud.toast("地図に「%s」が記された（［M］で地図）" % RealmData.GATE_NAMES[&"deep"])

## 4章 (B-1): the three marks held, the elder's thanks and 2000 晶貨, once.
const ELDER_MARKS := ["……おお。三つの灯が、柱のまわりを回っておる。",
	"雲の上の子らも、水の底の記憶も、名のない都も、みな帰ってきたのじゃな。ありがとう、旅の人。",
	"これは、わしからの礼じゃ。島はこれからも、おぬしの旅を待っておるよ。"]
const MARKS_GIFT := 2000

func _marks_due() -> bool:
	var rr: RealmRun = world.realms
	return rr != null and not rr.progress.gifted and rr.progress.marks.size() == RealmProgress.MARKS.size()

func _give_marks_thanks() -> void:
	var rr: RealmRun = world.realms
	if not _marks_due():
		return
	rr.progress.gifted = true
	rr.progress.first(&"elder_marks")
	player.combat.inv.coins += MARKS_GIFT
	player.combat.inv.changed.emit()
	world.combat_hud.banner("長老からのお礼", "三つの印の灯が、風見の柱を回っている\n%d 晶貨を受け取った" % MARKS_GIFT, Color(1.0, 0.9, 0.6), 5.5)
	for i in 6:
		Burst.spawn(world, world.village.elder_position() + Vector3(randf_range(-4, 4), 3.0 + i, randf_range(-4, 4) - 3.0), Color(1.0, 0.92, 0.6), 30)
	world.save_game()

## 4-5 (B-1): once the hero rides the wind, the elder tells of the ring to the sky, once.
const ELDER_SKY := ["風に乗る力を授かったか。……そういえば、昔話に聞いたことがある。風の強い高みに、空へ続く環が立っておる、とな。",
	"環の向こうは、雲の上の島々じゃという。落ちても雲が受け止めてくれるそうじゃが、あまり試さぬほうがよいぞ。"]

## Adds the sky lines to `lines` when due; true when they were added.
func _sky_lines(lines: Array) -> bool:
	var rr: RealmRun = world.realms
	if rr == null or not player.combat.powers.has(&"wind_ride") or &"elder_sky" in rr.progress.seen:
		return false
	lines.append_array(ELDER_SKY)
	return true

func _mark_sky_gate() -> void:
	var rr: RealmRun = world.realms
	rr.progress.first(&"elder_sky")
	if not rr.state(&"sky")["found"]:
		rr.mark_found(rr.site(&"sky").get("id", &""), true)
		world.combat_hud.toast("地図に「%s」が記された（［M］で地図）" % RealmData.GATE_NAMES[&"sky"])

func _process(delta: float) -> void:
	if world == null or world.in_title:
		return
	if world.realms and world.village:
		world.village.set_marks(world.realms.progress.marks.size())
	var hud: CombatHud = world.combat_hud
	hud.set_objective(story.objective(player.combat.powers.count(), world.realms.left_count() if world.realms else 0))
	_tick_tutorial(delta)
	# the beginner hints belong to the map: not inside a dungeon or a far realm
	hud.set_hint("" if dialogue.is_open() or UiState.any_open() or player.in_dungeon or player.realm != &"" else story.hint())

func _tick_tutorial(delta: float) -> void:
	if not story.tutorial_active() or dialogue.is_open():
		_last = player.global_position
		return
	match story.current_step():
		&"move":
			if _last != Vector3.INF:
				_walked += Vector2(player.global_position.x - _last.x, player.global_position.z - _last.z).length()
			if _walked > 12.0:
				story.complete_step(&"move")
		&"jump":
			if not player.is_on_floor() and player.velocity.y > 1.0:
				story.complete_step(&"jump")
		&"attack":
			if player.combat.attacking():
				story.complete_step(&"attack")
		&"elder":
			if story.talked_elder:
				story.complete_step(&"elder")
		&"menus":
			_menus_t += delta
			if _menus_t > 14.0 or journey.visible:
				story.complete_step(&"menus")
		&"dungeon":
			if _entered_any or world.dungeons.in_dungeon():
				story.complete_step(&"dungeon")
	_last = player.global_position
