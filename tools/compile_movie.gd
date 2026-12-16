extends SceneTree
## Run from the project root with --headless -s tools/compile_movie.gd -- source.swf output.res
const Prepared=preload("../addons/swf_player/prepared_movie.gd")

func _initialize():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[1].get_extension()!="res":
		printerr("Expected input.swf and a new output.res")
		quit(2)
		return
	if FileAccess.file_exists(args[1]):
		printerr("Destination already exists")
		quit(2)
		return
	var movie:=Prepared.new()
	var err:=movie.compile_file(args[0])
	if err==OK:err=ResourceSaver.save(movie,args[1],ResourceSaver.FLAG_COMPRESS)
	if err!=OK:printerr(error_string(err))
	else:print("Saved ",movie.frames.size()," frames to ",args[1])
	quit(int(err!=OK))
