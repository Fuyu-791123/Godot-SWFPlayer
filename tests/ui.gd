extends SceneTree
var bad:=[]
func _initialize():run.call_deferred()
func event(pos:Vector2,down:bool):
	var e=InputEventMouseButton.new()
	e.position=pos
	e.global_position=pos
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)
func click(x,y):
	event(Vector2(x,y),true)
	event(Vector2(x,y),false)
	await process_frame
func check(ok,label):
	if not ok:bad.append(label)
func shot(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("user://"+name+".png"))
func run():
	var demo=load("res://demo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	var p=demo.player
	p.set_process(false)
	await click(740,303)
	check(p.current_frame==15 and not p.is_playing(),"stop 15")
	await shot("SWFPlayer-orbit")
	await click(872,310)
	check(p.current_frame==30 and p.is_playing(),"play 30")
	await click(110,543)
	check(not p.is_playing(),"pause")
	await click(110,543)
	check(p.is_playing(),"resume")
	await click(900,40)
	check(p.total_frames==120,"source")
	await click(870,211)
	check(p.current_frame==61 and p.is_playing(),"label")
	await click(921,404)
	check(p.speed_scale==2,"speed")
	await click(400,543)
	p.advance(0.4)
	await shot("SWFPlayer-satellite")
	check(p.current_frame==25,"advance")
	await click(280,544)
	check(not p.loop,"loop")
	await click(201,544)
	check(p.current_frame==1 and not p.is_playing(),"stop")
	event(Vector2(118,596),true)
	var motion=InputEventMouseMotion.new()
	motion.position=Vector2(670,596)
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	event(motion.position,false)
	await process_frame
	check(p.current_frame>70 and p.current_frame<95 and not p.is_playing(),"scrub")
	print("UI failures ",bad)
	quit(0 if bad.is_empty() else 1)
