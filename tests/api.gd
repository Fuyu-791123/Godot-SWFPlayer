extends SceneTree
const Player=preload("../addons/swf_player/swf_player.gd")
var failures:=[]
var checks:=0
var finished:=0
var wrapped:=0
func check(ok:bool,message:String):
	checks+=1
	if not ok:failures.append(message)
func _initialize():run.call_deferred()
func run():
	var p:=Player.new()
	root.add_child(p)
	p.set_process(false)
	p.animation_finished.connect(func():finished+=1)
	p.animation_looped.connect(func():wrapped+=1)
	check(not p.play(),"empty")
	for name in ["orbit","satellite"]:
		var ok:=p.load_movie("res://examples/"+name+".swf")
		check(ok,name+" "+p.last_error)
		if not ok:continue
		var n:=96 if name=="orbit" else 120
		var fps:=24 if n==96 else 30
		var labels:=["bloom","return"] if n==96 else ["orbit","eclipse"]
		check(p.total_frames==n and p.frame_rate==fps and p.stage_rect.size==Vector2(600,380),"metadata")
		check(not p.is_playing() and p.current_frame==1,"start")
		check(p.get_labels().keys()==labels,"labels")
		p.loop=true
		p.play()
		for i in n:
			check(p.current_frame==i+1 and p.is_playing(),"tick "+str(i))
			if n==120:check(p._layers.filter(func(l):return l.visible).size()==(4 if i<60 else 3),"depth "+str(i))
			p.advance(1.0/fps)
		check(p.current_frame==1,"loop")
		p.advance(0.5/fps)
		p.pause()
		p.advance(2)
		check(p.current_frame==1 and not p.is_playing(),"pause")
		p.play()
		p.advance(0.5/fps)
		check(p.current_frame==2,"resume")
		check(p.goto_and_play(30) and p.current_frame==30 and p.is_playing(),"play 30")
		check(p.goto_and_stop(15) and p.current_frame==15 and not p.is_playing(),"stop 15")
		check(not p.goto_and_play(0) and not p.goto_and_stop(n+1) and p.current_frame==15,"range")
		check(not p.play_label("missing") and not p.is_playing(),"missing")
		check(p.play_label(labels[1]) and p.current_frame==n/2+1,"label")
		p.advance(n*1.5/fps)
		check(p.current_frame==n/2+1,"multi loop")
		p.loop=false
		p.play_label(labels[0])
		p.advance(n/float(fps))
		check(not p.is_playing() and p.current_frame==n/2,"end of segment")
		p.play()
		check(p.current_frame==1,"restart")
		p.play_label(labels[0],false)
		p.speed_scale=2
		p.advance(n/4.0/fps)
		check(p.current_frame==n/2+1,"unbounded label")
		p.speed_scale=1
		check(not p.load_movie("res://missing.swf") and p.current_frame==n/2+1 and p.is_playing(),"preserve on failure")
		check(not p.load_movie("res://project.godot") and p.total_frames==n,"reject malformed")
		p.stop()
		check(not p.is_playing() and p.current_frame==1,"stop")
	check(finished==2 and wrapped==4,"signals")
	p.unload_movie()
	check(p.total_frames==0 and p.get_child_count()==0,"release")
	print("checks ",checks," failures ",failures.size()," ",failures.slice(0,6))
	quit(0 if failures.is_empty() else 1)
