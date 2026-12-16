shader_type canvas_item;
render_mode unshaded;
uniform bool radial;
uniform int count;
uniform int spread;
uniform float focal;
uniform float stops[15];
uniform vec4 colors[15];
void fragment() {
	float t = radial ? length(UV) : (UV.x+1.0)*0.5;
	if (radial && focal != 0.0) {
		// Distance along the ray from the focal point to the unit circle.
		vec2 d = UV - vec2(focal, 0.0);
		float b = d.x * focal;
		float c = 1.0 - focal * focal;
		t = (b + sqrt(b*b + c*dot(d,d))) / c;
	}
	if (spread == 1) t = 1.0 - abs(mod(t,2.0)-1.0);
	if (spread == 2) t = fract(t);
	vec4 paint = colors[0];
	for (int i=1; i<15; i++) {
		if (i>=count || t<stops[i-1]) break;
		float span=stops[i]-stops[i-1];
		paint=mix(colors[i-1],colors[i],span>0.0 ? clamp((t-stops[i-1])/span,0.0,1.0) : 1.0);
	}
	COLOR *= paint;
}
