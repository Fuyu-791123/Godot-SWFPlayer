extends "swf_bits.gd"
## Static un-stroked DefineShape fills. Build once per symbol, reuse at placement time.
## Coordinates stay in twips until geometry is emitted. Unsupported styles fail closed.
const GRADIENT=preload("swf_gradient.gdshader")
const MAX_EDGES=8192
const MAX_WORK=2000000
var styles:Array=[]
var rgba:=false
var extended:=false
var nonzero:=false
var fill_bits:=0
var line_bits:=0
var base:=0
var edge_count:=0
var work:=0

func _align():
	bit=(bit+7)&~7

func _color()->Color:
	var r:=bits(8)
	var g:=bits(8)
	var b:=bits(8)
	return Color8(r,g,b,bits(8) if rgba else 255)

func _styles()->bool:
	_align()
	base=styles.size()
	var count:=bits(8)
	if extended and count==255:
		var lo:=bits(8)
		count=lo+256*bits(8)
	if styles.size()+count>256:return false
	for i in count:
		var kind:=bits(8)
		var style:={"kind":kind,"edges":[],"color":Color.WHITE}
		if kind==0:
			style.color=_color()
		elif kind in [16,18,19]:
			var m:=matrix(bit>>3,limit>>3)
			_align()
			var t:=Transform2D(Vector2(m[0],m[1]),Vector2(m[2],m[3]),Vector2(m[4],m[5]))
			if is_zero_approx(t.determinant()):return false
			style.inverse=t.affine_inverse()
			style.spread=bits(2)
			if style.spread==3 or bits(2)!=0:return false
			var n:=bits(4)
			if n==0:return false
			var colors:=PackedColorArray()
			var stops:=PackedFloat32Array()
			for j in n:
				var at:=bits(8)/255.0
				if j>0 and at<stops[j-1]:return false
				stops.append(at)
				colors.append(_color())
			if kind==19:
				var fraction:=bits(8)
				style.focal=(bits(8,true)*256+fraction)/256.0
				if absf(style.focal)>=1.0:return false
			style.stops=stops
			style.colors=colors
		else:return false
		styles.append(style)
	if bits(8)!=0:return false
	fill_bits=bits(4)
	line_bits=bits(4)
	return not invalid

func _fill()->int:
	var id:=bits(fill_bits)
	if not id:return -1
	var index:=base+id-1
	if index>=styles.size():invalid=true
	return index

func _edge(a:Vector2,b:Vector2,left:int,right:int):
	if a.y==b.y or left==right:return
	edge_count+=1
	if edge_count>MAX_EDGES:
		invalid=true
		return
	if left>=0:styles[left].edges.append([b,a])
	if right>=0:styles[right].edges.append([a,b])

func _curve(a:Vector2,c:Vector2,b:Vector2,left:int,right:int,depth:int):
	if invalid:return
	# At most 1/16 pixel midpoint error at source scale.
	if depth>=10 or (a-2.0*c+b).length_squared()<=25.0:
		_edge(a,b,left,right)
		return
	var p:=(a+c)*0.5
	var q:=(b+c)*0.5
	var mid:=(p+q)*0.5
	_curve(a,p,mid,left,right,depth+1)
	_curve(mid,q,b,left,right,depth+1)

func _records()->bool:
	var pen:=Vector2.ZERO
	var left:=-1
	var right:=-1
	while not invalid and bit<limit:
		if not bits(1):
			var flags:=bits(5)
			if not flags:return not invalid
			if flags&1:
				var n:=bits(5)
				pen=Vector2(bits(n,true),bits(n,true))
			if flags&2:left=_fill()
			if flags&4:right=_fill()
			if flags&8 and bits(line_bits)!=0:return false
			if flags&16 and not _styles():return false
			continue
		var straight:=bits(1)
		var n:=bits(4)+2
		var start:=pen
		if straight:
			if bits(1):pen+=Vector2(bits(n,true),bits(n,true))
			elif bits(1):pen.y+=bits(n,true)
			else:pen.x+=bits(n,true)
			_edge(start,pen,left,right)
		else:
			var control:=pen+Vector2(bits(n,true),bits(n,true))
			pen=control+Vector2(bits(n,true),bits(n,true))
			_curve(start,control,pen,left,right,0)
	return false

func _triangles(edges:Array)->PackedVector2Array:
	var levels:={}
	for edge in edges:
		var low:=minf(edge[0].y,edge[1].y)
		var high:=maxf(edge[0].y,edge[1].y)
		levels.get_or_add(low,[]).append(edge)
		levels.get_or_add(high,[])
	var ys:=levels.keys()
	ys.sort()
	var active:=[]
	var previous_top:float=-INF
	var points:=PackedVector2Array()
	var i:=1
	while i<ys.size():
		var top:float=ys[i-1]
		var bottom:float=ys[i]
		var mid:=(top+bottom)*0.5
		if top!=previous_top:
			# An intersection can split the current band without changing its top.
			for j in range(active.size()-1,-1,-1):
				if maxf(active[j][0].y,active[j][1].y)<=top:active.remove_at(j)
			active.append_array(levels.get(top,[]))
			previous_top=top
		work+=active.size()
		if work>MAX_WORK:
			invalid=true
			return PackedVector2Array()
		var crossings:=[]
		for e in active:
			var a:Vector2=e[0]
			var b:Vector2=e[1]
			var slope:=(b.x-a.x)/(b.y-a.y)
			crossings.append([a.x+(mid-a.y)*slope,a.x+(top-a.y)*slope,a.x+(bottom-a.y)*slope,1 if b.y>a.y else -1])
		crossings.sort_custom(func(a,b):return a[0]<b[0])
		# Split at edge intersections so the order stays constant within each band.
		var split:=false
		for j in range(1,crossings.size()):
			var a:float=crossings[j][1]-crossings[j-1][1]
			var b:float=crossings[j][2]-crossings[j-1][2]
			if minf(a,b)>=-0.01:continue
			var cut:=top+(bottom-top)*a/(a-b)
			if not (cut>top and cut<bottom):
				invalid=true
				return PackedVector2Array()
			ys.insert(i,cut)
			split=true
			break
		if split:continue
		i+=1
		var winding:=0
		var last:Array=[]
		for c in crossings:
			if winding!=0:
				var p:=Vector2(last[1],top)/20.0
				var q:=Vector2(c[1],top)/20.0
				var r:=Vector2(c[2],bottom)/20.0
				var s:=Vector2(last[2],bottom)/20.0
				points.append_array(PackedVector2Array([p,q,r,p,r,s]))
			winding=winding+c[3] if nonzero else 1-winding
			last=c
		if winding!=0:
			invalid=true
			return PackedVector2Array()
	return points

func compile(bytes:PackedByteArray,tag:int,pos:int,end:int)->Array:
	if tag not in [2,22,32,83] or pos<0 or end>bytes.size() or pos+3>end:return []
	raw=bytes
	bit=(pos+2)*8
	limit=end*8
	invalid=false
	styles.clear()
	edge_count=0
	work=0
	extended=tag!=2
	rgba=tag in [32,83]
	nonzero=false
	for i in (2 if tag==83 else 1):
		var n:=bits(5)
		bit+=4*n
		_align()
	if tag==83:nonzero=(bits(8)&4)!=0
	if not _styles() or not _records():return []
	return _meshes()

func _meshes()->Array:
	var result:=[]
	for style in styles:
		var points:=_triangles(style.edges)
		if invalid:return []
		if points.is_empty():continue
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=points
		var mesh:=ArrayMesh.new()
		var mat:ShaderMaterial
		if style.kind!=0:
			var uv:=PackedVector2Array()
			for p in points:uv.append((style.inverse*p)/819.2)
			arrays[Mesh.ARRAY_TEX_UV]=uv
			mat=ShaderMaterial.new()
			mat.shader=GRADIENT
			mat.set_shader_parameter("radial",style.kind!=16)
			mat.set_shader_parameter("spread",style.get("spread",0))
			mat.set_shader_parameter("focal",style.get("focal",0.0))
			mat.set_shader_parameter("count",style.stops.size())
			style.stops.resize(15)
			style.colors.resize(15)
			mat.set_shader_parameter("stops",style.stops)
			mat.set_shader_parameter("colors",style.colors)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.append([mesh,mat,style.color])
	return result

static func instantiate(parts:Array)->Node2D:
	var root:=Node2D.new()
	for part in parts:
		var node:=MeshInstance2D.new()
		node.mesh=part[0]
		node.material=part[1]
		node.self_modulate=part[2]
		root.add_child(node)
	return root
