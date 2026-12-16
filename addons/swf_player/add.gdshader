shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 region;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec2 size = region.zw;
	vec2 uv = UV;
	if (size.x>0.0) {
		uv = (region.xy + UV*size)*TEXTURE_PIXEL_SIZE;
	} else size = 1.0/TEXTURE_PIXEL_SIZE;
	vec4 src = texture(TEXTURE,uv);
	COLOR = tint * vec4(src.rgb/max(src.a,0.00001),src.a);
}
