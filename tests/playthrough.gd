extends SceneTree
## Scripted play-through using real key events. Run with a display:
## godot --path . -s tests/playthrough.gd -- /output/dir
var scene
var frames: int = 0
var out_dir: String = "/tmp"
var fails: int = 0
var cash0: int = 0

func _initialize() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func key(k: int) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = k
	e.keycode = k
	scene._input(e)

func check(cond: bool, msg: String) -> void:
	print(("PASS: " if cond else "FAIL: ") + msg)
	if not cond:
		fails += 1

func shot(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])

func at(r: Rect2, off: Vector2) -> void:
	scene.player_pos = r.get_center() + off

func _process(_d: float) -> bool:
	frames += 1
	var g = scene.game
	match frames:
		2:
			g.save_path = ""
			scene.music_on = false
			if scene.music_player != null: scene.music_player.stop()
		200:
			shot("01_start")
			# Serve first customer at register.
			at(scene.register_r, Vector2(0, 55))
			cash0 = g.cash
		205:
			check(scene.focus == "register", "focus on register")
			key(KEY_E)
		210:
			check(g.cash > cash0, "checkout increased cash")
			shot("02_after_sale")
			at(scene.supplier_r, Vector2(0, 20))
		215:
			check(scene.focus == "supplier", "focus on supplier")
			key(KEY_E)
		220:
			check(g.carry == 0, "picked up coffee box")
			at(scene.shelf_rs[0], Vector2(0, 40))
		225:
			var before: int = g.stock[0]
			scene.set_meta("before", before)
			key(KEY_E)
		230:
			check(g.stock[0] == int(scene.get_meta("before")) + 6, "unpacked 6 coffee onto shelf")
			shot("03_stocked")
			key(KEY_TAB)
		235:
			check(scene.overlay == "learning", "Tab opens insights")
			shot("04_insights")
			key(KEY_R)
			key(KEY_ESCAPE)
			# Resolve the remaining orders by skipping, then close the day.
			at(scene.register_r, Vector2(0, 55))
		240:
			var guard: int = 0
			while not g.current().is_empty() and guard < 40:
				g.skip_customer()
				guard += 1
			at(scene.office_r, Vector2(0, 50))
		245:
			check(scene.focus == "office", "focus on office")
			key(KEY_E)
		250:
			check(scene.overlay == "office", "office opens")
			var day0: int = g.day
			scene.set_meta("day0", day0)
			key(KEY_1)
		255:
			check(g.day == int(scene.get_meta("day0")) + 1, "close day advances day (now %d)" % g.day)
			scene.overlay = "office"
			key(KEY_7)
			key(KEY_2)
		260:
			check(g.tier == 1, "demo boost + expand -> tier 1")
		265:
			scene.overlay = "office"
			key(KEY_7)
			key(KEY_2)
		270:
			check(g.tier == 2, "tier 2")
		275:
			key(KEY_7)
			key(KEY_2)
		280:
			check(g.tier == 3, "tier 3")
			scene.overlay = ""
		300:
			shot("05_supermarket")
			scene.overlay = "office"
			key(KEY_7)
			key(KEY_2)
		305:
			check(g.tier == 4, "tier 4 retail chain, layout=%d" % scene.layout_tier)
			scene.overlay = "office"
			key(KEY_6)
		310:
			check(g.locations >= 3, "branch opened (locations=%d)" % g.locations)
			scene.overlay = "map"
		320:
			shot("06_town_map")
			scene.overlay = ""
		340:
			shot("07_retail_chain")
			var s = load("res://scripts/economy.gd").new()
			s.save_path = "user://pt_test.json"
			s.cash = 777
			s.save_game()
			var s2 = load("res://scripts/economy.gd").new()
			s2.save_path = "user://pt_test.json"
			s2.load_game()
			check(s2.cash == 777, "save/load round trip")
			print("PLAYTHROUGH DONE, failures: ", fails)
			quit(1 if fails > 0 else 0)
	return false
