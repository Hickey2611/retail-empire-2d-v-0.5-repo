extends SceneTree
## Renders extra game states to PNGs to catch drawing errors. Needs a display (not --headless).
## godot --path . -s tests/smoke.gd -- /output/dir
var scene
var frames: int = 0
var out_dir: String = "/tmp"

func _initialize() -> void:
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])

func _process(_d: float) -> bool:
	frames += 1
	match frames:
		2:
			scene.game.save_path = ""
			scene.music_on = false
			if scene.music_player != null:
				scene.music_player.stop()
			scene.game.assistant = true
			scene.game.cashier = true
		5, 15, 25, 35, 45:
			scene.game.tier = (frames - 5) / 10
		12, 22, 32, 42, 52:
			shot("tier_%d" % scene.game.tier)
		60:
			scene.game.tier = 1
			scene.overlay = "office"
		70: shot("overlay_office")
		71:
			print("SMOKE OK")
			quit()
	return false
