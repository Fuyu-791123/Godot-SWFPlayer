shader_type canvas_item;
render_mode unshaded;
uniform sampler2D background : hint_screen_texture, repeat_disable, filter_nearest;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 src = texture(TEXTURE,UV);
	vec3 rgb = src.rgb / max(src.a,0.00001);
	vec3 dst = texture(background,SCREEN_UV).rgb;
	COLOR = tint * vec4(rgb + dst * (1.0-rgb),src.a);
}
