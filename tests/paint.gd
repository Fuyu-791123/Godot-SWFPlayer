extends SceneTree
const Player=preload("../addons/swf_player/swf_player.gd")
var failures:=[]

func pixel(img:Image,x:int,y:int,want:Color,label:String):
	var actual:=img.get_pixel(x,y)
	for i in 3:
		if absf(actual[i]-want[i])>.035:
			failures.append([label,actual,want])
			break

func _initialize():run.call_deferred()
func run():
	RenderingServer.set_default_clear_color(Color.BLACK)
	var p:=Player.new()
	root.add_child(p)
	p.set_process(false)
	if not p.load_movie("res://examples/paint.swf"):
		print(p.last_error)
		quit(1)
		return
	await RenderingServer.frame_post_draw
	var a:=root.get_texture().get_image()
	a.save_png("user://paint.png")
	pixel(a,20,52,Color.YELLOW,"round stroke")
	pixel(a,60,60,Color.GREEN,"JPEG2")
	pixel(a,200,60,Color(0,.5,0),"JPEG3 alpha")
	pixel(a,310,60,Color.BLUE,"indexed blue")
	pixel(a,330,60,Color(.5,0,0),"indexed alpha")
	pixel(a,350,60,Color.BLUE,"repeat")
	pixel(a,480,60,Color(0,.5,.5),"ARGB")
	pixel(a,60,200,Color(.75,0,1),"screen")
	pixel(a,200,200,Color(1,0,1),"add")
	p.goto_and_stop(2)
	await RenderingServer.frame_post_draw
	pixel(root.get_texture().get_image(),60,200,Color(.5,0,0),"remove")
	p.goto_and_stop(1)
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().get_data()!=a.get_data():failures.append("repeat")
	print("paint failures ",failures)
	quit(int(not failures.is_empty()))
