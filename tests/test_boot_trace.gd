extends TestCase
## スマホの起動の記録（どこで止まったか）と、スマホだけの軽さ。PC 版は変わらないこと。

func after_each() -> void:
	Mobile.force = -1
	BootTrace.force = -1

func test_failure_text() -> void:
	assert_eq(BootTrace.failure_text({}), "", "記録なし")
	assert_eq(BootTrace.failure_text({"stage": "creator", "mem_mb": 500, "clean": true}), "", "きちんと終わった")
	var t := BootTrace.failure_text({"stage": "creator", "mem_mb": 512, "peak_mb": 640, "clean": false})
	assert_true(t.contains("外見選び"), t)
	assert_true(t.contains("512MB"), t)
	assert_true(t.contains("640MB"), t)
	assert_true(not (t.contains("開き直して")), "描き方を替えていなければ言わない")
	assert_true(BootTrace.failure_text({"stage": "creator", "clean": false}, true).contains("開き直して"))
	# 知らない段階は名前のまま
	assert_true(BootTrace.failure_text({"stage": "xyz", "clean": false}).contains("xyz"))

func test_gl_fallback_only_after_a_render_crash() -> void:
	var crash := {"stage": "creator", "clean": false}
	assert_true(BootTrace.wants_gl_fallback(crash, "mobile"))
	assert_true(not (BootTrace.wants_gl_fallback(crash, "gl_compatibility")), "もう OpenGL")
	assert_true(not (BootTrace.wants_gl_fallback({"stage": "creator", "clean": true}, "mobile")), "きちんと終わった")
	assert_true(not (BootTrace.wants_gl_fallback({"stage": "terrain", "clean": false}, "mobile")), "描く前（地形を作る途中）")
	assert_true(not (BootTrace.wants_gl_fallback({}, "mobile")))

func test_no_notice_on_pc() -> void:
	BootTrace.force = 0
	assert_true(not (BootTrace.enabled()))
	assert_eq(BootTrace.previous_failure(), "", "PC ではタイトルに出さない")
	BootTrace.mark("title") # 何もしない
	BootTrace.force = 1
	assert_true(BootTrace.enabled())

func test_sample_has_memory() -> void:
	var s := BootTrace.sample()
	for k in ["static_mb", "video_mb", "texture_mb", "nodes", "draws"]:
		assert_true(s.has(k), k)
	assert_true(s["static_mb"] > 0.0)

func test_mobile_scale_follows_screen() -> void:
	assert_near(Quality.mobile_scale(1080), 0.4)
	assert_near(Quality.mobile_scale(720), 0.5, 0.001, "低い画面は 0.5 まで")
	assert_near(Quality.mobile_scale(1440), 0.35, 0.001, "細かい画面でも 0.35 より下げない")
	assert_near(Quality.mobile_scale(0), 0.5)

func test_vegetation_shadow() -> void:
	Mobile.force = 0
	assert_true(Quality.vegetation_shadow(&"tree"))
	assert_true(Quality.vegetation_shadow(&"rock"))
	assert_true(not (Quality.vegetation_shadow(&"grass")))
	Mobile.force = 1
	assert_true(not (Quality.vegetation_shadow(&"tree")), "スマホは木の影なし")
	assert_true(not (Quality.vegetation_shadow(&"rock")))

func test_texture_shrinks_only_on_mobile() -> void:
	var path := "res://assets/textures/Grass004/Color.jpg"
	Mobile.force = 0
	var pc := Quality.texture(path)
	assert_eq(pc.get_width(), 1024, "PC はそのまま")
	assert_true(pc == load(path))
	Mobile.force = 1
	var m := Quality.texture(path)
	assert_eq(m.get_width(), Quality.MOBILE_TEX_MAX)
	assert_true(m.get_image().has_mipmaps())
	assert_true(Quality.texture(path) == m, "一度だけ縮める")

func test_lighten_npc() -> void:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	root.add_child(mi)
	Mobile.force = 0
	Quality.lighten_npc(root)
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "PC はそのまま")
	assert_near(mi.visibility_range_end, 0.0)
	Mobile.force = 1
	Quality.lighten_npc(root)
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_near(mi.visibility_range_end, Quality.MOBILE_NPC_RANGE)
	root.free()

func test_lod_threshold() -> void:
	var vp := SubViewport.new()
	var env := Environment.new()
	Mobile.force = 0
	Quality.apply(Quality.Level.LOW, vp, env)
	assert_near(vp.mesh_lod_threshold, 1.0)
	Mobile.force = 1
	Quality.apply(Quality.Level.LOW, vp, env)
	assert_near(vp.mesh_lod_threshold, Quality.MOBILE_LOD_THRESHOLD)
	vp.free()
