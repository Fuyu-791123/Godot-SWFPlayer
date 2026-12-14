@tool
extends RefCounted
var raw: PackedByteArray
var bit := 0
var limit := 0
var invalid := false
func bits(n:int, signed_value := false) -> int:
	if n<0 or n>32 or bit<0 or bit+n>limit or bit+n>raw.size()*8:
		invalid = true
		return 0
	var v := 0
	for i in n:
		v = (v << 1) | ((raw[bit >> 3] >> (7-(bit & 7))) & 1)
		bit += 1
	if signed_value and n>0 and (v & (1 << (n-1))): v -= 1 << n
	return v

func matrix(pos:int, end:int) -> Array:
	bit = pos*8
	limit = end*8
	var m := [1.0,0.0,0.0,1.0,0.0,0.0]
	if bits(1):
		var n := bits(5)
		m[0] = bits(n,true)/65536.0
		m[3] = bits(n,true)/65536.0
	if bits(1):
		var n := bits(5)
		m[1] = bits(n,true)/65536.0
		m[2] = bits(n,true)/65536.0
	var t := bits(5)
	m[4] = bits(t,true)/20.0
	m[5] = bits(t,true)/20.0
	return m
