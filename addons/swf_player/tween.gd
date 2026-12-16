extends RefCounted
## Interpolate only the same live instance. Display-list changes stay discrete.
static func row(current:Array,following:Array,fraction:float,paint_fraction:float)->Array:
	var result:=[]
	var j:=0
	for item in current:
		while j<following.size() and following[j][5]<item[5]:j+=1
		if j>=following.size() or following[j][5]!=item[5]:
			result.append(item)
			continue
		var other:Array=following[j]
		if is_same(item,other) or item[0]!=other[0] or item[3]!=other[3] or item[6]!=other[6] or item[9]!=other[9]:
			result.append(item)
			continue
		var pose:Array=item.duplicate()
		var a:Transform2D=item[1]
		var b:Transform2D=other[1]
		if a!=b and a.determinant()*b.determinant()>0:
			var matrix:=Transform2D(a.x.lerp(b.x,fraction),a.y.lerp(b.y,fraction),a.origin.lerp(b.origin,fraction))
			if matrix.determinant()*a.determinant()>0:pose[1]=matrix
		pose[2]=int(lerpf(item[2],other[2],fraction))
		if paint_fraction>0:
			pose[4]=item[4].lerp(other[4],paint_fraction)
			pose[8]=item[8].lerp(other[8],paint_fraction)
			pose[7]=_filters(item[7],other[7],paint_fraction)
		result.append(pose)
	return result

static func _filters(a:Array,b:Array,t:float)->Array:
	if is_same(a,b) or a.size()!=b.size():return a
	var out:=[]
	for i in a.size():
		var x:Dictionary=a[i]
		var y:Dictionary=b[i]
		if x.kind!=y.kind:return a
		var fx:=x.duplicate()
		if x.kind==6:
			var rows:=PackedVector4Array()
			for k in 4:rows.append(x.rows[k].lerp(y.rows[k],t))
			fx.rows=rows
			fx.bias=x.bias.lerp(y.bias,t)
		else:
			fx.radius=x.radius.lerp(y.radius,t)
			if x.kind==2:
				if x.inner!=y.inner or x.knockout!=y.knockout:return a
				fx.strength=lerpf(x.strength,y.strength,t)
				fx.glow=x.glow.lerp(y.glow,t)
		out.append(fx)
	return out
