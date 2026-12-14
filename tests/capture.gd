extends SceneTree
## Optional deterministic capture for the demo, 30 fps. Run with --script tests/capture.gd.
func _initialize():run.call_deferred()
func run():
	var demo=load("res://demo.tscn").instantiate()
	root.add_child(demo)
	var p=demo.player
	p.set_process(false)
	var folder=ProjectSettings.globalize_path("user://preview_frames")
	DirAccess.make_dir_recursive_absolute(folder)
	print("CAPTURE ",folder)
	for tick in 540:
		match tick:
			0:demo._all()
			120:demo._seek(15,false)
			159:demo._seek(30,true)
			207:demo._toggle()
			237:demo._jump(1)
			300:demo._open(1)
			420:demo._jump(0)
			480:demo._jump(1)
		await RenderingServer.frame_post_draw
		var frame=root.get_texture().get_image()
		if frame.save_png(folder+"/%04d.png"%tick)!=OK:quit(2);return
		p.advance(1.0/30.0)
	print("DONE")
	quit()
