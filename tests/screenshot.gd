extends SceneTree
## Usage: godot --path . -s tests/screenshot.gd -- out.png [frames] [keys]
func _initialize() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

var frames: int = 0
func _process(_d: float) -> bool:
	frames += 1
	var args = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/shot.png"
	var wait: int = int(args[1]) if args.size() > 1 else 20
	if frames == wait:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
