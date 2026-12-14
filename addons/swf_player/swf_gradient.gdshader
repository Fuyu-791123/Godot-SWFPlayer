shader_type canvas_item;
render_mode unshaded;
uniform bool radial;
uniform int count;
uniform float stops[15];
uniform vec4 colors[15];
void fragment() {
	float t = radial ? length(UV) : (UV.x+1.0)*0.5;
	vec4 paint = colors[0];
	for (int i=1; i<15; i++) {
		if (i>=count || t<stops[i-1]) break;
		float span=stops[i]-stops[i-1];
		paint=mix(colors[i-1],colors[i],span>0.0 ? clamp((t-stops[i-1])/span,0.0,1.0) : 1.0);
	}
	COLOR *= paint;
}
