extends Node2D

const Economy = preload("res://scripts/economy.gd")
const W = 1152
const H = 720
const FLOOR_STYLES = ["stone", "wood", "wood", "tile", "tile"]
const WALL_FILES = ["", "wall_blue", "wall_stone", "wall_blue", "wall_stone"]
const TIER_BLURB = ["Open-air stall", "Small shop", "Mini-market", "Supermarket", "Retail chain flagship"]
const ASSETS = "res://assets/"
const SHELF_SPRITES = ["gondola_shelf", "bread_rack", "chiller_multideck", "chiller_multideck", "produce_stand"]
const PRODUCT_FILES = ["coffee", "snacks", "water", "juice", "fruit"]
const CUSTOMER_KINDS = ["woman", "woman_green", "man_blue", "woman_purple", "man_green"]
const SFX_FILES = {"bell": "01-door-bell-A.ogg", "key": "02-key-turn-A.ogg", "drawer_open": "03-drawer-open-A.ogg", "drawer_shut": "04-drawer-shut-A.ogg", "coin": "05-coin-drop-A.ogg", "change": "06-count-change-B.ogg", "bag": "09-bag-fold-A.ogg", "receipt": "10-receipt-tear-A.ogg", "ready": "11-order-ready-C.ogg", "close": "12-shift-close-A.ogg"}
const COLORS = [Color("bd815c"), Color("e0a94f"), Color("6cbac5"), Color("e88464"), Color("9eb66b")]
const INK = Color("2d3932")
const CREAM = Color("fff3d5")
const PAPER = Color("f8eaca")
const GREEN = Color("40775d")
const GOLD = Color("e9bb69")
const MUTED = Color("77826b")
const DARK = Color("20372f")
const WHITE = Color("fff8e7")
const SPEED = 205.0
var game = Economy.new()
var play_area: Rect2 = Rect2(39, 113, 759, 549)
var supplier_r: Rect2
var office_r: Rect2
var register_r: Rect2
var shelf_rs: Array = []
var decor_blocks: Array = []
var decor_gondolas: Array = []
var decor_chillers: Array = []
var decor_promos: Array = []
var window_xs: Array = []
var spawn_pos: Vector2
var player_start: Vector2
var layout_tier: int = -1
var player_pos = Vector2(378, 533)
var facing = Vector2.DOWN
var moving: bool = false
var anim: float = 0.0
var notice: String = "Welcome! Walk to the register to serve your first customer."
var overlay: String = ""
var focus: String = ""
var shelf_focus: int = -1
var customer_pos = Vector2(745, 625)
var customer_goal = Vector2(690, 438)
var last_cursor: int = -1
var cashier_clock: float = 0.0
var confirmation: bool = false
var font: Font
var tex_cache: Dictionary = {}
var floor_tex: ImageTexture
var sfx: Dictionary = {}
var sfx_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var music_on: bool = true

func _ready() -> void:
	font = ThemeDB.fallback_font
	game.load_game()
	if not game.save_error.is_empty():
		notice = game.save_error
	get_window().min_size = Vector2i(800, 500)
	apply_layout()
	setup_audio()
	queue_redraw()

func _process(delta: float) -> void:
	anim += delta
	if game.tier != layout_tier:
		apply_layout()
	if overlay.is_empty():
		var dir = Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir.x -= 1
		if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir.x += 1
		if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			dir.y -= 1
		if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			dir.y += 1
		moving = dir != Vector2.ZERO
		if moving:
			facing = dir.normalized()
			var step = facing * SPEED * minf(delta, 0.05)
			var next = player_pos + Vector2(step.x, 0)
			if walkable(next):
				player_pos = next
			next = player_pos + Vector2(0, step.y)
			if walkable(next):
				player_pos = next
	else:
		moving = false
	find_focus()
	if last_cursor != game.cursor:
		if last_cursor != -1 and game.cursor < game.orders.size():
			play("bell")
		last_cursor = game.cursor
		customer_pos = spawn_pos
		cashier_clock = 0.0
	customer_pos = customer_pos.move_toward(customer_goal, delta * 155.0)
	if game.cashier and overlay.is_empty() and not game.current().is_empty() and customer_pos.distance_to(customer_goal) < 3.0:
		cashier_clock += delta
		if cashier_clock >= 1.1 and game.can_sell(game.current()):
			var before_cash: int = game.cash
			notice = "Cashier: " + game.checkout()
			if game.cash > before_cash:
				play("coin")
			cashier_clock = 0.0
	queue_redraw()


# ---------------------------------------------------------------------------
# Layouts: the shop physically grows with the business tier.
# tier 0-1 use a compact floor plan inside a town block; tier 2+ fill the whole building.
# ---------------------------------------------------------------------------
func apply_layout() -> void:
	var first: bool = layout_tier == -1
	layout_tier = game.tier
	var t: int = game.tier
	decor_blocks = []
	decor_gondolas = []
	decor_chillers = []
	decor_promos = []
	if t < 2:
		play_area = Rect2(129, 175, 560, 470)
		var o: Vector2 = play_area.position
		supplier_r = Rect2(o + Vector2(8, 96), Vector2(116, 96))
		office_r = Rect2(o + Vector2(430, 84), Vector2(128, 68))
		register_r = Rect2(o + Vector2(415, 225), Vector2(134, 65))
		shelf_rs = [Rect2(o + Vector2(144, 106), Vector2(128, 64)), Rect2(o + Vector2(284, 106), Vector2(128, 64)), Rect2(o + Vector2(144, 266), Vector2(128, 64)), Rect2(o + Vector2(284, 266), Vector2(128, 64)), Rect2(o + Vector2(14, 350), Vector2(128, 64))]
		window_xs = [o.x + 120.0, o.x + 330.0]
		player_start = o + Vector2(270, 400)
	else:
		play_area = Rect2(39, 113, 759, 549)
		supplier_r = Rect2(62, 155, 116, 96)
		office_r = Rect2(660, 176, 128, 68)
		register_r = Rect2(628, 337, 134, 65)
		shelf_rs = [Rect2(205, 196, 128, 64), Rect2(360, 196, 128, 64), Rect2(515, 196, 128, 64), Rect2(205, 366, 128, 64), Rect2(360, 366, 128, 64)]
		window_xs = [58.0, 126.0, 650.0, 718.0]
		player_start = Vector2(378, 533)
		decor_blocks.append(Rect2(44, 590, 96, 66))
		if t >= 3:
			# Supermarket: chillers on the back wall and gondola aisle on the left.
			decor_chillers = [Vector2(58, 114), Vector2(126, 114), Vector2(650, 114), Vector2(718, 114)]
			decor_gondolas = [Vector2(58, 330), Vector2(58, 404), Vector2(58, 478)]
			for g in decor_gondolas:
				decor_blocks.append(Rect2(g + Vector2(8, 6), Vector2(48, 54)))
		if t >= 4:
			# Retail chain flagship: promo stands in the central aisle.
			for gy in [330, 404, 478]:
				decor_gondolas.append(Vector2(132, gy))
				decor_blocks.append(Rect2(140, gy + 6, 48, 54))
			decor_promos = [Vector2(300, 286), Vector2(446, 286), Vector2(560, 470)]
			for pp in decor_promos:
				decor_blocks.append(Rect2(pp + Vector2(18, 8), Vector2(28, 50)))
	var g0: Vector2 = register_r.position + Vector2(62, 101)
	customer_goal = g0
	spawn_pos = g0 + Vector2(55, 104)
	customer_pos = spawn_pos
	floor_tex = make_floor(FLOOR_STYLES[t])
	if first and game.cursor == 0:
		player_pos = player_start
	elif not first:
		player_pos = player_start
		notice = "Your business grew: %s! Look around the new space." % Economy.FORMATS[t]
	elif not walkable(player_pos):
		player_pos = player_start

func walkable(p: Vector2) -> bool:
	if not play_area.grow(-12).has_point(p):
		return false
	for r in [supplier_r, office_r, register_r] + decor_blocks:
		if r.grow(12).has_point(p):
			return false
	for i in range(game.available()):
		if shelf_rs[i].grow(12).has_point(p):
			return false
	return true

func distance_to_rect(p: Vector2, r: Rect2) -> float:
	var closest = Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return p.distance_to(closest)

func find_focus() -> void:
	focus = ""
	shelf_focus = -1
	var best: float = 43.0
	for pair in [["supplier", supplier_r], ["office", office_r], ["register", register_r]]:
		var dist: float = distance_to_rect(player_pos, pair[1])
		if dist < best:
			best = dist
			focus = pair[0]
	for i in range(game.available()):
		var dist: float = distance_to_rect(player_pos, shelf_rs[i])
		if dist < best:
			best = dist
			focus = "shelf"
			shelf_focus = i

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_F11:
		if get_window().mode == Window.MODE_FULLSCREEN:
			get_window().mode = Window.MODE_WINDOWED
		else:
			get_window().mode = Window.MODE_FULLSCREEN
		return
	if key == KEY_ESCAPE:
		overlay = ""
		confirmation = false
		return
	if key == KEY_P:
		toggle_music()
		return
	if key == KEY_TAB:
		toggle_overlay("learning")
		return
	if key == KEY_M:
		toggle_overlay("map")
		return
	if key == KEY_H:
		toggle_overlay("help")
		return
	if not overlay.is_empty():
		overlay_input(key)
		return
	if key == KEY_E:
		interact()
	elif key == KEY_F and focus == "register":
		notice = game.skip_customer()
		play("receipt")
	elif focus == "supplier" and (key == KEY_Q or key == KEY_R):
		game.selected = posmod(game.selected + (-1 if key == KEY_Q else 1), game.available())
		game.save_game()
	elif focus == "shelf" and (key == KEY_Q or key == KEY_R):
		game.change_price(shelf_focus, -25 if key == KEY_Q else 25)
		notice = "%s price is now %s." % [Economy.NAMES[shelf_focus], game.money(game.prices[shelf_focus])]

func toggle_overlay(which: String) -> void:
	overlay = "" if overlay == which else which
	confirmation = false

func interact() -> void:
	match focus:
		"supplier":
			var had_box: bool = game.carry >= 0
			notice = game.buy_box(game.selected)
			if not had_box and game.carry >= 0:
				play("bag")
		"shelf":
			var was_carrying: bool = game.carry >= 0
			notice = game.put_box(shelf_focus)
			if was_carrying and game.carry < 0:
				play("drawer_shut")
		"register":
			if customer_pos.distance_to(customer_goal) > 15.0 and not game.current().is_empty():
				notice = "Customer is walking to the register."
			else:
				var cash_before: int = game.cash
				notice = game.checkout()
				if game.cash > cash_before:
					play("drawer_open")
					play("coin")
					play("change")
		"office":
			overlay = "office"
			play("key")
		_:
			notice = "Walk next to a shelf, delivery dock, register or office."

func overlay_input(key: int) -> void:
	if overlay == "office":
		match key:
			KEY_1:
				notice = game.close_day()
				overlay = ""
				play("close")
			KEY_2:
				var tier_before: int = game.tier
				notice = game.upgrade()
				if game.tier > tier_before:
					play("ready")
			KEY_3:
				var had_cashier: bool = game.cashier
				notice = game.hire("cashier")
				if game.cashier and not had_cashier:
					play("ready")
			KEY_4:
				var had_assistant: bool = game.assistant
				notice = game.hire("assistant")
				if game.assistant and not had_assistant:
					play("ready")
			KEY_5:
				if game.assistant:
					game.auto_stock = not game.auto_stock
					game.save_game()
					notice = "Automatic orders " + ("enabled." if game.auto_stock else "disabled.")
				else:
					notice = "Hire a stock assistant first."
			KEY_6:
				notice = game.branch()
			KEY_7:
				# Demo shortcut for reviewers: jump to the next upgrade's unlock day and add cash.
				var nxt: int = mini(game.tier + 1, Economy.UNLOCK_DAY.size() - 1)
				game.day = maxi(game.day, Economy.UNLOCK_DAY[nxt])
				game.cash += 50000
				game.save_game()
				notice = "Demo boost: day %d, +$500. Now press 2 to expand." % game.day
			KEY_N:
				if confirmation:
					game = Economy.new()
					game.save_game()
					player_pos = player_start
					notice = "Fresh start. Welcome to the street stall!"
					overlay = ""
					confirmation = false
				else:
					confirmation = true
					notice = "Press N again to erase this game, or Esc to cancel."
	elif overlay == "learning" and key == KEY_R:
		game.reset_learning()
		notice = "Forecast reset; cash, employees and stock preserved."

# Drawing helpers. All artwork is original procedural 2D geometry.
func box(r: Rect2, c: Color) -> void:
	draw_rect(r, c)

func outline(r: Rect2, c: Color, width: float = 1.0) -> void:
	draw_rect(r, c, false, width)

func label_at(p: Vector2, value: String, size: int = 16, color: Color = INK) -> void:
	draw_string(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func centered(p: Vector2, value: String, size: int = 16, color: Color = INK) -> void:
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	label_at(Vector2(p.x - width / 2.0, p.y), value, size, color)

func card(r: Rect2, color: Color = PAPER) -> void:
	box(Rect2(r.position + Vector2(0, 4), r.size), Color("00000025"))
	box(r, color)
	outline(r, Color("283a302d"))

func wrap_text(p: Vector2, value: String, width: float, size: int = 15, color: Color = INK, spacing: int = 22) -> void:
	var line: String = ""
	var y: float = p.y
	for word in value.split(" "):
		var test: String = word if line.is_empty() else line + " " + word
		if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and not line.is_empty():
			label_at(Vector2(p.x, y), line, size, color)
			y += spacing
			line = word
		else:
			line = test
	if not line.is_empty():
		label_at(Vector2(p.x, y), line, size, color)

func _draw() -> void:
	if font == null:
		return
	box(Rect2(0, 0, W, H), Color("eee1c3"))
	draw_world()
	draw_hud()
	if not overlay.is_empty():
		draw_overlay()

# ---------------------------------------------------------------------------
# Asset helpers
# ---------------------------------------------------------------------------
func tex(path: String) -> Texture2D:
	if not tex_cache.has(path):
		tex_cache[path] = load(ASSETS + path)
	return tex_cache[path]

func product_tex(i: int) -> Texture2D:
	return tex("products/%s.png" % PRODUCT_FILES[i])

## Draw a texture at an integer pixel scale (top-left anchored).
func spr(path: String, pos: Vector2, scale: float = 2.0, tint: Color = Color.WHITE) -> void:
	var t: Texture2D = tex(path)
	if t == null:
		return
	draw_texture_rect(t, Rect2(pos.round(), t.get_size() * scale), false, tint)

## Draw a texture fitted (aspect preserved) and centered inside a rect.
func icon_fit(t: Texture2D, r: Rect2, tint: Color = Color.WHITE) -> void:
	if t == null:
		return
	var sz: Vector2 = t.get_size()
	var k: float = minf(r.size.x / sz.x, r.size.y / sz.y)
	var out: Vector2 = sz * k
	draw_texture_rect(t, Rect2((r.get_center() - out / 2.0).round(), out.round()), false, tint)

func make_floor(style: String = "wood") -> ImageTexture:
	var img := Image.create(int(play_area.size.x), int(play_area.size.y), false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var w: int = img.get_width()
	var h: int = img.get_height()
	if style == "tile":
		for yy in range(h):
			for xx in range(w):
				var cell: bool = ((xx / 32) + (yy / 32)) % 2 == 0
				var c: Color = Color("e8ece6") if cell else Color("cddfd9")
				if xx % 32 == 0 or yy % 32 == 0:
					c = Color("aebfb8")
				elif (xx * 5 + yy * 11) % 37 == 0:
					c = c.darkened(0.04)
				img.set_pixel(xx, yy, c)
		return ImageTexture.create_from_image(img)
	if style == "stone":
		for yy in range(h):
			for xx in range(w):
				var row: int = yy / 40
				var off: int = 0 if row % 2 == 0 else 32
				var cx: int = (xx + off) / 64
				var c: Color = Color("b8b3a6") if (cx + row) % 3 != 0 else Color("c4bfb1")
				if (xx + off) % 64 == 0 or yy % 40 == 0:
					c = Color("8f8a7d")
				elif (xx * 3 + yy * 7) % 31 == 0:
					c = c.darkened(0.06)
				img.set_pixel(xx, yy, c)
		return ImageTexture.create_from_image(img)
	var plank_h: int = 22
	var tones: Array = [Color("d9b98a"), Color("d1af80"), Color("dcbf92"), Color("cfa978")]
	var seam: Color = Color("b48f62")
	var row2: int = 0
	var y: int = 0
	while y < h:
		var x: int = -rng.randi_range(0, 90)
		while x < w:
			var plank_w: int = rng.randi_range(110, 190)
			var base: Color = tones[rng.randi() % tones.size()]
			for yy in range(y, mini(y + plank_h, h)):
				for xx in range(maxi(x, 0), mini(x + plank_w, w)):
					var c: Color = base
					if yy == y or xx == x:
						c = seam
					elif (xx * 7 + yy * 13 + row2 * 31) % 29 == 0:
						c = base.darkened(0.05)
					img.set_pixel(xx, yy, c)
			x += plank_w
		y += plank_h
		row2 += 1
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------------------
# Audio
# ---------------------------------------------------------------------------
func setup_audio() -> void:
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	for key in SFX_FILES:
		var s = load(ASSETS + "audio/sfx/" + SFX_FILES[key])
		if s != null:
			sfx[key] = s
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -14.0
	var m = load(ASSETS + "audio/music/espresso_shift.mp3")
	if m != null:
		if "loop" in m:
			m.loop = true
		music_player.stream = m
		add_child(music_player)
		music_player.play()

func play(name: String) -> void:
	if sfx.has(name) and sfx_player != null:
		# One-shot players so overlapping cues (coin + change) don't cut each other.
		var p := AudioStreamPlayer.new()
		p.stream = sfx[name]
		p.volume_db = -4.0
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()

func toggle_music() -> void:
	music_on = not music_on
	if music_player != null and music_player.stream != null:
		if music_on:
			music_player.play()
		else:
			music_player.stop()
	notice = "Music " + ("on." if music_on else "off.")

# ---------------------------------------------------------------------------
# World drawing (sprites from the asset packs in res://assets)
# ---------------------------------------------------------------------------
func draw_surroundings() -> void:
	var small: bool = game.tier < 2
	if not small:
		box(Rect2(20, 92, 797, 584), Color("5b4a3a"))
		box(Rect2(27, 100, 783, 566), Color("7a6350"))
		return
	# Town block: grass, pavement, a strip of road.
	box(Rect2(20, 92, 797, 584), Color("6f9a55"))
	for gy in range(96, 670, 18):
		for gx in range(24 + (gy / 18 % 2) * 9, 812, 18):
			box(Rect2(gx, gy, 3, 3), Color("7fae63"))
	var pave: Rect2 = play_area.grow(26)
	box(pave, Color("c9c3b0"))
	outline(pave, Color("9d977f"), 3)
	box(Rect2(20, 650, 797, 26), Color("565c5e"))
	for rx in range(30, 800, 60):
		box(Rect2(rx, 662, 30, 3), Color("e8dfae"))
	# Neighbouring trees.
	for tp in [Vector2(70, 150), Vector2(750, 150), Vector2(70, 520), Vector2(755, 520), Vector2(70, 330), Vector2(750, 330)]:
		if not pave.grow(10).has_point(tp):
			draw_plant(tp)

func draw_walls() -> void:
	var o: Vector2 = play_area.position
	var tier: int = game.tier
	if tier == 0:
		# Open-air stall: striped awning on posts, no walls.
		var aw := Rect2(o.x - 8, o.y, play_area.size.x + 16, 40)
		box(Rect2(aw.position + Vector2(0, 40), Vector2(aw.size.x, 10)), Color("00000030"))
		var stripes: int = int(aw.size.x / 28.0)
		for i in range(stripes + 1):
			var sx: float = aw.position.x + i * 28.0
			var c: Color = Color("c4503f") if i % 2 == 0 else Color("f4e6c4")
			box(Rect2(sx, aw.position.y, minf(28.0, aw.end.x - sx), 34), c)
			draw_circle(Vector2(sx + 14, aw.position.y + 34), 14, c)
		box(Rect2(o.x - 6, o.y + 34, 8, play_area.size.y - 34), Color("6b4a30"))
		box(Rect2(play_area.end.x - 2, o.y + 34, 8, play_area.size.y - 34), Color("6b4a30"))
		box(Rect2(o.x + play_area.size.x / 2.0 - 160, o.y + 50, 320, 25), Color("2f5a46"))
		outline(Rect2(o.x + play_area.size.x / 2.0 - 160, o.y + 50, 320, 25), Color("e9bb69"), 2)
		centered(Vector2(o.x + play_area.size.x / 2.0, o.y + 68), "STREET STALL", 13, WHITE)
		return
	var wall: Texture2D = tex("tiles/%s.png" % WALL_FILES[tier])
	var x: float = o.x
	while x < play_area.end.x:
		var w: float = minf(94.0, play_area.end.x - x)
		draw_texture_rect_region(wall, Rect2(x, o.y, w, 48), Rect2(0, 0, w / 2.0, 24))
		x += 94.0
	box(Rect2(o.x, o.y + 47, play_area.size.x, 6), Color("5b3d28"))
	box(Rect2(o.x, o.y + 53, play_area.size.x, 3), Color("00000030"))
	if small_side_walls():
		box(Rect2(o.x - 8, o.y, 8, play_area.size.y + 8), Color("5b3d28"))
		box(Rect2(play_area.end.x, o.y, 8, play_area.size.y + 8), Color("5b3d28"))
	if decor_chillers.is_empty():
		for wx in window_xs:
			spr("tiles/window.png", Vector2(wx, o.y + 9), 3.0)
	for c in decor_chillers:
		spr("props/chiller_multideck.png", c, 2.0)
	var cx: float = o.x + play_area.size.x / 2.0
	box(Rect2(cx - 180, o.y + 13, 360, 25), Color("2f5a46"))
	outline(Rect2(cx - 180, o.y + 13, 360, 25), Color("e9bb69"), 2)
	centered(Vector2(cx, o.y + 31), Economy.FORMATS[tier].to_upper(), 13, WHITE)

func small_side_walls() -> bool:
	return game.tier == 1

func draw_world() -> void:
	draw_surroundings()
	draw_texture(floor_tex, play_area.position)
	draw_walls()
	# Entrance mat and door at the bottom-right of the building.
	var door := Rect2(play_area.end.x - 94, play_area.end.y - 22, 78, 23)
	box(Rect2(play_area.position.x + 2, play_area.end.y - 15, play_area.size.x - 4, 15), Color("5b3d28"))
	box(door, Color("2f5a46"))
	centered(door.get_center() + Vector2(0, 4), "ENTRANCE", 10, WHITE)
	spr("tiles/rug_blue.png", Vector2(door.position.x + 7, door.position.y - 28), 2.0)
	# Queue rug under the waiting customers.
	spr("tiles/rug_red.png", customer_goal + Vector2(-73, -2), 3.0, Color(1, 1, 1, 0.92))
	# Decorations.
	if game.tier >= 2:
		if game.tier < 3:
			draw_plant(play_area.position + Vector2(21, 217))
		draw_plant(play_area.end - Vector2(18, 22))
	for g in decor_gondolas:
		spr("props/gondola_shelf.png", g, 2.0)
	for pp in decor_promos:
		spr("props/promo_stand.png", pp, 2.0)
	var cart_at: Vector2 = play_area.position + Vector2(7, play_area.size.y - 66)
	spr("props/shopping_cart.png", cart_at, 2.0)
	spr("props/hand_basket.png", cart_at + Vector2(58, 26), 2.0)
	if game.tier >= 3:
		spr("props/cart_corral.png", cart_at + Vector2(60, -10), 2.0)
	for i in range(5):
		if i < game.available():
			draw_shelf(i)
		else:
			var r: Rect2 = shelf_rs[i]
			box(r, Color("00000018"))
			outline(r, Color("a8895c"), 2)
			centered(r.get_center() + Vector2(0, 5), "Future shelf", 12, Color("5b4a3a"))
	draw_supplier()
	draw_office()
	draw_register()
	# Staff.
	if game.cashier:
		draw_person(register_r.position + Vector2(63, -7), "woman_purple", Vector2.DOWN, false)
	if game.assistant:
		draw_person(supplier_r.position + Vector2(88, 160), "man_green", Vector2.DOWN, false)
	# Waiting customers (back of the queue first so nearer ones overlap them).
	var left: int = game.orders.size() - game.cursor
	for i in range(mini(3, maxi(0, left - 1)), 0, -1):
		draw_person(customer_goal + Vector2(4 + (i % 2) * 24, 30 + i * 40), customer_kind(game.cursor + i), Vector2.UP, false)
	if left > 0:
		var walking: bool = customer_pos.distance_to(customer_goal) > 3.0
		var dir: Vector2 = (customer_goal - customer_pos).normalized() if walking else Vector2.UP
		draw_person(customer_pos, customer_kind(game.cursor), dir, walking)
		if not walking:
			var order: Dictionary = game.current()
			var speech := Rect2(customer_pos + Vector2(-190, -52), Vector2(128, 30))
			card(speech, WHITE)
			icon_fit(product_tex(int(order.item)), Rect2(speech.position + Vector2(4, 2), Vector2(24, 24)))
			label_at(speech.position + Vector2(32, 19), "%s x%d" % [Economy.NAMES[order.item], order.qty], 12)
	draw_person(player_pos, "man", facing, moving)
	if game.carry >= 0:
		var cp: Vector2 = player_pos + Vector2(-16, -92)
		spr("props/stock_boxes.png", cp, 1.0)
		icon_fit(product_tex(game.carry), Rect2(cp + Vector2(6, 9), Vector2(20, 20)))
	# Context prompt below the shop.
	box(Rect2(20, 681, 797, 28), DARK)
	label_at(Vector2(32, 700), context_text(), 13, WHITE)

func customer_kind(n: int) -> String:
	return CUSTOMER_KINDS[posmod(n + game.day, CUSTOMER_KINDS.size())]

func context_text() -> String:
	match focus:
		"supplier": return "E  Collect delivery  |  Q / R  Select product"
		"shelf": return "E  Unpack matching box  |  Q / R  Lower / raise price"
		"register": return "E  Checkout customer  |  F  Skip order (no time limit)"
		"office": return "E  Open business office"
	return "WASD / arrows  Walk     E  Interact     TAB  Insights     M  Town map     H  Help     P  Music"

func highlight(r: Rect2, active: bool) -> void:
	if active:
		outline(r.grow(4), Color("fff3bb"), 3)

## Small dark plaque with centered text, readable on any floor color.
func tag(c: Vector2, value: String, size: int = 12, color: Color = WHITE) -> void:
	var w: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 16.0
	var r := Rect2(c.x - w / 2.0, c.y - size - 3, w, size + 9)
	box(r, Color("20372fe0"))
	outline(r, Color("e9bb69aa"), 1)
	label_at(Vector2(c.x - w / 2.0 + 8, c.y), value, size, color)

func draw_shelf(i: int) -> void:
	var r: Rect2 = shelf_rs[i]
	var empty: bool = int(game.stock[i]) <= 0
	box(Rect2(r.position + Vector2(2, r.size.y - 6), Vector2(r.size.x - 4, 8)), Color("00000028"))
	spr("props/%s.png" % SHELF_SPRITES[i], r.position, 2.0, Color(1, 1, 1, 1) if not empty else Color(0.82, 0.82, 0.86))
	# Product tile on the right half: the shelf's identity; fades when sold out.
	box(Rect2(r.position + Vector2(68, 6), Vector2(56, 52)), Color("f4e6c4"))
	outline(Rect2(r.position + Vector2(68, 6), Vector2(56, 52)), Color("8b6a4c"), 2)
	icon_fit(product_tex(i), Rect2(r.position + Vector2(72, 8), Vector2(48, 48)), Color.WHITE if not empty else Color(1, 1, 1, 0.3))
	# Stock pips under the tile (max 12 shown).
	for n in range(mini(12, int(game.stock[i]))):
		box(Rect2(r.position + Vector2(6 + n * 10, 70), Vector2(7, 7)), Color("40775d"))
	tag(r.position + Vector2(64, -4), Economy.NAMES[i].to_upper(), 12)
	tag(r.position + Vector2(64, 96), "%d in stock  %s" % [game.stock[i], game.money(game.prices[i])], 12)
	highlight(r, focus == "shelf" and shelf_focus == i)

func draw_supplier() -> void:
	box(Rect2(supplier_r.position + Vector2(0, 8), Vector2(supplier_r.size.x, supplier_r.size.y - 8)), Color("00000022"))
	outline(Rect2(supplier_r.position + Vector2(0, 8), Vector2(supplier_r.size.x, supplier_r.size.y - 8)), Color("e9bb69"), 2)
	spr("props/pallet_jack.png", supplier_r.position + Vector2(-2, 36), 2.0)
	spr("props/stock_boxes.png", supplier_r.position + Vector2(62, 30), 2.0)
	var sel: Rect2 = Rect2(supplier_r.position + Vector2(8, 14), Vector2(40, 40))
	box(sel, Color("f4e6c4"))
	outline(sel, Color("8b6a4c"), 2)
	icon_fit(product_tex(game.selected), sel.grow(-3))
	tag(supplier_r.position + Vector2(64, 4), "DELIVERIES", 12)
	tag(supplier_r.position + Vector2(64, 119), Economy.NAMES[game.selected] + " x6  " + game.money(Economy.COST[game.selected] * Economy.BOX_SIZE), 12, Color("a8d8a1"))
	highlight(supplier_r, focus == "supplier")

func draw_office() -> void:
	box(Rect2(office_r.position + Vector2(4, 56), Vector2(120, 10)), Color("00000028"))
	spr("props/self_checkout.png", office_r.position + Vector2(4, 2), 2.0)
	spr("props/card_terminal.png", office_r.position + Vector2(70, 4), 2.0)
	spr("props/price_gun.png", office_r.position + Vector2(76, 38), 1.0)
	tag(office_r.position + Vector2(64, -2), "OFFICE", 12)
	tag(office_r.position + Vector2(64, 86), "End day / expand", 12)
	highlight(office_r, focus == "office")

func draw_register() -> void:
	box(Rect2(register_r.position + Vector2(4, 54), Vector2(126, 10)), Color("00000028"))
	spr("props/checkout_counter.png", register_r.position + Vector2(2, 8), 2.0)
	spr("props/checkout_counter.png", register_r.position + Vector2(70, 8), 2.0)
	spr("props/card_terminal.png", register_r.position + Vector2(4, -8), 1.0)
	tag(register_r.position + Vector2(-36, 20), "CHECKOUT", 12)
	highlight(register_r, focus == "register")

func draw_plant(p: Vector2) -> void:
	box(Rect2(p + Vector2(-16, 2), Vector2(32, 8)), Color("00000026"))
	spr("tiles/plant_big.png", p + Vector2(-18, -56), 2.0)

## kind = file stem in assets/characters (e.g. "man", "woman_green"); sheet is 4 cols x 8 rows of 32px frames:
## rows 0-3 idle (down, left, right, up), rows 4-7 walking in the same order.
func draw_person(p: Vector2, kind: String, dir: Vector2, walking: bool) -> void:
	var t: Texture2D = tex("characters/%s.png" % kind)
	if t == null:
		return
	var row: int = 0
	if absf(dir.x) > absf(dir.y) + 0.1:
		row = 1 if dir.x < 0 else 2
	elif dir.y < 0:
		row = 3
	if walking:
		row += 4
	var col: int = int(anim * 8.0) % 4 if walking else int(anim * 2.0) % 4
	var src := Rect2(col * 32, row * 32, 32, 32)
	var dst := Rect2((p + Vector2(-48, -73)).round(), Vector2(96, 96))
	var shadow: Texture2D = tex("characters/%s_shadow.png" % kind)
	if shadow != null:
		draw_texture_rect_region(shadow, dst, src, Color(1, 1, 1, 0.8))
	draw_texture_rect_region(t, dst, src)

func draw_hud() -> void:
	box(Rect2(0,0,W,81), DARK)
	label_at(Vector2(23,32), "RETAIL EMPIRE", 25, WHITE)
	label_at(Vector2(24,54), "COZY SHOP  /  OWNER'S JOURNEY", 11, Color("b3c8aa"))
	label_at(Vector2(332,25), "CASH", 11, Color("b3c8aa"))
	label_at(Vector2(332,54), game.money(game.cash), 28, Color("f4d394"))
	label_at(Vector2(540,25), "DAY", 11, Color("b3c8aa"))
	label_at(Vector2(540,54), "%02d" % game.day, 28, WHITE)
	label_at(Vector2(665,25), "BUSINESS", 11, Color("b3c8aa"))
	label_at(Vector2(665,53), Economy.FORMATS[game.tier], 21, WHITE)
	label_at(Vector2(935,25), "LOCATIONS", 11, Color("b3c8aa"))
	label_at(Vector2(935,53), "%d / 5" % game.locations, 24, WHITE)
	# Sidebar: current order, stock, day objectives and useful status.
	card(Rect2(833,94,300,190), CREAM)
	label_at(Vector2(850,118), "CURRENT CUSTOMER", 12, GREEN)
	var order: Dictionary = game.current()
	if order.is_empty():
		label_at(Vector2(850,150), "Queue complete!", 22)
		wrap_text(Vector2(850,177), "Visit the office to close your day. Restock first if you want.", 266)
	else:
		var item: int = int(order.item)
		box(Rect2(850,130,45,45), Color("f4e6c4"))
		outline(Rect2(850,130,45,45), Color("8b6a4c"), 2)
		icon_fit(product_tex(item), Rect2(852,132,41,41))
		label_at(Vector2(908,151), "%s x%d" % [Economy.NAMES[item], order.qty], 22)
		label_at(Vector2(908,173), "Budget " + game.money(order.budget), 13, MUTED)
		label_at(Vector2(850,204), "Total   " + game.money(int(game.prices[item])*int(order.qty)), 18)
		var can: bool = game.can_sell(order)
		label_at(Vector2(850,228), "Ready at register" if can else "Check shelf stock / price", 14, GREEN if can else Color("a15e40"))
	label_at(Vector2(850,264), "%d / %d orders handled" % [game.cursor, game.orders.size()], 13, MUTED)
	card(Rect2(833,295,300,158))
	label_at(Vector2(850,320), "SHELF INVENTORY", 12, GREEN)
	for i in range(game.available()):
		var y: int = 342+i*22
		icon_fit(product_tex(i), Rect2(849,y-15,18,18))
		label_at(Vector2(871,y), Economy.NAMES[i], 14)
		label_at(Vector2(1011,y), "%d  |  +%d" % [game.stock[i],game.recommended(i)], 14, GREEN if game.stock[i]>0 else Color("a15e40"))
	label_at(Vector2(850,441), "Stock  |  suggested purchase", 11, MUTED)
	card(Rect2(833,464,300,109), Color("e4e8c8"))
	label_at(Vector2(850,488), "TODAY IN TOWN", 12, GREEN)
	label_at(Vector2(850,511), Economy.EVENTS[game.event_index()], 17)
	wrap_text(Vector2(850,534), Economy.EVENT_NOTES[game.event_index()], 266, 13, MUTED, 17)
	card(Rect2(833,584,300,125), Color("f5dfae"))
	label_at(Vector2(850,607), "SHOP LOG", 12, GREEN)
	wrap_text(Vector2(850,630), game.save_error if not game.save_error.is_empty() else notice, 266, 14, INK, 18)
	if game.carry >= 0:
		label_at(Vector2(850,695), "Carrying: " + Economy.NAMES[game.carry] + " x6", 12, GREEN)

func draw_overlay() -> void:
	box(Rect2(0,0,W,H), Color("192b24c8"))
	card(Rect2(102,88,948,550), CREAM)
	box(Rect2(102,88,948,64), DARK)
	label_at(Vector2(128,128), {"office":"Business office", "learning":"Demand intelligence", "map":"Town map", "help":"How to play"}.get(overlay,""), 28, WHITE)
	label_at(Vector2(875,126), "ESC  Close", 15, WHITE)
	match overlay:
		"office": draw_office_panel()
		"learning": draw_learning_panel()
		"map": draw_map_panel()
		"help": draw_help_panel()
	box(Rect2(117,591,918,34), Color("e6d1a1"))
	label_at(Vector2(128,613), notice, 14)

func action_row(y: int, key: String, title: String, detail: String) -> void:
	box(Rect2(129,y-20,32,30), GREEN)
	centered(Vector2(145,y), key, 16, WHITE)
	label_at(Vector2(175,y), title, 17)
	label_at(Vector2(454,y), detail, 15, MUTED)
	draw_line(Vector2(129,y+13),Vector2(1020,y+13),Color("d5c59d"),1)

func draw_office_panel() -> void:
	label_at(Vector2(129,181), "Cash %s    |    Daily expenses %s    |    Yesterday's profit %s" % [game.money(game.cash), game.money(game.daily_cost()), game.money(game.last_profit)], 17)
	var next: String = "All formats unlocked"
	if game.tier < 4:
		next = Economy.FORMATS[game.tier+1] + "  " + game.money(Economy.UPGRADE[game.tier+1]) + "  /  " + game.upgrade_reason()
	action_row(225,"1","Close day", "%d customers remaining" % maxi(0, game.orders.size()-game.cursor))
	action_row(273,"2","Expand the shop", next)
	action_row(321,"3","Hire cashier", "Hired / $3 per day" if game.cashier else "$18 hire / $3 per day / Small shop")
	action_row(369,"4","Hire stock assistant", "Hired / $2.50 per day" if game.assistant else "$12 hire / $2.50 per day / Small shop")
	action_row(417,"5","Toggle smart ordering", "ON" if game.auto_stock else "OFF / requires stock assistant")
	action_row(465,"6","Open a new branch", "%d of 5 / $100 / Retail chain" % game.locations)
	action_row(513,"N","New game", "Press twice to erase current save")
	label_at(Vector2(129,558), "Staff work for you. Press 7 for a demo boost (skips ahead to the next upgrade).", 15, GREEN)

func draw_learning_panel() -> void:
	label_at(Vector2(130,181), "After each completed day: new forecast = 65% old forecast + 35% requested units.", 16)
	label_at(Vector2(130,205), "Unfilled orders are counted too. Stock target = ceil(forecast x 1.25).", 15, MUTED)
	for pair in [[130,"Product"],[325,"Previous"],[458,"Requested"],[601,"Forecast"],[745,"Stock"],[865,"Suggested"]]:
		label_at(Vector2(pair[0],241), pair[1], 13, GREEN)
	for i in range(game.available()):
		var y: int = 273+i*39
		box(Rect2(125,y-23,902,34), Color("efe3bc") if i%2==0 else Color("f8eaca"))
		label_at(Vector2(130,y), Economy.NAMES[i], 16)
		label_at(Vector2(325,y), "%.2f" % game.before[i], 16)
		label_at(Vector2(458,y), "%d" % game.last_observed[i], 16)
		label_at(Vector2(601,y), "%.2f" % game.forecast[i], 16)
		label_at(Vector2(745,y), "%d" % game.stock[i], 16)
		label_at(Vector2(865,y), "%d" % game.recommended(i), 16, GREEN)
	var summary: String = "No automatic purchase recorded yet."
	if not game.automation_log.is_empty():
		var parts: Array[String] = []
		for rec in game.automation_log:
			parts.append("%s %d/%d" % [Economy.NAMES[int(rec.item)],int(rec.ordered),int(rec.wanted)])
		summary = "Today's auto-orders (ordered / suggested): " + ", ".join(parts)
	wrap_text(Vector2(130,495),summary,890,14,MUTED,18)
	label_at(Vector2(130,548), "R  Reset forecasts only   |   Saved locally with every completed action", 16, GREEN)
	label_at(Vector2(130,573), "Last branch revenue: " + game.money(game.last_branch_revenue) + "  /  Total customers served: %d" % game.total_served, 13, MUTED)

func draw_map_panel() -> void:
	label_at(Vector2(130,181), "From one stall to five stores. Reach Retail chain to open additional branches.", 16)
	var names = ["Original shop", "Riverside", "Station", "Market square", "Downtown"]
	box(Rect2(130,200,890,310), Color("b4c9a0"))
	box(Rect2(130,329,890,33), Color("86958b"))
	box(Rect2(560,200,32,310), Color("86958b"))
	for x in range(136,1010,30):
		box(Rect2(x,344,15,2), Color("e9dec2"))
	for i in range(5):
		var p: Vector2 = [Vector2(185,229),Vector2(394,229),Vector2(696,229),Vector2(274,388),Vector2(783,388)][i]
		var active: bool = i < game.locations
		box(Rect2(p+Vector2(0,12),Vector2(118,62)), Color("e1c69c") if active else Color("a6b09a"))
		var roof = PackedVector2Array([p+Vector2(-7,14),p+Vector2(10,-5),p+Vector2(108,-5),p+Vector2(125,14)])
		draw_colored_polygon(roof, Color("b76f54") if active else Color("7c897a"))
		box(Rect2(p+Vector2(48,35),Vector2(22,39)), DARK)
		box(Rect2(p+Vector2(10,26),Vector2(26,20)), Color("89b4ac"))
		box(Rect2(p+Vector2(82,26),Vector2(26,20)), Color("89b4ac"))
		centered(p+Vector2(59,92), names[i], 13)
		centered(p+Vector2(59,108), "OPEN" if active else "LOCKED", 11, GREEN if active else MUTED)
	label_at(Vector2(130,544), "Locations %d / 5  |  Branches use shared stock and sell when the day closes." % game.locations, 16)
	label_at(Vector2(130,568), "This prototype shows the city map; only the original shop is walkable.", 14, MUTED)

func draw_help_panel() -> void:
	var rows = [["WASD / arrows","Walk around the store. You cannot walk through furniture."],["E near delivery dock","Collect a paid box. Q/R selects the product."],["E near matching shelf","Unpack your box. Q/R adjusts selling price by $0.25."],["E near checkout","Serve the order if stock and the customer's budget allow it."],["F near checkout","Skip an unavailable order. Customers never time out."],["E near office","Close day, expand, hire employees and enable automation."],["Tab / M / F11","Insights / town map / fullscreen. Esc closes a panel."],["P","Toggle background music on / off."]]
	for i in range(rows.size()):
		var y: int = 192+i*47
		label_at(Vector2(130,y), rows[i][0], 17, GREEN)
		label_at(Vector2(382,y), rows[i][1], 15)
	label_at(Vector2(130,572), "Goal: run a profitable five-location retail chain. Play at your own pace.", 16, GREEN)
