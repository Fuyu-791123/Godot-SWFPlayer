extends RefCounted
## Decode common JPEG2/JPEG3 and Lossless2 (indexed or 32-bit ARGB) assets in memory.
const MAX_PIXELS=4194304

static func decode(data:PackedByteArray,tag:int,remaining:int)->Image:
	var im:=Image.new()
	var budget:=mini(remaining,MAX_PIXELS)
	if budget<=0:return null
	if tag==36:
		if data.size()<8 or data[2] not in [3,5]:return null
		var w:=data.decode_u16(3)
		var h:=data.decode_u16(5)
		if w*h==0 or w*h>budget:return null
		if data[2]==3:
			var count:=data[7]+1
			var stride:=(w+3)&~3
			var expected:=4*count+stride*h
			var indices:=data.slice(8).decompress(expected,FileAccess.COMPRESSION_DEFLATE)
			if indices.size()!=expected:return null
			var palette:=PackedInt64Array()
			for i in count:
				var a:=indices[4*i+3]
				var color:=a<<24
				if a:
					for c in 3:color|=mini(255,roundi(indices[4*i+c]*255.0/a))<<(8*c)
				palette.append(color)
			var output:=PackedByteArray()
			output.resize(w*h*4)
			for y in h:
				for x in w:
					var idx:=indices[count*4+y*stride+x]
					if idx>=count:return null
					output.encode_u32((y*w+x)*4,palette[idx])
			return Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,output)
		var pixels:=data.slice(7).decompress(w*h*4,FileAccess.COMPRESSION_DEFLATE)
		if pixels.size()!=w*h*4:return null
		for i in range(0,pixels.size(),4):
			var a:=pixels[i]
			for j in 3:
				pixels[i+j]=mini(255,roundi(pixels[i+j+1]*255.0/a)) if a else 0
			pixels[i+3]=a
		return Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,pixels)
	if data.size()<8 or tag not in [21,35]:return null
	var stop:=6+data.decode_u32(2) if tag==35 else data.size()
	if stop>data.size():return null
	var bytes:=data.slice(6 if tag==35 else 2,stop)
	if bytes.size()<4:return null
	if bytes.slice(0,4)==PackedByteArray([255,217,255,216]):bytes=bytes.slice(2)
	if bytes[0]==137:
		if im.load_png_from_buffer(bytes)!=OK:return null
	elif im.load_jpg_from_buffer(bytes)!=OK:return null
	var area:=im.get_width()*im.get_height()
	if area<=0 or area>budget:return null
	im.convert(Image.FORMAT_RGBA8)
	if tag==35 and stop<data.size():
		var alpha:=data.slice(stop).decompress(area,FileAccess.COMPRESSION_DEFLATE)
		if alpha.size()!=area:return null
		var rgba:=im.get_data()
		for i in area:rgba[4*i+3]=alpha[i]
		im.set_data(im.get_width(),im.get_height(),false,Image.FORMAT_RGBA8,rgba)
	return im
