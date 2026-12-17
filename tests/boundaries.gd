extends SceneTree
const Player=preload("../addons/swf_player/swf_player.gd")
const PLAIN:=[Vector2(95,100),Vector2(175,100),Vector2(300,270)]
const REAL:=[Vector2(190,168),Vector2(190,211),Vector2(226,169),Vector2(170,195),Vector2(231,144),
	Vector2(260,148),Vector2(203,223),Vector2(445,188),Vector2(445,216),Vector2(465,188),Vector2(480,177),Vector2(440,210),Vector2(300,270)]
func _initialize():run.call_deferred()
func hit(layer:MeshInstance2D,screen:Vector2)->bool:
	var local:=layer.transform.affine_inverse()*screen
	for s in layer.mesh.get_surface_count():
		var points:PackedVector2Array=layer.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for i in range(0,points.size()-2,3):
			var a:=points[i];var b:=points[i+1];var c:=points[i+2]
			if absf((b-a).cross(c-a))<1e-8:continue
			var p:=(b-a).cross(local-a);var q:=(c-b).cross(local-b);var r:=(a-c).cross(local-c)
			if maxf(maxf(p,q),r)<=1e-6 or minf(minf(p,q),r)>=-1e-6:return true
	return false
func extract(p:Player,winds:bool)->Array:
	var ret:=[]
	for pos in (REAL if winds else PLAIN):
		var c:=Color.WHITE
		for layer in p._canvas.get_children():
			if hit(layer,pos):c=c.blend(layer.self_modulate)
		ret.append([c.r8,c.g8,c.b8,255])
	return ret
func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		printerr("Run python tests/boundaries.py to generate the test movies")
		quit(1)
		return
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/timeline/ruffle.json"))
	var p:=Player.new()
	root.add_child(p)
	p.set_process(false)
	p.keep_live_sprite_phase_on_wrap=true
	var count:=0
	var edges:=0
	for id in data.films:
		if not p.load_movie(args[0].path_join(id+".swf")) or not p.play():
			printerr(p.last_error)
			quit(1)
			return
		# Each letter indexes one RGBA sample in the Ruffle 0.8.0 palette.
		var expected:String=data.films[id]
		for tick in 37:
			var colors:=extract(p,id=="windmill")
			var matched:=true
			for j in colors.size():
				var index:=expected.unicode_at(tick*colors.size()+j)-65
				var c:=Color.html(data.palette[index])
				var rgba:=[c.r8,c.g8,c.b8,c.a8]
				for channel in 4:
					if absi(colors[j][channel]-rgba[channel])>2:
						if id=="windmill" and j==4:
							matched=false
						else:
							printerr("Mismatch ",id," tick ",tick+1," point ",j)
							quit(1)
							return
			if id!="windmill":count+=1
			elif not matched:edges+=1
			if tick<36:p.advance(1.0/p.frame_rate)
	p.unload_movie()
	print("Diagnostic ticks matched: ",count,". Windmill tip differences: ",edges,"/37")
	quit(int(count!=999 or not data.films.has("windmill") or edges>4))
