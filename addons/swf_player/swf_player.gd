class_name SWFPlayer
extends Node2D
## Timeline player for trusted, script-free vector SWFs. Public frame numbers start at 1.
signal movie_loaded
signal frame_changed(frame:int)
signal animation_finished
signal animation_looped
signal playback_error(message:String)

const Sheet=preload("sprite_sheet.gd")
const Prepared=preload("prepared_movie.gd")
const PassPool=preload("pass_pool.gd")
var _pool:PassPool
@export var pool_effects:=true
## Samples per source frame. Does not change frame rate or label timing.
@export_enum("Authored:1","Double:2","Quadruple:4") var samples_per_frame:int=1
## Optional: refresh color and filter values only at half frames.
@export var half_rate_paint:=false
var _phase:=0.0
var _paint_phase:=0.0
const Movie=preload("movie.gd")
## Opt in before loading a complex movie. Can consume substantial GPU memory.
@export var large_effects:=false
@export var loop:=true
## Experimental independent child clocks for looping AVM1 animations. Read at load time.
@export var keep_live_sprite_phase_on_wrap:=false
const TimelineLife=preload("timeline_life.gd")
var _live:TimelineLife
@export_range(0.1,4.0,0.1) var speed_scale:=1.0
var current_frame:int:
	get:return _current
var total_frames:int:
	get:return _movie.frames.size() if _movie!=null else 0
var frame_rate:float:
	get:return _movie.fps if _movie!=null else 0.0
var stage_rect:Rect2:
	get:return _movie.stage if _movie!=null else Rect2()
var last_error:=""
var _movie:Movie
var _current:=0
var _playing:=false
var _start:=1
var _end:=0
var _fraction:=0.0
var _canvas:Node2D

func _error(message:String)->bool:
	last_error=message
	playback_error.emit(message)
	return false

## Replaces the current movie only after decoding and drawing its first frame.
func load_movie(path:String,replacements:Dictionary={})->bool:
	var next:=Movie.new()
	next.large_effects=large_effects
	next.timeline_format_known=keep_live_sprite_phase_on_wrap
	for id in replacements:
		var entry:Variant=replacements[id]
		if not id is int or not entry is Array or entry.size()!=2 or not entry[0] is Texture2D or not entry[1] is Rect2:
			return _error("Expected {character_id: [Texture2D, Rect2]}")
		var rect:Rect2=entry[1]
		if not rect.is_finite() or not rect.has_area():return _error("Invalid replacement rectangle")
		next.overrides[id]=[Movie.Effects.quad(rect),entry[0]]
	if not next.read_file(path):return _error(next.problem)
	return _install(next)

## Use a trusted, precompiled resource. Timeline position and overrides are per player.
func load_prepared(asset:Prepared)->bool:
	if asset==null:return _error("Missing prepared movie")
	var next:=asset.instantiate_movie()
	if not next.problem.is_empty():return _error(next.problem)
	next.large_effects=large_effects
	return _install(next)

func _install(next:Movie)->bool:
	var life:TimelineLife
	if keep_live_sprite_phase_on_wrap:
		if not next.timeline_format_known or next.action_script_3:
			return _error("Independent clocks require a non-AS3 SWF or a rebuilt v4 prepared movie")
		life=TimelineLife.new()
		if not life.seed(next,0):return _error(life.problem)
	var list:=next.draw_list(0,0.,0.,life.root if life!=null else {})
	if not next.problem.is_empty():return _error(next.problem)
	_release_pool()
	_movie=next
	_live=life
	_start=1
	_end=total_frames
	_fraction=0
	_playing=false
	_current=1
	_phase=0
	_paint_phase=0
	last_error=""
	_show_layers(list)
	movie_loaded.emit()
	frame_changed.emit(1)
	return true

## Last displayed frame. Pixels include retained atlas capacity.
func get_pool_stats()->Dictionary:
	return _pool.stats.duplicate() if _pool!=null else {}

func _release_pool():
	if is_instance_valid(_pool):_pool.free()
	_pool=null

func unload_movie():
	_release_pool()
	_movie=null
	_live=null
	_playing=false
	_current=0
	_end=0
	_start=1
	_fraction=0
	if is_instance_valid(_canvas):_canvas.free()
	_canvas=null

func get_labels()->Dictionary:
	return _movie.labels.duplicate() if _movie!=null else {}

func is_playing()->bool:
	return _playing

func play()->bool:
	if _movie==null:return _error("Load a movie first")
	if not _playing and _current==_end and _fraction>=1.0:
		return _seek(_start,true,_start,_end)
	_playing=true
	return true

func pause():
	_playing=false

func stop()->bool:
	return goto_and_stop(1)

func goto_and_play(frame:int)->bool:
	return _seek(frame,true,1,total_frames)

func goto_and_stop(frame:int)->bool:
	return _seek(frame,false,1,total_frames)

## Play from a label to just before the next one. Set segment=false to play to the end.
func play_label(label:String,segment:=true)->bool:
	if _movie==null or not _movie.labels.has(label):return _error("Unknown frame label: "+label)
	var first:int=_movie.labels[label]
	var last:=total_frames
	if segment:
		for start in _movie.labels.values():
			if start>first:last=mini(last,start-1)
	return _seek(first,true,first,last)

## Seek without changing the authored duration. Phase is in [0,1).
func goto_sample(frame:int,phase:float)->bool:
	if not is_finite(phase) or phase<0 or phase>=1:return _error("Invalid sample phase")
	return _seek(frame,false,1,total_frames,phase)

func _seek(frame:int,resume:bool,first:int,last:int,phase:=0.0)->bool:
	if frame<1 or frame>total_frames:return _error("Frame out of range: %d"%frame)
	if frame==last and not (_live!=null and first==last and loop):phase=0
	var paint_phase:=floorf(phase*2)/2 if half_rate_paint else phase
	var life:TimelineLife
	if _live!=null:
		life=TimelineLife.new()
		if not life.seed(_movie,frame-1):return _error(life.problem)
	var list:=_movie.draw_list(frame-1,phase,paint_phase,life.root if life!=null else {})
	if not _movie.problem.is_empty():return _error(_movie.problem)
	last_error=""
	_start=first
	_end=last
	_playing=resume
	_fraction=phase
	_live=life
	_phase=phase
	_paint_phase=paint_phase
	_show_layers(list)
	var changed:=_current!=frame
	_current=frame
	if changed:frame_changed.emit(frame)
	return true

func _process(delta:float):
	advance(delta)

## For deterministic stepping disable automatic processing with set_process(false).
func advance(seconds:float):
	if not _playing or seconds<=0 or speed_scale<=0 or not is_finite(seconds*speed_scale):return
	var time:=_fraction+seconds*frame_rate*speed_scale
	var steps:=floori(time+0.00000001)
	var fraction:=maxf(0,time-steps)
	var target:=_current+steps
	var wrapped:=target>_end
	var finished:=wrapped and not loop
	if wrapped:
		if finished:target=_end
		else:target=_start+posmod(target-_start,_end-_start+1)
	var changed:=_current!=target
	var child_clock:=(_live!=null and _start==_end and loop)
	var prior:Dictionary=_live.root if _live!=null else {}
	if _live!=null and steps>0:
		if not _live.advance(steps,_start-1,_end-1,loop):
			pause()
			_error(_live.problem)
			return
	# A one-frame timeline wraps every tick. Its children can still age.
	var count:=samples_per_frame if samples_per_frame in [2,4] else 1
	var phase:=floorf((fraction+1e-8)*count)/count if target<_end or child_clock else 0.0
	phase=minf(phase,1.0-1.0/count)
	var paint_phase:=floorf(phase*2)/2 if half_rate_paint else phase
	if changed or phase!=_phase or paint_phase!=_paint_phase or (_live!=null and steps>0):
		var list:=_movie.draw_list(target-1,phase,paint_phase,_live.root if _live!=null else {})
		if not _movie.problem.is_empty():
			if _live!=null:_live.root=prior
			pause()
			_error(_movie.problem)
			return
		_show_layers(list)
		_phase=phase
		_paint_phase=paint_phase
		_current=target
	_fraction=fraction
	if finished:
		_playing=false
		_fraction=1.0
	if changed:frame_changed.emit(target)
	if finished:animation_finished.emit()
	elif wrapped:animation_looped.emit()

## Override one character throughout the current movie, preserving its placements.
## Pass null to restore the original. Rect is in symbol-local pixels.
func set_symbol_texture(id:int,texture:Texture2D,rect:=Rect2())->bool:
	if _movie==null or not _movie._symbols.has(id):return _error("Unknown character %d"%id)
	if _live!=null and _movie._symbols[id] is Array:
		return _error("Animated-subtree replacement is outside this clock experiment")
	if texture==null and _movie._symbols[id] is Dictionary and _movie._symbols[id].parts.is_empty():
		return _error("Reload without the initial replacement to decode this symbol")
	var previous:=_movie.overrides.duplicate()
	if texture==null:_movie.overrides.erase(id)
	else:
		if rect==Rect2():rect.size=texture.get_size()
		if not rect.is_finite() or not rect.has_area():return _error("Invalid symbol rectangle")
		_movie.overrides[id]=[Movie.Effects.quad(rect),texture]
	var list:=_movie.draw_list(_current-1,_phase,_paint_phase,_live.root if _live!=null else {})
	if not _movie.problem.is_empty():
		_movie.overrides=previous
		return _error(_movie.problem)
	_show_layers(list)
	last_error=""
	return true

## Install a trusted sheet for every occurrence, or pass null to resume live drawing.
func set_symbol_sheet(id:int,sheet:Sheet)->bool:
	if _movie==null or not _movie._symbols.get(id) is Array:return _error("Expected a sprite")
	if _live!=null and sheet!=null and not _movie.can_bake_life(id):
		return _error("Atlas hides independent descendant timelines")
	var previous:=_movie.sheets.duplicate()
	if sheet==null:_movie.sheets.erase(id)
	else:
		if sheet.character!=id or sheet.texture==null or not sheet.samples in [1,2,4] or sheet.frames.size()!=_movie._symbols[id].size()*sheet.samples:
			return _error("Sheet does not match this sprite")
		var size:=sheet.texture.get_size()
		var meshes:=[]
		for cell in sheet.frames:
			if cell.is_empty():
				meshes.append(null)
				continue
			var r:=Rect2(cell[0])
			if not r.has_area() or not Rect2(Vector2.ZERO,size).encloses(r):return _error("Invalid region")
			meshes.append(Movie.Effects.quad(Rect2(cell[1],r.size),Rect2(r.position/size,r.size/size)))
		_movie.sheets[id]=[sheet.samples,meshes,sheet.texture]
	var list:=_movie.draw_list(_current-1,_phase,_paint_phase,_live.root if _live!=null else {})
	if not _movie.problem.is_empty():
		_movie.sheets=previous
		return _error(_movie.problem)
	_show_layers(list)
	last_error=""
	return true

## Bake one static sprite on the GPU and use the snapshot for all placements.
## Await during preparation, outside the playback loop. Restore with null.
func bake_static_symbol(id:int)->bool:
	if _movie==null or not is_inside_tree() or DisplayServer.get_name()=="headless":
		return _error("Baking requires a loaded player in a graphical scene")
	var source:=_movie
	var original:=source.overrides.duplicate()
	var parts:=source.static_list(id)
	if not source.problem.is_empty():return _error(source.problem)
	if parts.is_empty():return _error("Empty sprite")
	var group:=source.effects.wrap(parts,{})
	if group.is_empty():return _error("Static sprite exceeds render budget")
	var rect:Rect2=group[0][4].rect
	var view:=SubViewport.new()
	view.disable_3d=true
	view.transparent_bg=true
	view.size=Vector2i(rect.size)
	add_child(view)
	view.canvas_transform=Transform2D(0,-rect.position)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	Movie.Effects.sync(view,parts)
	await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	view.queue_free()
	if source!=_movie or source.overrides!=original:return _error("Movie or overrides changed during bake")
	if image==null or image.is_empty():return _error("Cannot read back sprite")
	image.convert(Image.FORMAT_RGBA8)
	var data:=image.get_data()
	for i in range(0,data.size(),4):
		var a:=data[i+3]
		if a==0 or a==255:continue
		for c in 3:data[i+c]=mini(255,roundi(data[i+c]*255.0/a))
	image.set_data(image.get_width(),image.get_height(),false,Image.FORMAT_RGBA8,data)
	return set_symbol_texture(id,ImageTexture.create_from_image(image),rect)

func _show_layers(list:Array):
	if not is_instance_valid(_canvas):
		_canvas=Node2D.new()
		add_child(_canvas)
	if pool_effects and (_movie.effects.passes>0 or _pool!=null):
		if _pool==null:
			_pool=PassPool.new()
			add_child(_pool)
		if _pool.render(_canvas,list,_movie.effects.pixel_limit):return
	_release_pool()
	Movie.Effects.sync(_canvas,list)
