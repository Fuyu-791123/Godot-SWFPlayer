extends RefCounted
## Build bounded offscreen passes only for filtered or masked placements.
const ADD=preload("add.gdshader")
const SCREEN=preload("screen.gdshader")
const EFFECT=preload("effect.gdshader")
var pixel_limit:=4194304
var pass_limit:=48
var pixels:=0
var passes:=0
var problem:=""

static func quad(rect:Rect2,region:=Rect2(0,0,1,1))->ArrayMesh:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var uv:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN])
	var vertices:=PackedVector2Array()
	for i in uv.size():
		vertices.append(rect.position+uv[i]*rect.size)
		uv[i]=region.position+uv[i]*region.size
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func wrap(parts:Array,fx:Dictionary,mask:Array=[])->Array:
	if parts.is_empty():return []
	var bounds:=Rect2()
	for part in parts:
		var box:AABB=part[0].get_aabb()
		var rect:Rect2=part[3]*Rect2(Vector2(box.position.x,box.position.y),Vector2(box.size.x,box.size.y))
		bounds=bounds.merge(rect) if bounds.has_area() else rect
	var pad:Vector2=fx.get("radius",Vector2.ZERO).ceil()
	if fx.get("inner",false):pad=Vector2.ZERO
	var origin:=(bounds.position-pad).floor()
	var rect:=Rect2(origin,(bounds.end+pad).ceil()-origin)
	if not rect.has_area():return []
	# A mask is instantiated separately for every placement it clips.
	var cost:=1 if mask.is_empty() else 2
	pixels+=int(rect.get_area())*cost
	passes+=cost
	if pixels>pixel_limit or passes>pass_limit or rect.size.x>4096 or rect.size.y>4096:
		problem="Offscreen pass budget exceeded"
		return []
	for part in mask:
		if part.size()>4 and part[4] is Dictionary:
			_count_copy(part[4])
			if not problem.is_empty():return []
	return [[quad(rect),null,Color.WHITE,Transform2D.IDENTITY,
		{"rect":rect,"source":parts,"mask":mask,"fx":fx}]]

func _count_copy(pass_info:Dictionary):
	if not problem.is_empty():return
	var cost:=1 if pass_info.mask.is_empty() else 2
	pixels+=int(pass_info.rect.get_area())*cost
	passes+=cost
	if pixels>pixel_limit or passes>pass_limit:
		problem="Repeated mask budget exceeded"
		return
	for parts in [pass_info.source,pass_info.mask]:
		for part in parts:
			if part.size()>4 and part[4] is Dictionary:_count_copy(part[4])

static func _surface(layer:MeshInstance2D,i:int,rect:Rect2,parts:Array)->ViewportTexture:
	var view:SubViewport
	if i<layer.get_child_count() and layer.get_child(i) is BackBufferCopy:layer.get_child(i).free()
	if i==layer.get_child_count():
		view=SubViewport.new()
		view.disable_3d=true
		view.transparent_bg=true
		layer.add_child(view)
	else:view=layer.get_child(i)
	view.size=Vector2i(rect.size)
	view.canvas_transform=Transform2D(0,-rect.position)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	sync(view,parts)
	return view.get_texture()

static func sync(parent:Node,parts:Array):
	for i in parts.size():
		if i==parent.get_child_count():parent.add_child(MeshInstance2D.new())
		var layer:MeshInstance2D=parent.get_child(i)
		var part:Array=parts[i]
		layer.mesh=part[0]
		layer.material=part[1]
		layer.self_modulate=part[2]
		layer.transform=part[3]
		layer.visible=true
		var extra:Variant=part[4] if part.size()>4 else null
		var used:=0
		if extra is Dictionary:
			layer.texture=_surface(layer,0,extra.rect,extra.source)
			used=1
			var mat:=ShaderMaterial.new()
			if extra.fx.kind==4:
				mat.shader=SCREEN
				var copy:BackBufferCopy
				if layer.get_child_count()>1 and layer.get_child(1) is BackBufferCopy:
					copy=layer.get_child(1)
				else:
					while layer.get_child_count()>1:layer.get_child(-1).free()
					copy=BackBufferCopy.new()
					copy.show_behind_parent=true
					layer.add_child(copy)
				copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
				used=2
			elif extra.fx.kind==8:mat.shader=ADD
			else:
				mat.shader=EFFECT
				for key in extra.fx:mat.set_shader_parameter(key,extra.fx[key])
			if not extra.mask.is_empty():
				if layer.get_child_count()>1 and layer.get_child(1) is BackBufferCopy:layer.get_child(1).free()
				mat.set_shader_parameter("mask_tex",_surface(layer,1,extra.rect,extra.mask))
				used=2
			layer.material=mat
		else:
			layer.texture=extra
			if part.size()>5:
				if layer.get_child_count()>0 and not layer.get_child(0) is BackBufferCopy:
					while layer.get_child_count()>0:layer.get_child(-1).free()
				if layer.get_child_count()==0:
					var copy:=BackBufferCopy.new()
					copy.show_behind_parent=true
					layer.add_child(copy)
				layer.get_child(0).copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
				used=1
		while layer.get_child_count()>used:layer.get_child(-1).free()
	while parent.get_child_count()>parts.size():parent.get_child(-1).free()
