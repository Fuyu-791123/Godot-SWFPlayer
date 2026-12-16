extends Node
## Pool at most one atlas per filter nesting level. The children of each
## viewport render first, so a parent can safely sample only deeper levels.
const Effects=preload("effects.gd")
const MAX_SIDE=4096
var _levels:=[]
var _views:Array[SubViewport]=[]
var stats:={}

func _collect(parts:Array,depth:int)->bool:
	for part in parts:
		if part.size()<5 or not part[4] is Dictionary:continue
		var pass_info:Dictionary=part[4]
		# A mask can extend outside the source rectangle. Preserve clipping
		# by using the standalone renderer for such frames.
		if not pass_info.mask.is_empty() or depth>=12:return false
		if not _collect(pass_info.source,depth+1):return false
		while _levels.size()<=depth:_levels.append([])
		_levels[depth].append(pass_info)
	return true

func _plan(level:Array)->Vector2i:
	level.sort_custom(func(a,b):return a.rect.size.y>b.rect.size.y)
	var area:=0
	var width:=0
	for info in level:
		var size:=Vector2i(info.rect.size)+Vector2i(2,2)
		width=maxi(width,size.x)
		area+=size.x*size.y
	width=maxi(width,ceili(sqrt(area)))
	width=mini(MAX_SIDE,ceili(width/256.0)*256)
	var x:=0
	var y:=0
	var bottom:=0
	var identical:={}
	for info in level:
		var rect:Rect2=info.rect
		var extent:=Vector2i(rect.size)+Vector2i(2,2)
		if extent.x>width:return Vector2i.ZERO
		# Compare actual draw inputs, never just hashes. Exclude the
		# consuming filter: two filters can share the same underlying paint.
		var key:=[rect.size]
		for part in info.source:
			var local:Transform2D=part[3]
			local.origin-=rect.position
			var extra:Variant=part[4] if part.size()>4 else null
			if extra is Dictionary:
				key.append([part[2],part[3],extra.at,extra.rect.size,extra.rect.position-rect.position,extra.fx])
			else:key.append([part[0],part[1],part[2],local,extra])
		if identical.has(key):
			info.at=identical[key]
			info.shared=true
			continue
		if x+extent.x>width:
			x=0
			y=bottom
		info.at=Vector2(x+1,y+1)
		info.shared=false
		identical[key]=info.at
		x+=extent.x
		bottom=maxi(bottom,y+extent.y)
	if bottom>MAX_SIDE:return Vector2i.ZERO
	return Vector2i(width,ceili(bottom/128.0)*128)

func _flatten(out:Array,parts:Array,offset:Vector2,depth:int):
	for part in parts:
		var row:Array=part.duplicate()
		var t:Transform2D=part[3]
		t.origin+=offset
		row[3]=t
		if row.size()>=5 and row[4] is Dictionary:
			var info:Dictionary=row[4]
			var mat:=ShaderMaterial.new()
			match info.fx.kind:
				4:
					mat.shader=Effects.SCREEN
					row.append(info.rect)
				8:mat.shader=Effects.ADD
				_:
					mat.shader=Effects.EFFECT
					for k in info.fx:mat.set_shader_parameter(k,info.fx[k])
			mat.set_shader_parameter("region",Vector4(info.at.x,info.at.y,info.rect.size.x,info.rect.size.y))
			row[1]=mat
			row[4]=_views[depth].get_texture()
		out.append(row)

func render(canvas:Node,parts:Array,budget:int)->bool:
	_levels.clear()
	stats={"targets":0,"pixels":0,"shared":0}
	if not _collect(parts,0):return false
	var sizes:=[]
	var pixels:=0
	for d in range(_levels.size()-1,-1,-1):
		var size:=_plan(_levels[d])
		if size==Vector2i.ZERO:return false
		pixels+=size.x*size.y
		sizes.push_front(size)
	if pixels>budget*2:return false
	# Retain high water marks only while the pool fits the cap.
	var retained:=0
	var capacity:=[]
	for d in maxi(_views.size(),sizes.size()):
		var size:Vector2i=sizes[d] if d<sizes.size() else Vector2i.ZERO
		if d<_views.size():size=size.max(_views[d].size)
		retained+=size.x*size.y
		capacity.append(size)
	if retained>budget*2:
		capacity=sizes
		retained=pixels
	while _views.size()>capacity.size():_views.pop_back().free()
	for d in capacity.size():
		if d==_views.size():
			var view:=SubViewport.new()
			view.disable_3d=true
			view.transparent_bg=true
			view.render_target_update_mode=SubViewport.UPDATE_DISABLED
			var host:Node=self if d==0 else _views[d-1]
			host.add_child(view)
			view.add_child(Node2D.new())
			_views.append(view)
		if _views[d].size!=capacity[d]:_views[d].size=capacity[d]
	for d in range(_levels.size()-1,-1,-1):
		var draws:=[]
		for info in _levels[d]:
			if info.shared:
				stats.shared+=1
				continue
			_flatten(draws,info.source,info.at-info.rect.position,d+1)
		Effects.sync(_views[d].get_child(0),draws)
		_views[d].render_target_update_mode=SubViewport.UPDATE_ONCE
	var output:=[]
	_flatten(output,parts,Vector2.ZERO,0)
	Effects.sync(canvas,output)
	stats.targets=_levels.size()
	stats.pixels=retained
	_levels.clear()
	return true
