// The old page (a picture of the screen) rolls up from the bottom right corner like a scroll and
// travels off toward the top left, showing the new realm beneath. The roll is washi paper, lit
// round its curve, and it casts a soft shadow on both pages.
shader_type canvas_item;

uniform sampler2D page : filter_linear;
uniform float p = 0.0;          // 0 flat, 1 gone
uniform float aspect = 0.5625;  // width / height of the screen

float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 q = vec2(UV.x * aspect, UV.y);
	vec2 corner = vec2(aspect, 1.0);
	vec2 n = normalize(vec2(aspect * 0.8, 1.0));
	float span = dot(corner, n);
	float rad = 0.025 + 0.055 * p;                   // the roll thickens as it gathers paper
	float s = p * (span + rad * 2.2) - rad;          // where the roll sits, in from the corner
	float u = dot(corner - q, n);                    // this point's distance in from the corner
	float x = (u - s) / rad;
	vec4 o;
	if (x > 1.0) {
		// the page still lying flat, shaded where the roll leans over it
		o = vec4(texture(page, UV).rgb, 1.0);
		o.rgb *= 1.0 - smoothstep(2.4, 1.0, x) * 0.28;
	} else if (x < -1.0) {
		// the new realm, with the roll's shadow just behind it
		o = vec4(0.0, 0.0, 0.0, smoothstep(-5.0, -1.0, x) * 0.38 * (1.0 - smoothstep(0.85, 1.0, p)));
	} else {
		// the roll itself: paper's back, brightest along its top
		float along = dot(q, vec2(-n.y, n.x));
		vec3 paper = vec3(0.95, 0.91, 0.83);
		paper -= vec3(0.045) * hash(vec2(floor(along * 600.0), floor(x * 6.0)));
		float hump = sqrt(max(0.0, 1.0 - x * x));
		float light = 0.58 + 0.42 * hump;
		// the edges of the rolled layers
		float layers = 0.5 + 0.5 * sin((x + 1.0) * 9.0 + p * 6.0);
		paper *= 1.0 - 0.06 * layers * (1.0 - hump);
		o = vec4(paper * light, 1.0);
		o.rgb = mix(o.rgb, vec3(0.35, 0.3, 0.27), smoothstep(0.82, 1.0, abs(x)) * 0.6);
	}
	COLOR = o;
}
