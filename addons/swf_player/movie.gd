extends "swf_bits.gd"
## Script-free SWF timeline. A snapshot per ShowFrame makes seeking deterministic.
const FrameTween=preload("tween.gd")
var _phase:=0.0
var _paint_phase:=0.0
const Bitmap=preload("bitmap.gd")
var images:={}
var morph_bytes:={}
var image_pixels:=0
const Effects=preload("effects.gd")
var effects:=Effects.new()
var large_effects:=false
var overrides:={}
var sheets:={}
const Shape=preload("swf_vector.gd")
const Morph=preload("swf_morph.gd")
const BYTE_LIMIT=16*1024*1024
const POSE_LIMIT=96
var fps:=0.0
var action_script_3:=false
var timeline_format_known:=true
var stage:=Rect2()
var frames:Array=[]
var labels:Dictionary={}
var problem:=""
var _symbols:Dictionary={}
var _poses:Dictionary={}
var _entries:=0
var _visits:=0
var _parts:=0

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
	for id in overrides:
		if not _symbols.has(id):return _fail("Unknown replacement symbol")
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
			21,35,36:
				if not root or size<3:return _fail("Invalid bitmap")
				var id:=raw.decode_u16(pos)
				if id==0 or _symbols.has(id) or images.has(id):return _fail("Duplicate bitmap")
				var im:=Bitmap.decode(raw.slice(pos,stop),tag,16777216-image_pixels)
				if im==null:return _fail("Unsupported bitmap %d"%id)
				image_pixels+=im.get_width()*im.get_height()
				images[id]=ImageTexture.create_from_image(im)
			2,22,32,83,46,39,84:
				if not root or size<4:return _fail("Invalid definition")
				var id:=raw.decode_u16(pos)
				if id==0 or images.has(id) or _symbols.has(id):return _fail("Duplicate or invalid character")
				if tag==39 and timeline_format_known and overrides.has(id):return _fail("Sprite overrides hide independent timelines")
				if overrides.has(id):
					_symbols[id]={"parts":[]}
				elif tag==39:
					var clip:=[]
					if not _timeline(pos+4,stop,raw.decode_u16(pos+2),clip,false):return false
					_symbols[id]=clip
				elif tag in [46,84]:
					var morph:=Morph.new()
					if not morph.read_morph(raw,pos,stop,tag==84):return _fail("Unsupported morph %d"%id)
					morph_bytes[id]=[raw.slice(pos,stop),tag==84]
					_symbols[id]=morph
				else:
					var shape:=Shape.new()
					shape.bitmaps=images
					var parts:=shape.compile(raw,tag,pos,stop)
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
			12,59,72,82:
				return _fail("ActionScript tag %d requires a script runtime. For AIR check the application descriptor and dependencies."%tag)
			69:
				if root and size>=4:action_script_3=bool(raw[pos]&8)
			9,41,64,65,77,86:pass
			_:return _fail("Unsupported SWF tag %d"%tag)
		pos=stop
	return _fail("Missing End tag")

func _place(display:Dictionary,frame:int,pos:int,end:int,extended:bool)->bool:
	if pos+3+int(extended)>end:return _fail("Truncated placement")
	var flags:=raw[pos]
	var more:=raw[pos+1] if extended else 0
	if flags&128 or more&252:return _fail("Unsupported placement flags")
	pos+=1+int(extended)
	var depth:=raw.decode_u16(pos)
	pos+=2
	if depth==0 or (flags&1 and not display.has(depth)):return _fail("Missing placement depth")
	# Index, local matrix, ratio, birth frame, multiplicative RGBA, depth, clip end, filters, additive RGBA, blend mode.
	var item:Array=display[depth].duplicate() if flags&1 else [0,Transform2D.IDENTITY,0,frame,Color.WHITE,depth,0,[],Vector4.ZERO,1]
	# Append operation, changed fields and update frame only for live clocks or compilation.
	if timeline_format_known:
		var operation:int=flags&3
		var touched:int=(flags&0x7c)|((more&3)<<8)
		if item.size()==10:
			item.append_array([operation,touched,frame])
		else:
			if item[12]==frame:
				touched|=int(item[11])
				if operation==1:operation=item[10]
			item[10]=operation
			item[11]=touched
			item[12]=frame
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
		var additive:=bits(1)
		var multiply:=bits(1)
		var n:=bits(4)
		var color:=Color.WHITE
		if multiply:
			for c in 4:color[c]=bits(n,true)/256.0
		item[4]=color
		var bias:=Vector4.ZERO
		if additive:
			for c in 4:bias[c]=bits(n,true)/255.0
			if bias.w!=0:return _fail("Alpha offset unsupported")
		item[8]=bias
		pos=(bit+7)>>3
	if flags&16:
		if pos+2>end:return _fail("Missing ratio")
		item[2]=raw.decode_u16(pos)
		pos+=2
	if flags&32:
		while pos<end and raw[pos]!=0:pos+=1
		pos+=1
	if flags&64:
		if pos+2>end:return _fail("Missing clip depth")
		item[6]=raw.decode_u16(pos)
		if item[6]<=depth:return _fail("Invalid clip depth")
		pos+=2
	if more&1:
		if pos>=end:return _fail("Missing filter count")
		var count:=raw[pos]
		pos+=1
		if count>8:return _fail("Too many filters")
		var filters:=[]
		for i in count:
			if pos>=end:return _fail("Missing filter")
			var kind:=raw[pos]
			pos+=1
			var fx:={"kind":kind}
			if kind==6:
				if pos+80>end:return _fail("Truncated color matrix")
				var rows:=PackedVector4Array()
				var bias:=Vector4()
				for j in 4:
					var row:=Vector4()
					for k in 4:row[k]=raw.decode_float(pos+4*k)
					bias[j]=raw.decode_float(pos+16)/255.0
					if not row.is_finite() or not is_finite(bias[j]):return _fail("Invalid color matrix")
					rows.append(row)
					pos+=20
				fx.rows=rows
				fx.bias=bias
			elif kind in [1,2]:
				if pos+(9 if kind==1 else 15)>end:return _fail("Truncated blur or glow")
				if kind==2:
					fx.glow=Color8(raw[pos],raw[pos+1],raw[pos+2],raw[pos+3])
					pos+=4
				fx.radius=Vector2(raw.decode_s32(pos),raw.decode_s32(pos+4))/131072.0
				if fx.radius.x<0 or fx.radius.y<0 or fx.radius.x>128 or fx.radius.y>128:return _fail("Invalid radius")
				pos+=8
				if kind==2:
					fx.strength=raw.decode_u16(pos)/256.0
					pos+=2
					fx.inner=bool(raw[pos]&128)
					fx.knockout=bool(raw[pos]&64)
					if (raw[pos]&63)!=33:return _fail("Only single-pass composite glow supported")
				elif raw[pos]!=8:return _fail("Only single-pass blur supported")
				pos+=1
			else:return _fail("Unsupported filter %d"%kind)
			filters.append(fx)
		item[7]=filters
	if more&2:
		if pos>=end or raw[pos] not in [0,1,4,8]:return _fail("Unsupported blend mode")
		item[9]=raw[pos]
		pos+=1
	if invalid or pos!=end:return _fail("Invalid placement fields")
	display[depth]=item
	return true

# A one-frame wrapper can still contain animated grandchildren. Do not
# flatten those, or a blend that relies on the external backdrop.
func _static_tree(id:int,seen:Dictionary,depth:int)->bool:
	if depth>16 or overrides.has(id) or sheets.has(id):return false
	if seen.has(id):return seen[id]
	seen[id]=false
	var clip:Variant=_symbols[id]
	if clip is Array:
		if clip.size()!=1:return false
		for item in clip[0]:
			if item[9]>1 or not _static_tree(item[0],seen,depth+1):return false
	seen[id]=true
	return true

func static_list(id:int)->Array:
	if not _symbols.has(id) or not _symbols[id] is Array or not _static_tree(id,{},0):
		problem="Expected an unmodified static sprite without backdrop blends"
		return []
	return _draw(_symbols[id],0)

## Atlases with animated descendant timelines cannot represent an independent phase vector.
func can_bake_life(id:int)->bool:
	var clip:Variant=_symbols.get(id)
	if not clip is Array:return false
	for row in clip:
		for item in row:
			var sub:Variant=_symbols.get(item[0])
			if sub is Array and not _static_tree(item[0],{},0):return false
	return true

func draw_list(index:int,phase:=0.0,paint_phase:=0.0,life:Dictionary={})->Array:
	return _draw(frames,index,phase,paint_phase,[],life)

func _draw(timeline:Array,index:int,phase:=0.0,paint_phase:=0.0,parents:Array=[],life:Dictionary={})->Array:
	_phase=phase
	_paint_phase=paint_phase
	var list:=[]
	effects=Effects.new()
	if large_effects:
		effects.pixel_limit=6291456
		effects.pass_limit=96
	_visits=0
	_parts=0
	problem=""
	_flatten(timeline,index,Transform2D.IDENTITY,Color.WHITE,parents,list,life)
	if problem.is_empty():problem=effects.problem
	return list

func _flatten(rows:Array,age:int,t:Transform2D,tint:Color,stack:Array,list:Array,life:Dictionary={}):
	var f:int=life.index if not life.is_empty() else age%rows.size()
	var masks:=[]
	var items:Array=rows[f]
	if _phase>0 and rows.size()>1 and (f+1<rows.size() or not stack.is_empty()):
		items=FrameTween.row(items,rows[(f+1)%rows.size()],_phase,_paint_phase)
	for original in items:
		var item:Array=original
		var active:Dictionary=life.kids.get(original[5],{}) if not life.is_empty() else {}
		if not active.is_empty():
			item=active.row
			if _phase>0 and original[0]==item[0] and original[3]==item[3]:
				# Keep normal sampling where the recorded pose belongs to the same live instance.
				item=original
		while not masks.is_empty() and masks.back()[0]<item[5]:masks.pop_back()
		var parts:=[]
		# Apply group opacity once after compositing a filtered sprite.
		# Fading every child separately exposes overlapping paint.
		var alpha:=1.0
		if (item[9] in [4,8] or not item[7].is_empty()) and item[4].a!=1.0 and _symbols[item[0]] is Array:
			alpha=item[4].a
			item=item.duplicate()
			var paint:Color=item[4]
			paint.a=1.0
			item[4]=paint
		var adjusted:bool=item[8]!=Vector4.ZERO
		_emit(rows,age,f,item,t,Color.WHITE if adjusted else tint,stack,parts,life)
		if adjusted:
			var rows4:=PackedVector4Array()
			for c in 4:
				var v:=Vector4.ZERO
				v[c]=tint[c]
				rows4.append(v)
			var bias:Vector4=item[8]*Vector4(tint.r,tint.g,tint.b,tint.a)
			parts=effects.wrap(parts,{"kind":6,"rows":rows4,"bias":bias})
		if not problem.is_empty():return
		for fx in item[7]:
			if fx.kind==2 and fx.strength==0 and not fx.knockout:continue
			parts=effects.wrap(parts,fx)
		if alpha!=1.0:
			for part in parts:part[2].a*=alpha
		if item[6]:
			if masks.size()>=8 or (not masks.is_empty() and item[6]>masks.back()[0]):
				problem="Crossing or excessive masks"
				return
			masks.append([item[6],parts])
			continue
		for mask in masks:
			_parts+=mask[1].size()
			if _parts>8192:
				problem="Mask geometry budget exceeded"
				return
			parts=[] if mask[1].is_empty() else effects.wrap(parts,{"kind":0},mask[1])
		if item[9] in [4,8]:parts=effects.wrap(parts,{"kind":item[9]})
		list.append_array(parts)
		if list.size()>2048 or not effects.problem.is_empty():
			problem=effects.problem if not effects.problem.is_empty() else "Display list limit"
			return

func _emit(rows:Array,age:int,f:int,item:Array,t:Transform2D,tint:Color,stack:Array,list:Array,life:Dictionary={}):
	_visits+=1
	if _visits>4096 or stack.size()>16:
		problem="Display list limit"
		return
	var id:int=item[0]
	var symbol:Variant=_symbols[id]
	var local:Transform2D=t*item[1]
	var color:Color=tint*item[4]
	if overrides.has(id):
		var patch:Array=overrides[id]
		list.append([patch[0],null,color,local,patch[1]])
		return
	var child_life:Dictionary=life.kids.get(item[5],{}) if not life.is_empty() else {}
	if sheets.has(id):
		var sheet:Array=sheets[id]
		var age_in_clip:int=child_life.age if not child_life.is_empty() else (age if rows.size()==1 else f)-item[3]
		var tick:=posmod(age_in_clip,symbol.size())*int(sheet[0])+floori(_phase*sheet[0])
		var mesh:Variant=sheet[1][tick]
		if mesh!=null:list.append([mesh,null,color,local,sheet[2]])
		return
	if symbol is Array:
		if stack.has(id):
			problem="Recursive sprite"
			return
		_flatten(symbol,(age if rows.size()==1 else f)-item[3],local,color,stack+[id],list,child_life)
		return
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
	_parts+=parts.size()
	if _parts>8192:
		problem="Geometry budget exceeded"
		return
	for part in parts:list.append([part[0],part[1],part[2]*color,local])
