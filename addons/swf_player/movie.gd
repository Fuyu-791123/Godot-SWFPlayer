extends "swf_bits.gd"
## Script-free SWF timeline. A snapshot per ShowFrame makes seeking deterministic.
const Shape=preload("swf_vector.gd")
const Morph=preload("swf_morph.gd")
const BYTE_LIMIT=16*1024*1024
const POSE_LIMIT=96
var fps:=0.0
var stage:=Rect2()
var frames:Array=[]
var labels:Dictionary={}
var problem:=""
var _symbols:Dictionary={}
var _poses:Dictionary={}
var _entries:=0
var _visits:=0

func _fail(message:String)->bool:
	problem=message
	return false

func read_file(path:String)->bool:
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:return _fail("Cannot open "+path)
	if file.get_length()<12 or file.get_length()>BYTE_LIMIT:return _fail("Invalid movie size")
	var bytes:=file.get_buffer(file.get_length())
	var length:=bytes.decode_u32(4)-8
	if length<6 or length>BYTE_LIMIT:return _fail("Invalid uncompressed size")
	match bytes.slice(0,3).get_string_from_ascii():
		"FWS":raw=bytes.slice(8)
		"CWS":raw=bytes.slice(8).decompress(length,FileAccess.COMPRESSION_DEFLATE)
		_:return _fail("Only FWS and CWS are supported")
	if raw.size()!=length:return _fail("Incomplete movie")
	limit=length*8
	var n:=bits(5)
	var x:=bits(n,true)
	var xmax:=bits(n,true)
	var y:=bits(n,true)
	var ymax:=bits(n,true)
	stage=Rect2(x/20.0,y/20.0,(xmax-x)/20.0,(ymax-y)/20.0)
	var pos:=(bit+7)>>3
	if invalid or not stage.has_area() or pos+4>length:return _fail("Invalid stage")
	fps=raw.decode_u16(pos)/256.0
	if fps<=0:return _fail("Invalid frame rate")
	if not _timeline(pos+4,length,raw.decode_u16(pos+2),frames,true):return false
	for clip in _symbols.values():
		if clip is Array and not _valid(clip):return false
	return _valid(frames)

func _valid(rows:Array)->bool:
	for row in rows:
		for item in row:
			if not _symbols.has(item[0]):return _fail("Missing symbol %d"%item[0])
	return true

func _timeline(pos:int,end:int,count:int,rows:Array,root:bool)->bool:
	if count<1 or count>8192:return _fail("Invalid frame count")
	var display:={}
	while pos+2<=end:
		var head:=raw.decode_u16(pos)
		pos+=2
		var tag:=head>>6
		var size:=head&63
		if size==63:
			if pos+4>end:return _fail("Missing tag length")
			size=raw.decode_u32(pos)
			pos+=4
		var stop:=pos+size
		if stop>end:return _fail("Truncated tag %d"%tag)
		match tag:
			0:
				if rows.size()!=count:return _fail("Frame count mismatch")
				return true
			1:
				_entries+=1+display.size()
				if rows.size()>=count or _entries>150000:return _fail("Timeline budget exceeded")
				var depths:=display.keys()
				depths.sort()
				var row:=[]
				for depth in depths:row.append(display[depth])
				rows.append(row)
			2,22,32,83,46,39:
				if not root or size<4:return _fail("Invalid definition")
				var id:=raw.decode_u16(pos)
				if id==0 or _symbols.has(id):return _fail("Duplicate or invalid character")
				if tag==39:
					var clip:=[]
					if not _timeline(pos+4,stop,raw.decode_u16(pos+2),clip,false):return false
					_symbols[id]=clip
				elif tag==46:
					var morph:=Morph.new()
					if not morph.read_morph(raw,pos,stop):return _fail("Unsupported morph %d"%id)
					_symbols[id]=morph
				else:
					var parts:=Shape.new().compile(raw,tag,pos,stop)
					if parts.is_empty():return _fail("Unsupported shape %d"%id)
					_symbols[id]={"parts":parts}
			26,70:
				if not _place(display,rows.size(),pos,stop,tag==70):return false
			28:
				if size!=2:return _fail("Invalid removal")
				display.erase(raw.decode_u16(pos))
			43:
				var zero:=raw.find(0,pos)
				if zero<=pos or zero>=stop:return _fail("Invalid label")
				if root:
					var label:=raw.slice(pos,zero).get_string_from_utf8()
					if labels.has(label) or rows.size()>=count:return _fail("Invalid or duplicate label")
					labels[label]=rows.size()+1
			9,41,64,65,69,77,86:pass
			_:return _fail("Unsupported SWF tag %d"%tag)
		pos=stop
	return _fail("Missing End tag")

func _place(display:Dictionary,frame:int,pos:int,end:int,extended:bool)->bool:
	if pos+3+int(extended)>end:return _fail("Truncated placement")
	var flags:=raw[pos]
	if flags&192 or (extended and raw[pos+1]!=0):return _fail("Unsupported placement flags")
	pos+=1+int(extended)
	var depth:=raw.decode_u16(pos)
	pos+=2
	if depth==0 or (flags&1 and not display.has(depth)):return _fail("Missing placement depth")
	# Index, local matrix, ratio, birth frame, multiplicative RGBA.
	var item:Array=display[depth].duplicate() if flags&1 else [0,Transform2D.IDENTITY,0,frame,Color.WHITE]
	if flags&2:
		if pos+2>end:return _fail("Missing character")
		item[0]=raw.decode_u16(pos)
		item[3]=frame
		pos+=2
	if flags&4:
		var m:=matrix(pos,end)
		item[1]=Transform2D(Vector2(m[0],m[1]),Vector2(m[2],m[3]),Vector2(m[4],m[5]))
		pos=(bit+7)>>3
	if flags&8:
		bit=pos*8
		limit=end*8
		if bits(1):return _fail("Additive color transform unsupported")
		var multiply:=bits(1)
		var n:=bits(4)
		var color:=Color.WHITE
		if multiply:
			for c in 4:color[c]=bits(n,true)/256.0
		item[4]=color
		pos=(bit+7)>>3
	if flags&16:
		if pos+2>end:return _fail("Missing ratio")
		item[2]=raw.decode_u16(pos)
		pos+=2
	if flags&32:
		while pos<end and raw[pos]!=0:pos+=1
		pos+=1
	if invalid or pos!=end:return _fail("Invalid placement fields")
	display[depth]=item
	return true

func draw_list(index:int)->Array:
	var list:=[]
	_visits=0
	problem=""
	_flatten(frames,index,Transform2D.IDENTITY,Color.WHITE,[],list)
	return list

func _flatten(rows:Array,age:int,t:Transform2D,tint:Color,stack:Array,list:Array):
	var f:=age%rows.size()
	for item in rows[f]:
		_visits+=1
		if _visits>4096 or list.size()>=2048 or stack.size()>16:
			problem="Display list limit"
			return
		var id:int=item[0]
		var symbol:Variant=_symbols[id]
		var local:Transform2D=t*item[1]
		var color:Color=tint*item[4]
		if symbol is Array:
			if stack.has(id):
				problem="Recursive sprite"
				return
			_flatten(symbol,(age if rows.size()==1 else f)-item[3],local,color,stack+[id],list)
			if not problem.is_empty():return
			continue
		var parts:Array
		if symbol is Dictionary:parts=symbol.parts
		else:
			var key:=Vector2i(id,item[2])
			if not _poses.has(key):
				var pose:Array=symbol.pose(item[2])
				if pose.is_empty():
					problem="Cannot render morph %d"%id
					return
				if _poses.size()>=POSE_LIMIT:_poses.erase(_poses.keys()[0])
				_poses[key]=pose
			parts=_poses[key]
		for part in parts:list.append([part[0],part[1],part[2]*color,local])
