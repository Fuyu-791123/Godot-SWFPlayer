extends "swf_vector.gd"
## DefineMorphShape (46) and fill-only DefineMorphShape2 (84), solid and normal pad gradient fills. Start edges own both sides' style indices.
var _start:Array=[]
var _finish:Array=[]
var _line_count:=0

func _path(first:bool)->Array:
	var result:=[]
	var pen:=Vector2.ZERO
	var left:=-1
	var right:=-1
	var nf:=bits(4)
	var nl:=bits(4)
	while not invalid and bit<limit:
		if not bits(1):
			var flags:=bits(5)
			if not flags:return [] if invalid else result
			if flags&16 or (not first and flags&14):return []
			if flags&1:
				var width:=bits(5)
				pen=Vector2(bits(width,true),bits(width,true))
			if flags&2:left=bits(nf)-1
			if flags&4:right=bits(nf)-1
			if left>=styles.size() or right>=styles.size():return []
			if flags&8 and bits(nl)>_line_count:return []
			continue
		var straight:=bits(1)
		var n:=bits(4)+2
		var from:=pen
		var control:Vector2
		if straight:
			if bits(1):pen+=Vector2(bits(n,true),bits(n,true))
			elif bits(1):pen.y+=bits(n,true)
			else:pen.x+=bits(n,true)
			control=(from+pen)*0.5
		else:
			control=pen+Vector2(bits(n,true),bits(n,true))
			pen=control+Vector2(bits(n,true),bits(n,true))
		if result.size()>=MAX_EDGES:return []
		result.append([from,control,pen,left,right])
	return []

func read_morph(bytes:PackedByteArray,pos:int,end:int,extended:=false)->bool:
	_start.clear()
	_finish.clear()
	styles.clear()
	invalid=false
	if pos<0 or end>bytes.size() or pos+8>end:return false
	raw=bytes
	bit=(pos+2)*8
	limit=end*8
	for i in (4 if extended else 2):
		var n:=bits(5)
		bit+=n*4
		_align()
	if extended and bits(8)!=0:return false
	var offset:=bit>>3
	if invalid or offset+4>end:return false
	var second:=offset+4+raw.decode_u32(offset)
	if second>=end:return false
	limit=second*8
	bit+=32
	rgba=true
	var count:=bits(8)
	if count==0 or count==255:return false
	for i in count:
		var kind:=bits(8)
		if kind==0:
			var a:=_color()
			var b:=_color()
			styles.append({"kind":0,"a":a,"b":b,"edges":[]})
		elif kind in [16,18]:
			var start_matrix:=matrix(bit>>3,second)
			_align()
			var end_matrix:=matrix(bit>>3,second)
			_align()
			var stops:=bits(8)
			if stops<1 or stops>15:return false
			var pairs:=[]
			for j in stops:
				var at:=bits(8)
				var a:=_color()
				var to:=bits(8)
				var b:=_color()
				if j and (at<pairs.back()[0] or to<pairs.back()[2]):return false
				pairs.append([at,a,to,b])
			styles.append({"kind":kind,"color":Color.WHITE,"edges":[],
				"from":start_matrix,"to":end_matrix,"pairs":pairs})
		else:return false
	_line_count=bits(8)
	if _line_count==255 or (extended and _line_count!=0):return false
	for i in _line_count:
		# Zero width alone can still mean a visible hairline.
		bit+=32
		var a:=_color()
		var b:=_color()
		if a.a>0 or b.a>0:return false
	var start:=_path(true)
	_align()
	if invalid or start.is_empty() or bit!=limit:return false
	limit=end*8
	var finish:=_path(false)
	_align()
	if invalid or finish.size()!=start.size() or bit!=limit:return false
	_start=start
	_finish=finish
	return true

func pose(ratio:int)->Array:
	if _start.is_empty() or ratio<0 or ratio>65535:return []
	var weight:=ratio/65535.0
	edge_count=0
	work=0
	invalid=false
	for style in styles:
		style.edges.clear()
		if style.kind==0:
			style.color=style.a.lerp(style.b,weight)
			continue
		# Morph each matrix component before inversion, without angle decomposition.
		var m:=PackedFloat32Array()
		for j in 6:m.append(lerpf(style.from[j],style.to[j],weight))
		var t:=Transform2D(Vector2(m[0],m[1]),Vector2(m[2],m[3]),Vector2(m[4],m[5]))
		if absf(t.determinant())<1e-13:return []
		style.inverse=t.affine_inverse()
		var stops:=PackedFloat32Array()
		var colors:=PackedColorArray()
		for pair in style.pairs:
			stops.append(lerpf(pair[0],pair[2],weight)/255.0)
			colors.append(pair[1].lerp(pair[3],weight))
		style.stops=stops
		style.colors=colors
	for i in _start.size():
		var a:Array=_start[i]
		var b:Array=_finish[i]
		_curve(a[0].lerp(b[0],weight),a[1].lerp(b[1],weight),a[2].lerp(b[2],weight),a[3],a[4],0)
		if invalid:return []
	return _meshes()
