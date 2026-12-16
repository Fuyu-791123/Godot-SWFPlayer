shader_type canvas_item;
render_mode unshaded;
// SubViewports store premultiplied pixels. Convert back before normal blending.
uniform int kind;
uniform sampler2D mask_tex : filter_nearest, repeat_disable;
uniform vec2 radius;
uniform vec4 glow;
uniform float strength;
uniform bool inner;
uniform bool knockout;
uniform vec4 rows[4];
uniform vec4 bias;
uniform vec4 region;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec2 size = region.zw;
	vec2 uv = UV;
	if (size.x>0.0) {
		uv = (region.xy + UV*size)*TEXTURE_PIXEL_SIZE;
	} else size = 1.0/TEXTURE_PIXEL_SIZE;
	vec4 src = texture(TEXTURE, uv);
	vec4 out_col = vec4(src.rgb / max(src.a, 0.00001), src.a);
	if (kind == 0) {
		out_col.a *= texture(mask_tex, UV).a;
	} else if (kind == 6) {
		out_col = clamp(vec4(dot(rows[0],out_col), dot(rows[1],out_col),
			dot(rows[2],out_col), dot(rows[3],out_col)) + bias, 0.0, 1.0);
	} else {
		// Bounded tent approximation, independent of blur radius.
		vec4 sum = vec4(0.0);
		for (int y=-4; y<=4; y++) {
			for (int x=-4; x<=4; x++) {
				vec2 at = UV + vec2(float(x),float(y))*radius/size*0.25;
				if (all(greaterThanEqual(at,vec2(0.0))) && all(lessThan(at,vec2(1.0)))) {
					vec2 coord = at;
					if (region.z>0.0) coord = (region.xy+clamp(at*size,vec2(0.5),size-0.5))*TEXTURE_PIXEL_SIZE;
					sum += texture(TEXTURE,coord)*float((5-abs(x))*(5-abs(y)))/625.0;
				}
			}
		}
		if (kind == 1) {
			out_col = vec4(sum.rgb/max(sum.a,0.00001),sum.a);
		} else if (inner) {
			float g = clamp((1.0-sum.a)*strength*glow.a,0.0,1.0);
			if (knockout) out_col = vec4(glow.rgb,g*src.a);
			else out_col.rgb = mix(out_col.rgb,glow.rgb,g);
		} else {
			float g = (1.0-src.a)*clamp(sum.a*strength*glow.a,0.0,1.0);
			if (knockout) out_col = vec4(glow.rgb,g);
			else out_col = vec4((src.rgb+glow.rgb*g)/max(src.a+g,0.00001),src.a+g);
		}
	}
	COLOR = tint*out_col;
}
