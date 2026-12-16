extends SceneTree
const Player=preload("../addons/swf_player/swf_player.gd")
const Prepared=preload("../addons/swf_player/prepared_movie.gd")
var failures:=[]
func check(ok:bool,label:String):
	if not ok:failures.append(label)

func _initialize():run.call_deferred()

func shot()->Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run():
	RenderingServer.set_default_clear_color(Color.BLACK)
	var p:=Player.new()
	root.add_child(p)
	p.set_process(false)
	for demo in ["orbit","satellite","paint","effects"]:
		var path:String="res://examples/"+demo+".swf"
		var dest:String="user://prepared-"+demo+".res"
		var asset:=Prepared.new()
		check(p.load_movie(path) and asset.compile_file(path)==OK,demo+" read")
		var labels:=p.get_labels()
		var expected:Image=await shot()
		check(ResourceSaver.save(asset,dest,ResourceSaver.FLAG_COMPRESS)==OK,demo+" save")
		var disk:=ResourceLoader.load(dest,"",ResourceLoader.CACHE_MODE_IGNORE) as Prepared
		check(p.load_prepared(disk) and labels==p.get_labels(),demo+" reload")
		var actual:Image=await shot()
		check(expected.get_data()==actual.get_data(),demo+" pixels")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dest))
		if demo=="paint":
			p.position=Vector2(300,100)
			var shifted:Image=await shot()
			var pixel:=shifted.get_pixel(360,300)
			check(pixel.r>.71 and pixel.b>.96,"translated screen")
			p.position=Vector2.ZERO
	# Our generated effects fixture uses two 9-byte RECTs. Add edge bounds
	# and zero flags for an equivalent fill-only DefineMorphShape2.
	var fixture:=Prepared.new()
	check(fixture.compile_file("res://examples/effects.swf")==OK,"fixture")
	var data:PackedByteArray=fixture.morphs[2][0]
	var extended:=data.slice(0,20)+data.slice(2,20)+PackedByteArray([0])+data.slice(20)
	fixture.morphs[2]=[extended,true]
	check(p.load_prepared(fixture),"extended morph")
	var extended_image:Image=await shot()
	check(extended_image.get_pixel(75,90).r>.8,"extended fill")
	extended[38]=1
	fixture.morphs[2]=[extended,true]
	check(not p.load_prepared(fixture),"reject extended strokes")
	check(p.get_pool_stats().is_empty(),"mask fallback")
	var events:=[]
	p.frame_changed.connect(func(f):events.append(f))
	p.samples_per_frame=4
	p.half_rate_paint=true
	check(p.play(),"start")
	p.advance(.25/p.frame_rate)
	check(p._phase==.25 and p._paint_phase==0 and events.is_empty(),"quarter")
	p.advance(.25/p.frame_rate)
	var mid:Image=await shot()
	var green:=mid.get_pixel(75,90).g
	check(green>.73 and green<.77 and p._paint_phase==.5,"half morph")
	check(not p.goto_sample(2,NAN) and not p.goto_sample(2,1.) and p.is_playing(),"reject phase")
	p.advance(.5/p.frame_rate)
	check(events==[2],"one event")
	check(p.goto_sample(3,.75) and p._phase==0,"end hold")
	var pooled:Image=await shot()
	check(p.get_pool_stats().get("targets")==1 and p.get_pool_stats().get("shared",0)>0,"shared inputs")
	p.pool_effects=false
	p.goto_and_stop(3)
	var solo:Image=await shot()
	check(p.get_pool_stats().is_empty(),"opt out")
	for x in [75,225,267,375,422,525,565]:
		check(solo.get_pixel(x,250)==pooled.get_pixel(x,250),"isolated tile "+str(x))
	p.pool_effects=true
	p.play()
	p.advance(1./p.frame_rate)
	check(p.current_frame==1 and p.get_pool_stats().is_empty(),"loop to masks")
	p.unload_movie()
	check(p.get_child_count()==0,"release")
	print("pool failures ",failures)
	quit(int(not failures.is_empty()))
