extends SceneTree
const Player=preload("../addons/swf_player/swf_player.gd")
const Sheet=preload("../addons/swf_player/sprite_sheet.gd")
const FILE="res://examples/satellite.swf"
var failures:=[]
func check(ok:bool,label:String):
	if not ok:failures.append(label)

func _initialize():run.call_deferred()

func shot()->Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run():
	var p:=Player.new()
	root.add_child(p)
	p.set_process(false)
	check(p.load_movie(FILE),"load")
	var sheet:=Sheet.new()
	check(not await sheet.bake(p,FILE,1),"reject shape")
	if not await sheet.bake(p,FILE,4,2):
		print(sheet.problem)
		quit(1)
		return
	check(sheet.frames.size()==120,"sample count")
	var file:="user://sprite-test.res"
	check(ResourceSaver.save(sheet,file,ResourceSaver.FLAG_COMPRESS)==OK,"save")
	var disk:=ResourceLoader.load(file,"",ResourceLoader.CACHE_MODE_IGNORE) as Sheet
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	check(not p.set_symbol_sheet(1,disk),"reject wrong id")
	for frame in [1,15,60,61,95,119]:
		for phase in [0.,.5]:
			check(p.goto_sample(frame,phase),"seek")
			var original:Image=await shot()
			check(p.set_symbol_sheet(4,disk),"install")
			var cached:Image=await shot()
			check(cached.compute_image_metrics(original,false).root_mean_squared<4,"pixels %d %.1f"%[frame,phase])
			check(p.set_symbol_sheet(4,null),"restore")
			var restored:Image=await shot()
			check(restored.get_data()==original.get_data(),"live again")
	check(p.set_symbol_sheet(4,disk) and p.goto_sample(60,.5),"live seek")
	check(p._canvas.get_child(1).texture==disk.texture,"bound")
	p.unload_movie()
	print("sheet failures ",failures)
	quit(int(not failures.is_empty()))
