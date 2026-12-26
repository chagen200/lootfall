extends SceneTree
## QA: renders the options sheet by itself, on whatever save the project already has.
##   tools/Godot_v4.8-stable_win64_console.exe --path . --script res://scripts/dev/options_shot.gd -- --shot=<abs path>.png
## Waits a few frames for the sheet to land, saves the frame and quits. Nothing is written
## to the save: the sheet is only opened, never toggled.
var _path := ""
var _screen: CanvasLayer
var _frames := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_path = a.substr(7)
	if _path == "":
		push_error("options_shot: pass --shot=<path>.png")
		quit(2)
		return
	_screen = load("res://scripts/OptionsScreen.gd").new()
	_screen.name = "OptionsShot"
	root.add_child(_screen)
	process_frame.connect(_tick)

func _tick() -> void:
	_frames += 1
	if _frames < 12:
		return
	process_frame.disconnect(_tick)
	var img: Image = root.get_texture().get_image()
	var err := img.save_png(_path)
	print("SHOT %s frames=%d error=%d" % [_path, _frames, err])
	quit()
