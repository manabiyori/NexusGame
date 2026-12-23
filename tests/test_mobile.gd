extends TestCase
## スマホ版（Android）: スマホ判定・軽さ・指の操作。PC 版は変わらないこと。

func before_each() -> void:
	InputSetup.register()

func after_each() -> void:
	Mobile.force = -1
	Quality.current = Quality.Level.LOW
	for a in ["move_left", "move_right", "move_forward", "move_back", "sprint", "attack", "jump", "interact", "guard", "skill_1", "skill_2", "skill_3", "dodge", "pause", "toggle_map", "tool_use"]:
		Input.action_release(a)

func _apply(level: Quality.Level) -> Array:
	var vp := SubViewport.new()
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	Quality.apply(level, vp, env, sun)
	var out := [vp.scaling_3d_scale, sun.directional_shadow_max_distance, env.fog_depth_end]
	vp.free()
	sun.free()
	return out

func test_pc_quality_unchanged() -> void:
	Mobile.force = 0
	assert_eq(Mobile.active(), false)
	var low := _apply(Quality.Level.LOW)
	assert_near(low[0], 0.6)
	assert_near(low[1], 60.0)
	assert_near(low[2], 300.0)
	var high := _apply(Quality.Level.HIGH)
	assert_near(high[0], 1.0)
	assert_near(high[1], 200.0)
	assert_near(Quality.vegetation_range_mult(&"tree"), 1.0)
	assert_eq(Quality.grass_step(), 1)
	assert_eq(Quality.pick_auto("NVIDIA GeForce"), Quality.Level.HIGH)

func test_mobile_quality_is_lighter() -> void:
	Mobile.force = 1
	assert_eq(Quality.pick_auto("NVIDIA GeForce"), Quality.Level.LOW, "スマホは軽量から")
	var low := _apply(Quality.Level.LOW)
	assert_true(low[0] < 0.6, "描く解像度が下がる")
	assert_true(low[1] < 60.0, "影の届く距離が下がる")
	assert_true(low[2] < 300.0, "見える距離が下がる")
	assert_true(Quality.vegetation_range_mult(&"tree") < 0.33)
	assert_true(Quality.vegetation_range_mult(&"grass") < 0.5)
	assert_eq(Quality.grass_step(), 2, "草は半分")
	# 高画質を選んでも PC の軽量まで
	var high := _apply(Quality.Level.HIGH)
	assert_near(high[0], 0.6)
	assert_near(high[1], 60.0)

func test_strip_mouse_buttons() -> void:
	InputMap.add_action("_t_mob")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("_t_mob", mb)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_P
	InputMap.action_add_event("_t_mob", k)
	Mobile.strip_mouse_buttons()
	var evs := InputMap.action_get_events("_t_mob")
	assert_eq(evs.size(), 1)
	assert_true(evs[0] is InputEventKey)
	InputMap.erase_action("_t_mob")

func test_stick_vector() -> void:
	assert_eq(TouchControls.stick_vector(Vector2(100, 100), Vector2(100, 100), 80.0), Vector2.ZERO)
	var v := TouchControls.stick_vector(Vector2(100, 100), Vector2(140, 100), 80.0)
	assert_near(v.x, 0.5)
	assert_near(v.y, 0.0)
	var far := TouchControls.stick_vector(Vector2(100, 100), Vector2(100, -300), 80.0)
	assert_near(far.length(), 1.0)
	assert_true(far.y < 0.0, "上になぞると前")
	# 小さなふれは無視
	assert_eq(TouchControls.stick_vector(Vector2(100, 100), Vector2(104, 100), 80.0), Vector2.ZERO)

func _tc() -> TouchControls:
	var tc := TouchControls.new()
	tc.screen = Vector2(1440, 648)
	return tc

func _touch(tc: TouchControls, i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	tc.handle(e)

func _drag(tc: TouchControls, i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	tc.handle(e)

func test_stick_moves_forward_and_right() -> void:
	var tc := _tc()
	_touch(tc, 0, Vector2(200, 450), true)
	_drag(tc, 0, Vector2(200, 380), Vector2(0, -70))
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	assert_true(v.y < -0.5, "前へ %s" % v)
	assert_near(v.x, 0.0, 0.05)
	_drag(tc, 0, Vector2(270, 450), Vector2(70, 70))
	v = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	assert_true(v.x > 0.5, "右へ %s" % v)
	assert_true(not Input.is_action_pressed("sprint"))
	_drag(tc, 0, Vector2(200 + tc.STICK_R * 1.6, 450), Vector2(60, 0))
	assert_true(Input.is_action_pressed("sprint"), "端まで倒すと走る")
	_touch(tc, 0, Vector2(270, 450), false)
	v = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	assert_eq(v, Vector2.ZERO, "離すと止まる")
	assert_true(not Input.is_action_pressed("sprint"))
	tc.free()

func test_buttons_press_actions() -> void:
	var tc := _tc()
	var lay := tc.layout()
	var idx := 1
	for action in ["attack", "jump", "interact", "guard", "skill_1", "skill_2", "skill_3", "dodge", "pause", "toggle_map", "tool_use"]:
		assert_true(lay.has(action), "ボタン %s" % action)
		_touch(tc, idx, lay[action]["at"], true)
		assert_true(Input.is_action_pressed(action), "押すと %s" % action)
		_touch(tc, idx, lay[action]["at"], false)
		assert_true(not Input.is_action_pressed(action), "離すと %s を離す" % action)
		idx += 1
	tc.free()

func test_buttons_are_finger_sized_and_apart() -> void:
	var tc := _tc()
	var lay := tc.layout()
	var keys := lay.keys()
	for a in keys:
		assert_true(lay[a]["r"] >= 34.0, "%s は指で押せる大きさ" % a)
		var p: Vector2 = lay[a]["at"]
		assert_true(p.x > 0 and p.x < tc.screen.x and p.y > 0 and p.y < tc.screen.y, "%s は画面の中" % a)
		for b in keys:
			if a != b:
				assert_true(p.distance_to(lay[b]["at"]) >= lay[a]["r"] + lay[b]["r"], "%s と %s が重ならない" % [a, b])
	tc.free()

func test_optional_buttons_hidden() -> void:
	var tc := _tc()
	tc.has_button = func(a): return a not in ["guard", "skill_2"]
	var lay := tc.layout()
	assert_true(not lay.has("guard"), "晶護がまだなら力のボタンは無い")
	assert_true(not lay.has("skill_2"))
	assert_true(lay.has("attack"))
	tc.free()

func test_hint_text_on_mobile() -> void:
	assert_eq(Mobile.hint_text("［E］で話す"), "［調べる］で話す")
	assert_eq(Mobile.hint_text("［左クリック］で剣を振る　［右クリック］で前転"), "［攻撃］で剣を振る　［回避］で前転")
	assert_eq(Mobile.hint_text("［W A S D］で歩く　［Shift］で走る　マウスで見回す"), "［左のスティック］で歩く　［スティックを端まで］で走る　右半分をなぞって見回す")
	assert_eq(Mobile.hint_text("［F］で結晶の盾"), "［力］で結晶の盾")
	assert_eq(Mobile.hint_text("ふつうの文"), "ふつうの文")
	assert_eq(Mobile.hint_text("技［1］：周りの敵を"), "［技1］：周りの敵を")
	assert_eq(Mobile.hint_text("Enter / クリック：使う　　I / Esc：閉じる"), "指で押す：使う　　右上の「閉じる」")

func test_close_button_while_menu_open() -> void:
	var tc := _tc()
	tc.close_with = "toggle_map"
	var lay := tc.layout()
	assert_eq(lay.keys(), ["close"], "地図の間は閉じるボタンだけ")
	_touch(tc, 0, lay["close"]["at"], true)
	tc._process(0.0)
	assert_true(Input.is_action_pressed("toggle_map"), "閉じるで地図のキー")
	_touch(tc, 0, lay["close"]["at"], false)
	assert_true(not tc.handle(TouchControls._ev_touch(1, Vector2(200, 450), true)), "メニューの間はスティックを出さない")
	Input.action_release("toggle_map")
	tc.free()
	var gm := GameMenu.new()
	assert_eq(TouchControls.close_action_for(gm), "ui_cancel")
	gm.free()

func test_right_side_drag_turns_camera() -> void:
	var tc := _tc()
	var got := []
	tc.look.connect(func(rel): got.append(rel))
	_touch(tc, 2, Vector2(900, 250), true)
	_drag(tc, 2, Vector2(940, 260), Vector2(40, 10))
	assert_eq(got.size(), 1)
	assert_eq(got[0], Vector2(40, 10))
	# 左のスティックと同時に使える
	_touch(tc, 3, Vector2(200, 450), true)
	_drag(tc, 3, Vector2(200, 380), Vector2(0, -70))
	_drag(tc, 2, Vector2(950, 260), Vector2(10, 0))
	assert_eq(got.size(), 2)
	assert_true(Input.get_vector("move_left", "move_right", "move_forward", "move_back").y < -0.5)
	assert_true(not Input.is_action_pressed("attack"), "カメラを回しても攻撃しない")
	_touch(tc, 2, Vector2(950, 260), false)
	_touch(tc, 3, Vector2(200, 380), false)
	tc.free()

func test_release_all_when_hidden() -> void:
	var tc := _tc()
	_touch(tc, 0, Vector2(200, 450), true)
	_drag(tc, 0, Vector2(200, 380), Vector2(0, -70))
	_touch(tc, 1, tc.layout()["attack"]["at"], true)
	tc.release_all()
	assert_true(not Input.is_action_pressed("attack"))
	assert_eq(Input.get_vector("move_left", "move_right", "move_forward", "move_back"), Vector2.ZERO)
	tc.free()

func test_shown_only_on_mobile() -> void:
	Mobile.force = 0
	assert_eq(TouchControls.wanted(), false, "PC では出ない")
	Mobile.force = 1
	assert_eq(TouchControls.wanted(), true)

func test_camera_touch_look() -> void:
	var yp := FollowCamera.touch_turn(0.0, -0.25, Vector2(100, 0))
	assert_true(yp.x < 0.0, "右へなぞると右を向く")
	assert_near(yp.y, -0.25)
	var down := FollowCamera.touch_turn(0.0, -0.25, Vector2(0, 2000))
	assert_near(down.y, -1.2, 0.001, "上下は限度まで")

func test_menu_button_scale_on_mobile() -> void:
	Mobile.force = 0
	var b := MenuStyle.button("x", func(): pass)
	assert_near(b.custom_minimum_size.y, 52.0)
	b.free()
	Mobile.force = 1
	b = MenuStyle.button("x", func(): pass)
	assert_true(b.custom_minimum_size.y >= 60.0, "スマホでは押しやすく")
	b.free()

func test_keyboard_shift() -> void:
	assert_near(TitleScreen.keyboard_shift(400.0, 500.0), 0.0, 0.001, "隠れないならずらさない")
	assert_near(TitleScreen.keyboard_shift(560.0, 330.0), 230.0, 0.001, "欄がキーボードの上に来るまで")
