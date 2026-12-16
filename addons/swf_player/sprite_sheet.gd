extends Resource
## Build a reusable, local-space animation from an isolated SWF sprite.
## Trusted project data only. One sheet per symbol, shared by all placements.
const Movie=preload("movie.gd")
const Effects=preload("effects.gd")
const MAX_SIDE=4096
const MAX_SAMPLES=1024
@export_storage var character:int
@export_storage var samples:int
@export_storage var frames:Array
@export_storage var texture:Texture2D
var problem:=""

func _fail(message:String)->bool:
	problem=message
	return false

func _isolated(movie:Movie,id:int,seen:Dictionary,depth:int)->bool:
	if depth>16 or movie.overrides.has(id):return false
	if seen.has(id):return seen[id]
	seen[id]=false
	var clip:Variant=movie._symbols.get(id)
	if clip==null:return false
	if clip is Array:
		for row in clip:
			for item in row:
				if item[9]>1 or not _isolated(movie,item[0],seen,depth+1):return false
	seen[id]=true
	return true

## Compile in a separate movie so playback, poses and overrides stay untouched.
func bake(host:Node,path:String,id:int,rate:=1)->bool:
	problem=""
	if not host.is_inside_tree() or DisplayServer.get_name()=="headless":
		return _fail("Use an active graphical scene")
	var movie:=Movie.new()
	if not movie.read_file(path):return _fail(movie.problem)
	var clip:Variant=movie._symbols.get(id)
	if not clip is Array or not rate in [1,2,4] or clip.size()*rate>MAX_SAMPLES:
		return _fail("Expected a sprite and 1, 2 or 4 samples within the sheet budget")
	if not _isolated(movie,id,{},0) or (clip.size()==1 and not movie._static_tree(id,{},0)):
		return _fail("Cannot isolate backdrop blends or an animated one-frame wrapper")
	var view:=SubViewport.new()
	view.disable_3d=true
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	host.add_child(view)
	var cells:=[]
	var unique:=[]
	var lookup:={}
	var pixels:=0
	for tick in clip.size()*rate:
		var phase:=float(tick%rate)/rate
		var draws:=movie._draw(clip,tick/rate,phase,phase,[id])
		if movie.problem!="":
			view.queue_free()
			return _fail(movie.problem)
		if draws.is_empty():
			cells.append([])
			continue
		var group:=movie.effects.wrap(draws,{})
		if group.is_empty():
			view.queue_free()
			return _fail("Sample exceeds render budget")
		var rect:Rect2=group[0][4].rect
		view.size=Vector2i(rect.size)
		view.canvas_transform=Transform2D(0,-rect.position)
		Effects.sync(view,draws)
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_instance_valid(view):return _fail("Host released")
		var im:=view.get_texture().get_image()
		if im==null or im.is_empty():
			view.queue_free()
			return _fail("Cannot read sprite")
		var used:=im.get_used_rect()
		if not used.has_area():
			cells.append([])
			continue
		im=im.get_region(used)
		im.convert(Image.FORMAT_RGBA8)
		var data:=im.get_data()
		var key:=[im.get_size(),data]
		if not lookup.has(key):
			pixels+=(used.size.x+2)*(used.size.y+2)
			if pixels>MAX_SIDE*MAX_SIDE:
				view.queue_free()
				return _fail("Sheet exceeds pixel budget")
			lookup[key]=unique.size()
			# Readback is premultiplied. The regular mesh path expects straight RGBA.
			var rgba:=data.duplicate()
			for i in range(0,rgba.size(),4):
				var alpha:=rgba[i+3]
				if alpha==0 or alpha==255:continue
				for c in 3:rgba[i+c]=mini(255,roundi(rgba[i+c]*255.0/alpha))
			im.set_data(used.size.x,used.size.y,false,Image.FORMAT_RGBA8,rgba)
			im.fix_alpha_edges()
			unique.append(im)
		cells.append([lookup[key],rect.position+Vector2(used.position)])
	view.queue_free()
	if unique.is_empty():return _fail("Empty animation")
	var order:=range(unique.size())
	order.sort_custom(func(a,b):return unique[a].get_height()>unique[b].get_height())
	var rects:=[]
	rects.resize(unique.size())
	var x:=0
	var y:=0
	var bottom:=0
	var width:=0
	for index in order:
		var size:Vector2i=unique[index].get_size()
		if x+size.x+2>MAX_SIDE:
			x=0
			y=bottom
		if size.x+2>MAX_SIDE or y+size.y+2>MAX_SIDE:return _fail("Sheet does not fit")
		rects[index]=Rect2i(x+1,y+1,size.x,size.y)
		x+=size.x+2
		width=maxi(width,x)
		bottom=maxi(bottom,y+size.y+2)
	var atlas:=Image.create(width,bottom,false,Image.FORMAT_RGBA8)
	for index in order:
		var im:Image=unique[index]
		atlas.blit_rect(im,Rect2i(Vector2i.ZERO,im.get_size()),rects[index].position)
	for cell in cells:
		if not cell.is_empty():cell[0]=rects[cell[0]]
	character=id
	samples=rate
	frames=cells
	texture=ImageTexture.create_from_image(atlas)
	return true
