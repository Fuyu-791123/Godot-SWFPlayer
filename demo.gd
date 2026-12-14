extends Control
const Player=preload("addons/swf_player/swf_player.gd")
const MINT=Color("59e6c3")
const LIGHT=Color("e2ebfb")
const SUB=Color("9aaec9")
var player:=Player.new()
var slider:=HSlider.new()
var toggle:Button
var loop_button:Button
var info:Label
var counter:Label
var code:Label
var error_text:Label
var tabs:=[]
var labels:=[]
var selected:=0
var font:=SystemFont.new()
var mono:=SystemFont.new()

func box(bg:Color,radius:=10)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.set_corner_radius_all(radius)
	return s

func panel(rect:Rect2,c:Color):
	var p:=Panel.new()
	p.position=rect.position
	p.size=rect.size
	p.add_theme_stylebox_override("panel",box(c,16))
	add_child(p)

func text_at(value:String,x:int,y:int,px:int,c:Color,fixed:=false)->Label:
	var l:=Label.new()
	l.position=Vector2(x,y)
	l.text=value
	l.add_theme_font_override("font",mono if fixed else font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",c)
	add_child(l)
	return l

func tint(b:Button,on:bool):
	b.add_theme_stylebox_override("normal",box(MINT if on else Color("263650")))
	b.add_theme_stylebox_override("hover",box(Color("95f5dc") if on else Color("364969")))
	b.add_theme_stylebox_override("pressed",box(Color("428b87")))
	b.add_theme_color_override("font_color",Color("081929") if on else LIGHT)
	b.add_theme_color_override("font_hover_color",Color("081929") if on else LIGHT)

func btn(title:String,x:int,y:int,w:int,action:Callable,on:=false)->Button:
	var b:=Button.new()
	b.position=Vector2(x,y)
	b.size=Vector2(w,40)
	b.text=title
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",16)
	b.focus_mode=Control.FOCUS_NONE
	tint(b,on)
	b.pressed.connect(action)
	add_child(b)
	return b

func track(c:Color)->StyleBoxFlat:
	var bar:=box(c,3)
	bar.content_margin_top=3
	bar.content_margin_bottom=3
	return bar

func _ready():
	font.font_names=PackedStringArray(["Microsoft YaHei UI","PingFang SC","Noto Sans CJK SC"])
	mono.font_names=PackedStringArray(["Consolas","Menlo","monospace"])
	var bg:=ColorRect.new()
	bg.size=Vector2(1000,660)
	bg.color=Color("0c1321")
	add_child(bg)
	text_at("SWFPlayer",36,22,32,LIGHT,true)
	text_at("GODOT   /   VECTOR LAB",232,36,15,MINT,true)
	tabs.append(btn("星形变换",708,20,120,_open.bind(0)))
	tabs.append(btn("双星环绕",840,20,120,_open.bind(1)))
	panel(Rect2(32,84,620,406),Color("131f32"))
	panel(Rect2(670,84,298,406),Color("172439"))
	panel(Rect2(32,508,936,122),Color("172439"))
	player.position=Vector2(42,97)
	add_child(player)
	player.playback_error.connect(_on_error)
	player.frame_changed.connect(_frame)
	player.animation_finished.connect(_refresh)
	info=text_at("",692,106,16,MINT,true)
	text_at("标签播放",692,158,16,SUB)
	labels.append(btn("",692,191,120,_jump.bind(0)))
	labels.append(btn("",824,191,120,_jump.bind(1)))
	text_at("跳转到指定帧",692,255,16,SUB)
	btn("停在 15 帧",692,288,120,_seek.bind(15,false))
	btn("从 30 帧播",824,288,120,_seek.bind(30,true))
	text_at("播放速度",692,351,16,SUB)
	for i in 3:
		var speed:float=[0.5,1.0,2.0][i]
		btn(["0.5×","1×","2×"][i],692+i*88,384,76,_speed.bind(speed))
	error_text=text_at("",692,441,14,SUB)
	toggle=btn("暂停",52,527,96,_toggle,true)
	btn("停止",158,527,80,_stop)
	loop_button=btn("循环",248,527,84,_loop,true)
	btn("全段播放",342,527,110,_all)
	code=text_at("",480,537,16,MINT,true)
	counter=text_at("",836,537,16,LIGHT,true)
	slider.position=Vector2(54,582)
	slider.size=Vector2(890,28)
	slider.min_value=1
	slider.step=1
	slider.value_changed.connect(func(f):_seek(int(f),false))
	slider.add_theme_stylebox_override("slider",track(Color("384861")))
	slider.add_theme_stylebox_override("grabber_area",track(MINT))
	slider.add_theme_stylebox_override("grabber_area_highlight",track(MINT))
	add_child(slider)
	_open(0)

func _on_error(message:String):
	error_text.text=message

func _open(index:int):
	var file=["orbit","satellite"][index]+".swf"
	if not player.load_movie("res://examples/"+file):return
	selected=index
	for i in 2:
		tint(tabs[i],i==selected)
		labels[i].text=player.get_labels().keys()[i]
	info.text="%s   /   %d FPS"%[file,player.frame_rate]
	slider.max_value=player.total_frames
	_frame(1)
	_speed(1)
	_all()

func _speed(speed:float):
	player.speed_scale=speed
	error_text.text="当前速度   %s×"%speed
	code.text="player.speed_scale = %s"%speed

func _toggle():
	if player.is_playing():
		player.pause()
		code.text="player.pause()"
	else:
		player.play()
		code.text="player.play()"
	_refresh()

func _all():
	player.goto_and_play(1)
	code.text="player.goto_and_play(1)"
	_refresh()

func _seek(f:int,play:bool):
	if play:player.goto_and_play(f)
	else:player.goto_and_stop(f)
	code.text="player.goto_and_%s(%d)"%["play" if play else "stop",f]
	_refresh()

func _jump(index:int):
	var key:String=labels[index].text
	player.play_label(key)
	code.text='player.play_label("%s")'%key
	_refresh()

func _stop():
	player.stop()
	code.text="player.stop()"
	_refresh()

func _loop():
	player.loop=not player.loop
	tint(loop_button,player.loop)
	code.text="player.loop = "+str(player.loop)

func _frame(f:int):
	counter.text="%03d / %03d"%[f,player.total_frames]
	slider.set_value_no_signal(f)

func _refresh():
	toggle.text="暂停" if player.is_playing() else "播放"

func _unhandled_key_input(event:InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:_toggle()
			KEY_LEFT:_seek(maxi(1,player.current_frame-1),false)
			KEY_RIGHT:_seek(mini(player.total_frames,player.current_frame+1),false)
