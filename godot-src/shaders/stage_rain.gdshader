// Rain over the duel, drawn above the fighters. Streaks fall at a slant, puddles fill the ground
// as the fight goes on, and each drop that lands sends rings across them. The puddles hold the sky,
// and in Full graphics (REFLECT) the fighters' legs too, mirrored at their feet.
// UV is the stage box: 0 to 1 across and down.
shader_type canvas_item;
//@REFLECT

#ifdef REFLECT
uniform sampler2D screen : hint_screen_texture, filter_linear;
#endif
uniform sampler2D sky;                 // the backdrop picture
uniform vec2 sky_map = vec2(0.0, 1.0); // backdrop u = x + uv.x * y (its sides are cropped)
uniform vec3 g_lo = vec3(0.0);
uniform vec3 g_mid = vec3(0.5);
uniform vec3 g_hi = vec3(1.0);
uniform float g_mix = 0.0;
uniform float g_gamma = 1.0;
uniform float aspect = 1.4545;
uniform float hz = 0.684;              // the horizon
uniform float feet = 0.84;             // where the fighters stand
uniform float fill = 0.0;              // how full the puddles are, 0 to 1
uniform float rain = 1.0;
uniform int layers = 3;
uniform int part = 0;                  // 0 everything; 1 ground behind the fighters; 2 ground below their feet and the falling rain, in front
uniform int ring_cells = 1;            // 1 checks a 3x3 block of ripple cells, 0 only its own

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 grade(vec3 c) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float t = pow(clamp(l * 1.25, 0.0, 1.0), g_gamma);
	vec3 g = t < 0.32 ? mix(g_lo, g_mid, t / 0.32) : mix(g_mid, g_hi, (t - 0.32) / 0.68);
	return mix(c, g, g_mix);
}
vec3 sky_at(vec2 uv) {
	return grade(texture(sky, vec2(sky_map.x + uv.x * sky_map.y, clamp(uv.y, 0.0, 1.0))).rgb);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec4 o = vec4(0.0);

	// ---- puddles on the ground ----
	float g = uv.y - hz;
	// the fighters stand on the feet line: ground above it sits behind them, below it in front
	bool ground = part == 0 || (part == 1 && uv.y < feet + 0.004) || (part == 2 && uv.y >= feet + 0.004);
	if (g > 0.004 && ground) {
		// ground seen in perspective: far puddles flatten toward the horizon
		float z = 1.0 / (g + 0.03);
		vec2 pc = vec2((uv.x - 0.5) * aspect * z * 0.55, z * 0.42);
		float n = vnoise(pc * 1.3) * 0.62 + vnoise(pc * 3.1 + 5.0) * 0.38;
		float th = 0.9 - fill * 0.42;
		float pud = smoothstep(th, th + 0.05, n) * smoothstep(0.004, 0.03, g);
		// wet ground everywhere it rains: a little darker
		o = vec4(0.02, 0.03, 0.05, 0.16 * rain * fill);
		if (pud > 0.0) {
			// rings where drops land
			vec2 rp = pc * 2.2;
			vec2 off = vec2(0.0);
			float ring = 0.0;
			vec2 cell = floor(rp);
			for (int yy = -1; yy <= 1; yy++) {
				for (int xx = -1; xx <= 1; xx++) {
					if (ring_cells == 0 && (xx != 0 || yy != 0)) { continue; }
					vec2 cc = cell + vec2(float(xx), float(yy));
					float h = hash(cc);
					float ph = fract(t * (0.55 + 0.3 * h) + h * 7.0);
					vec2 ctr = cc + vec2(hash(cc + 1.7), hash(cc + 4.3));
					vec2 d = rp - ctr;
					float r = length(d * vec2(1.0, 2.6));
					float R = ph * 0.6;
					float k = exp(-pow((r - R) / 0.045, 2.0)) * (1.0 - ph) * (1.0 - ph);
					ring += k;
					off += normalize(d + 0.0001) * k;
				}
			}
			off *= 0.004 * rain;
			// the sky mirrored at the horizon
			vec2 su = vec2(uv.x, hz - (uv.y - hz) * 1.15) + off;
			vec3 refl = sky_at(su);
#ifdef REFLECT
			// below the fighters' feet, their own mirror image
			if (uv.y > feet - 0.02) {
				vec2 mu = vec2(uv.x, 2.0 * feet - uv.y) + off * 1.5;
				vec2 sc = SCREEN_UV + (mu - uv) * vec2(dFdx(SCREEN_UV.x) / dFdx(uv.x), dFdy(SCREEN_UV.y) / dFdy(uv.y));
				vec3 s = texture(screen, sc).rgb;
				vec3 bg = sky_at(mu);
				float fig = smoothstep(0.07, 0.16, distance(s, bg));
				refl = mix(refl, s, fig * smoothstep(feet - 0.02, feet + 0.01, uv.y));
			}
#endif
			float fres = 0.62 + 0.3 * smoothstep(0.0, 0.25, g);
			vec3 pc_col = refl * 0.9 + vec3(0.75, 0.82, 0.9) * ring * 0.55;
			o = mix(o, vec4(pc_col, fres), pud);
			// a thin bright lip where water meets ground
			float lip = smoothstep(th + 0.003, th + 0.012, n) * smoothstep(th + 0.03, th + 0.012, n);
			o.rgb += vec3(0.5, 0.55, 0.6) * lip * 0.25 * pud;
		}
	}

	// ---- falling streaks, three depths ----
	float streak = 0.0;
	for (int L = 0; L < 3; L++) {
		if (L >= layers || part == 1) { break; }
		float fl = float(L);
		float cols = 70.0 + fl * 45.0;
		vec2 q = vec2((uv.x + uv.y * 0.16) * cols, uv.y * (5.0 + fl * 2.0));
		float ci = floor(q.x);
		float h = hash(vec2(ci, fl * 13.0));
		float y = fract(q.y * 0.5 + t * (1.9 + fl * 0.6) * (0.8 + 0.4 * h) + h * 9.0);
		float len = 0.16 - fl * 0.03;
		float sx = abs(fract(q.x) - 0.5);
		float s = step(y, len) * smoothstep(0.0, len, y) * smoothstep(0.12, 0.0, sx) * step(0.55, h);
		streak += s * (0.55 - fl * 0.12);
	}
	o.rgb = mix(o.rgb, vec3(0.82, 0.88, 0.95), clamp(streak, 0.0, 1.0) * 0.55);
	o.a = max(o.a, clamp(streak, 0.0, 1.0) * 0.42 * rain);
	COLOR = o;
}
