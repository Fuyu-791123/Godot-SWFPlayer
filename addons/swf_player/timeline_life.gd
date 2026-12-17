extends RefCounted
## Experimental AVM1 playback. Match a lifetime by depth, not by definition alone.
## Keep actual sprite id and retained clip properties alongside local age.
const MAX_ADVANCE_TICKS=4096
const MAX_STEP_VISITS=100000
var movie:RefCounted
var root:Dictionary={}
var problem:=""
var _visits:=0
const PROP_MASKS:=[[1,4],[2,16],[4,8],[6,64],[7,256],[8,8],[9,512]]
func seed(m:RefCounted,frame:int)->bool:
	movie=m
	root={}
	problem=""
	_visits=0
	root=_build(movie.frames,frame,frame,0)
	return problem.is_empty()

func _symbols_at(id:int)->Variant:
	return movie._symbols.get(id)
func _tag(item:Array)->int:
	return item[10] if item.size()>10 else 0
func _mask(item:Array,frame:int)->int:
	if item.size()>12 and item[12]!=frame:return 0
	return item[11] if item.size()>11 else -1
func _real(item:Array,prior:Array=[],rewind:=false,frame:=0)->Array:
	# Pure updates and Move+Character may carry only a subset of placement fields.
	# A final rewind placement uses the destination snapshot/defaults.
	if prior.is_empty() or rewind or _mask(item,frame)==-1:return item
	var row:=item.duplicate()
	for pair in PROP_MASKS:
		if _mask(item,frame)&pair[1]==0:row[pair[0]]=prior[pair[0]]
	return row

func _as_child(clip:Array,symbol:int,index:int,age:int,depth:int,state:Array)->Dictionary:
	var x:=_build(clip,index,age,depth)
	if not x.is_empty():
		x.id=symbol
		x.row=state
	return x

func _build(rows:Array,index:int,age:int,depth:int)->Dictionary:
	_visits+=1
	if _visits>MAX_STEP_VISITS or depth>16:
		problem="Independent clock initialization budget exceeded"
		return {}
	var node:={"index":index,"age":age,"kids":{}}
	var kids:Dictionary=node.kids
	for item in rows[index]:
		var child=_symbols_at(item[0])
		if not child is Array:continue
		var born=maxi(0,age-item[3]) if rows.size()==1 else maxi(0,index-item[3])
		kids[item[5]]=_as_child(child,item[0],born%child.size(),born,depth+1,item)
		if not problem.is_empty():return {}
	return node

func _step(node:Dictionary,rows:Array,next_index:int,wrap:bool,depth:int)->Dictionary:
	_visits+=1
	if _visits>MAX_STEP_VISITS or depth>16:
		problem="Independent clock reconciliation budget exceeded"
		return {}
	_visits+=rows[node.index].size()+rows[next_index].size()
	if _visits>MAX_STEP_VISITS:
		problem="Independent clock row budget exceeded"
		return {}
	var old_items:={}
	for item in rows[node.index]:old_items[item[5]]=item
	var out:={"index":next_index,"age":node.age+1,"kids":{}}
	for item in rows[next_index]:
		var at:int=item[5]
		var actual:Variant=node.kids.get(at)
		var previous:Variant=old_items.get(at)
		var match_prior:=false
		var dest_id:int=item[0]
		var dest_clip=_symbols_at(dest_id)
		if actual!=null and previous!=null:
			if wrap:
				# Sprite can persist at the same depth across an implicit AVM1 rewind.
				# Compare actual retained ratio, not just the prior authored row.
				match_prior=dest_clip is Array and actual.row[2]==item[2]
			elif previous[3]==item[3] and previous[0]==item[0]:
				match_prior=true # normal carry or pure Move
			elif _tag(item)==3:
				match_prior=true # at occupied depth, replacing a live Movie Clip changes its properties, not its definition
		if match_prior:
			var retained_id:int=actual.id
			var clip:Array=_symbols_at(retained_id)
			var cindex:int=(actual.index+1)%clip.size()
			var sub:=_step(actual,clip,cindex,cindex<=actual.index,depth+1)
			if sub.is_empty():return {}
			var effective:=_real(item,actual.row,wrap,next_index).duplicate()
			effective[0]=retained_id
			sub.id=retained_id
			sub.row=effective
			out.kids[at]=sub
		elif dest_clip is Array:
			out.kids[at]=_as_child(dest_clip,dest_id,0,0,depth+1,item)
			if not problem.is_empty():return {}
	return out

func advance(steps:int,first:int,last:int,loop:bool)->bool:
	problem=""
	_visits=0
	if steps>MAX_ADVANCE_TICKS:
		problem="Independent clock cannot skip more than %d root ticks"%MAX_ADVANCE_TICKS
		return false
	var next:=root
	for i in steps:
		var index:int=next.index+1
		var wrapped:=index>last
		if wrapped:
			if not loop:break
			index=first
		next=_step(next,movie.frames,index,wrapped,0)
		if not problem.is_empty():return false
	root=next
	return true
