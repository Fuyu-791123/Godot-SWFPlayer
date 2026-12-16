shader_type canvas_item;
render_mode unshaded;
uniform sampler2D paint : filter_linear, repeat_disable;
uniform sampler2D pixel_paint : filter_nearest, repeat_disable;
uniform bool smooth_fill;
uniform bool tiled;
void fragment() {
	vec2 uv = tiled ? fract(UV) : UV;
	if (any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) discard;
	COLOR *= smooth_fill ? texture(paint,uv) : texture(pixel_paint,uv);
}
