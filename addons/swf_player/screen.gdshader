shader_type canvas_item;
render_mode unshaded;
uniform sampler2D background : hint_screen_texture, repeat_disable, filter_nearest;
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
	vec3 rgb = src.rgb / max(src.a,0.00001);
	vec3 dst = texture(background,SCREEN_UV).rgb;
	COLOR = tint * vec4(rgb + dst * (1.0-rgb),src.a);
}
