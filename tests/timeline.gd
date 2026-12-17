extends SceneTree
const Player=preload("../addons/swf_player/swf_player.gd")
const Prepared=preload("../addons/swf_player/prepared_movie.gd")
const Sheet=preload("../addons/swf_player/sprite_sheet.gd")
const SRC:="res://tests/timeline/stagger_root1_remove.swf"
const SEAM:="res://tests/timeline/seam_two_remove.swf"
var count:=0
var failed:=[]
func _initialize():run.call_deferred()
func equal(test:bool,name:String):
	count+=1
	if not test:failed.append(name)
func spawn_player()->Player:
	var p:=Player.new()
	root.add_child(p)
	p.set_process(false)
	p.keep_live_sprite_phase_on_wrap=true
	return p
func color(p:Player)->Color:
	return p._canvas.get_child(0).self_modulate
func describe(p)->Array:
	var s:=[]
	for x in p._canvas.get_children():s.append([x.position,x.self_modulate])
	return s
func pack_sheet(id:int,n:int)->Sheet:
	var im:=Image.create(8,8,false,Image.FORMAT_RGBA8)
	im.fill(Color.WHITE)
	var s:=Sheet.new()
	s.character=id
	s.samples=4
	s.texture=ImageTexture.create_from_image(im)
	var cells:=[]
	for i in 4*n:cells.append([Rect2i(0,0,1,1),Vector2(i,0)])
	s.frames=cells
	return s
func run():
	var p:=spawn_player()
	var q:=spawn_player()
	for rate in [1,2,4]:
		p.samples_per_frame=rate;q.samples_per_frame=rate
		for path in [SRC,SEAM]:
			equal(p.load_movie(path) and q.load_movie(path),"normal load")
			equal(p.play() and q.play(),"start")
			for ticks in [1,2,5,8,9,19,27]:
				equal(p.goto_and_play(1) and q.goto_and_play(1),"deterministic seek")
				p.advance(float(ticks)/p.frame_rate)
				for j in ticks*rate:q.advance(1.0/(q.frame_rate*rate))
				equal(describe(p)==describe(q) and p.current_frame==q.current_frame,"skipped vs incremental "+str(ticks))
			equal(p.stop() and color(p)==Color.RED,"seek reset")
	equal(p.load_movie(SEAM) and p.play(),"atlas setup")
	p.advance(2.0/p.frame_rate)
	equal(color(p)==Color.BLUE,"blue at seam")
	p.pause()
	p.advance(100./p.frame_rate)
	equal(color(p)==Color.BLUE,"pause preserves")
	equal(not p.set_symbol_sheet(5,pack_sheet(5,1)) and color(p)==Color.BLUE,"reject hiding animation")
	equal(p.set_symbol_sheet(6,pack_sheet(6,3)),"leaf sheet accepts")
	equal(p._canvas.get_child(0).mesh==p._movie.sheets[6][1][8],"blue cell across wrap")
	equal(p.play(),"continue")
	p.advance(1.0/p.frame_rate)
	equal(p._canvas.get_child(0).mesh==p._movie.sheets[6][1][0],"atlas loops")
	equal(p.set_symbol_sheet(6,null) and color(p)==Color.RED,"vector restore")
	equal(p.set_symbol_texture(5,null)==false and color(p)==Color.RED,"uncertain sprite replacement refused")
	p.keep_live_sprite_phase_on_wrap=false
	equal(p.goto_and_stop(2) and color(p)==Color.GREEN,"explicit seek uses canonical sample")
	equal(p._live!=null and p.play(),"seek retains load-time mode")
	p.advance(1.0/p.frame_rate)
	equal(color(p)==Color.BLUE,"elapsed child phase after seek")
	p.keep_live_sprite_phase_on_wrap=true
	p.loop=false
	p.advance(2.0/p.frame_rate)
	equal(p.current_frame==2 and not p.is_playing() and color(p)==Color.RED,"root end freezes children")
	p.loop=true
	equal(p.load_movie(SEAM) and p.play(),"budget setup")
	var last:=describe(p)
	p.advance(5000.0/p.frame_rate)
	equal(not p.is_playing() and describe(p)==last and p.last_error.contains("4096"),"excessive skip bounded and display preserved")
	var fresh:=Prepared.new()
	equal(fresh.compile_file(SEAM)==OK and fresh.version==4,"prepared retains version metadata")
	var dest:="user://lifecycle-study-%d-%d.res"%[OS.get_process_id(),Time.get_ticks_usec()]
	equal(not FileAccess.file_exists(dest) and ResourceSaver.save(fresh,dest,ResourceSaver.FLAG_COMPRESS)==OK,"save")
	var disk:=ResourceLoader.load(dest,"",ResourceLoader.CACHE_MODE_IGNORE) as Prepared
	equal(p.load_prepared(disk) and p.play(),"prepared supports opt-in")
	equal(DirAccess.remove_absolute(ProjectSettings.globalize_path(dest))==OK,"remove this run's trial output")
	p.advance(2.0/p.frame_rate)
	equal(color(p)==Color.BLUE,"prepared seam blue")
	fresh.version=2
	equal(not p.load_prepared(fresh) and color(p)==Color.BLUE and p.is_playing(),"old prepared lacks metadata, keep current")
	q.keep_live_sprite_phase_on_wrap=false
	equal(q.load_prepared(fresh) and q.play(),"v2 usable in legacy mode")
	q.advance(2.0/q.frame_rate)
	equal(color(q)==Color.RED,"legacy samples parent root")
	fresh.version=3
	equal(not p.load_prepared(fresh) and color(p)==Color.BLUE,"v3 mask and placement type unavailable")
	equal(q.load_prepared(fresh) and q.play(),"v3 remains usable in default mode")
	fresh.version=4
	fresh.action_script_3=true # no code or tags added; this only tests header gating
	equal(not p.load_prepared(fresh) and color(p)==Color.BLUE,"do not generalize to AVM2")
	# Each instance owns its lifetime; a copied asset still has independent state.
	var second:=Prepared.new()
	equal(second.compile_file(SRC)==OK,"staggered compiled once")
	q.keep_live_sprite_phase_on_wrap=true
	equal(p.load_prepared(second) and q.load_prepared(second),"shared data independent")
	equal(p.play() and q.play(),"play independent")
	p.advance(8.0/p.frame_rate)
	q.advance(1.0/q.frame_rate)
	equal(describe(p).size()==2 and color(p)==Color.BLUE and describe(q).size()==3 and color(q)==Color.GREEN,"phase isolation after wrap")
	for x in [p,q]:
		x.unload_movie()
		equal(x.get_child_count()==0 and x._live==null,"released")
	print("lifecycle controls=",count,", failed=",failed.size()," ",failed)
	quit(1 if not failed.is_empty() else 0)
