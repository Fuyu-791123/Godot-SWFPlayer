shader_type canvas_item;
render_mode unshaded, blend_add;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 src = texture(TEXTURE,UV);
	COLOR = tint * vec4(src.rgb/max(src.a,0.00001),src.a);
}
