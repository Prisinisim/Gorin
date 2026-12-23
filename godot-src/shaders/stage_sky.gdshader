// The duel backdrop at the hour of each realm. The painted sunset is regraded by its brightness
// into a new palette (dawn, morning rain, sunset, dusk, moonlight), then lit: sun shafts that stream
// out between the torii posts and the pagodas, dust drifting in the light, mist, stars and a moon,
// and in the fire realm two braziers with heat shimmering above them. UV is the picture's own
// 1280x720 space, so everything stays pinned to the painting however the stage is cropped.
shader_type canvas_item;

uniform vec3 g_lo = vec3(0.0);       // the palette the brightness maps onto: shadows, sky, sun
uniform vec3 g_mid = vec3(0.5);
uniform vec3 g_hi = vec3(1.0);
uniform float g_mix = 0.0;           // 0 keeps the painted sunset
uniform float g_gamma = 1.0;         // shrinks (above 1) or spreads the sun's glow
uniform vec2 sun = vec2(0.5, 0.47);
uniform vec3 ray_col = vec3(1.0, 0.85, 0.6);
uniform float rays = 0.0;
uniform int samples = 20;
uniform float dust = 0.0;
uniform vec3 mist_col = vec3(1.0);
uniform float mist = 0.0;
uniform float night = 0.0;           // stars and a moon in place of the sun
uniform float fire = 0.0;            // braziers and their heat
uniform float shimmer = 1.0;         // 0 in Calm: the braziers burn but the air holds still
uniform float hz = 0.684;            // the horizon line in the picture

varying vec4 vcol;
void vertex() { vcol = COLOR; }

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

// how much open sky shows at a point: the bright parts of the painting, not the silhouettes
float open_sky(sampler2D tex, vec2 uv) {
	vec3 c = texture(tex, uv).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	return smoothstep(0.24, 0.62, l) * step(uv.y, hz);
}

// a brazier in picture pixels: an iron bowl on three legs, standing just in front of the horizon
float brazier(vec2 p, float bx) {
	vec2 q = p - vec2(bx, 476.0);
	float bowl = step(abs(q.y), 9.0) * step(abs(q.x), 30.0 - (q.y + 9.0) * 0.7);
	float rim = step(abs(q.y + 10.0), 2.2) * step(abs(q.x), 34.0);
	float legs = 0.0;
	for (int i = -1; i <= 1; i++) {
		float lx = float(i) * 15.0 + q.y * float(i) * 0.25;
		legs = max(legs, step(abs(q.x - lx), 2.2) * step(0.0, q.y) * step(q.y, 30.0));
	}
	return max(max(bowl, rim), legs);
}

vec4 flame(vec2 p, float bx, float t) {
	vec2 q = p - vec2(bx, 466.0);
	float h = 70.0;
	float v = clamp(-q.y / h, 0.0, 1.0);
	float wob = (vnoise(vec2(q.y * 0.06 - t * 3.0, bx)) - 0.5) * 12.0 * v;
	float w = 24.0 * (1.0 - v) * sqrt(v + 0.04);
	float n = vnoise(vec2(q.x * 0.08, q.y * 0.07 + t * 4.5)) * 0.6 + vnoise(vec2(q.x * 0.17, q.y * 0.15 + t * 7.0)) * 0.4;
	float d = abs(q.x - wob) / max(w, 0.001);
	float a = smoothstep(1.0, 0.45, d + (n - 0.5) * 0.7) * step(q.y, 2.0) * step(-h, q.y);
	vec3 col = mix(vec3(0.75, 0.12, 0.06), vec3(1.0, 0.6, 0.18), smoothstep(0.85, 0.3, d + v * 0.4));
	col = mix(col, vec3(1.0, 0.93, 0.66), smoothstep(0.45, 0.0, d + v * 0.9));
	return vec4(col, a);
}

void fragment() {
	vec2 uv = UV;
	vec2 P = uv * vec2(1280.0, 720.0);
	float t = TIME;
	// heat shimmer: the air above each brazier bends what lies behind it
	if (fire > 0.0 && shimmer > 0.0) {
		for (int i = 0; i < 2; i++) {
			float bx = i == 0 ? 336.0 : 944.0;
			float up = clamp((440.0 - P.y) / 210.0, 0.0, 1.0);
			float col = smoothstep(62.0, 0.0, abs(P.x - bx)) * up * smoothstep(1.0, 0.5, up) * step(P.y, 440.0);
			uv.x += sin(P.y * 0.13 - t * 7.0 + P.x * 0.05) * 1.6 / 1280.0 * col * fire * shimmer;
			uv.y += sin(P.x * 0.11 + t * 5.0) * 0.8 / 720.0 * col * fire * shimmer;
		}
		// a faint haze over the warm ground line
		float hb = smoothstep(18.0, 0.0, abs(P.y - hz * 720.0 + 6.0));
		uv.x += sin(P.y * 0.5 - t * 4.0 + P.x * 0.02) * 0.7 / 1280.0 * hb * fire * shimmer;
	}
	vec4 src = texture(TEXTURE, uv);
	vec3 c = grade(src.rgb);

	// the moon and the stars
	if (night > 0.0) {
		vec2 d = (uv - sun) * vec2(1.7778, 1.0);
		float r = length(d);
		float disc = smoothstep(0.052, 0.048, r);
		float shade = 0.82 + 0.18 * vnoise(d * 70.0) - 0.12 * vnoise(d * 22.0 + 3.0);
		float halo = exp(-r * 9.0) * 0.45;
		float sky = step(uv.y, hz) * smoothstep(0.08, 0.3, open_sky(TEXTURE, uv) + 0.3) ;
		vec3 moonc = vec3(0.93, 0.95, 1.0) * shade;
		c += vec3(0.55, 0.65, 0.9) * halo * night * sky;
		// the moon sits behind the torii: only open sky shows it
		float clear = smoothstep(0.08, 0.2, dot(src.rgb, vec3(0.3, 0.59, 0.11)));
		c = mix(c, moonc, disc * night * clear);
		vec2 sg = floor(P / 3.0);
		float s = hash(sg);
		float tw = 0.6 + 0.4 * sin(t * (1.0 + s * 3.0) + s * 40.0);
		float star = step(0.9965, s) * tw * smoothstep(0.62, 0.2, uv.y) * clear * (1.0 - smoothstep(0.0, 0.2, halo));
		c += vec3(0.85, 0.9, 1.0) * star * night;
	}

	// sun shafts: march toward the sun and gather the open sky between here and there
	if (rays > 0.0) {
		vec2 dir = (sun - uv);
		float acc = 0.0;
		float wsum = 0.0;
		float w = 1.0;
		float j = hash(P + fract(t)) * 0.8;
		for (int i = 0; i < 24; i++) {
			if (i >= samples) { break; }
			float k = (float(i) + j) / float(samples);
			acc += open_sky(TEXTURE, uv + dir * k * 0.92) * w;
			wsum += w;
			w *= 0.94;
		}
		float sh = acc / max(wsum, 0.001);
		// the shafts fade with distance from the sun and stay off the open sky itself
		float fall = exp(-length((uv - sun) * vec2(1.6, 1.0)) * 1.7);
		float here = 1.0 - open_sky(TEXTURE, uv) * 0.85;
		float beam = sh * fall * here * rays;
		// slow breathing so the light feels alive
		beam *= 0.85 + 0.15 * sin(t * 0.6 + atan(dir.y, dir.x) * 9.0);
		c += ray_col * beam;
		// dust drifting through the light
		if (dust > 0.0) {
			float dd = 0.0;
			for (int L = 0; L < 3; L++) {
				float sc = 22.0 + float(L) * 14.0;
				vec2 q = P / sc + vec2(t * (0.05 + 0.03 * float(L)), -t * (0.08 + 0.02 * float(L)));
				vec2 cell = floor(q);
				vec2 f = fract(q);
				float h = hash(cell + float(L) * 17.0);
				vec2 pt = vec2(hash(cell + 3.1), hash(cell + 7.7));
				pt += vec2(sin(t * 0.7 + h * 30.0), cos(t * 0.5 + h * 20.0)) * 0.18;
				float m = smoothstep(0.07 - float(L) * 0.015, 0.0, length(f - pt)) * step(0.55, h);
				dd += m * (0.5 + 0.5 * sin(t * 2.0 + h * 50.0));
			}
			c += ray_col * dd * (beam * 2.6 + 0.04) * dust;
		}
	}
	// dust and leaves on the wind without shafts behind them
	if (rays <= 0.0 && dust > 0.0) {
		float q = 0.0;
		vec2 v = P / 26.0 + vec2(-t * 0.9, t * 0.12);
		vec2 cell = floor(v);
		float h = hash(cell);
		vec2 pt = vec2(hash(cell + 3.1), hash(cell + 7.7));
		q = smoothstep(0.06, 0.0, length(fract(v) - pt)) * step(0.7, h);
		c += ray_col * q * 0.35 * dust;
	}

	// low mist along the horizon, moving slowly
	if (mist > 0.0) {
		float band = exp(-pow((uv.y - hz + 0.03) / 0.07, 2.0));
		float n = vnoise(vec2(P.x * 0.006 - t * 0.05, P.y * 0.02)) * 0.7 + vnoise(vec2(P.x * 0.017 + t * 0.08, P.y * 0.05)) * 0.3;
		c = mix(c, mist_col, band * (0.35 + 0.65 * n) * mist);
	}

	// two braziers in the fire realm, with their glow on the ground
	if (fire > 0.0) {
		for (int i = 0; i < 2; i++) {
			float bx = i == 0 ? 336.0 : 944.0;
			float glow = exp(-length((P - vec2(bx, 440.0)) * vec2(1.0, 1.3)) / 70.0);
			c += vec3(1.0, 0.55, 0.2) * glow * 0.32 * fire * (0.9 + 0.1 * sin(t * 9.0 + float(i) * 2.0));
			float b = brazier(P, bx);
			c = mix(c, vec3(0.08, 0.04, 0.05), b * fire);
			vec4 fl = flame(P, bx, t + float(i) * 1.7);
			c = mix(c, fl.rgb, fl.a * fire);
		}
	}
	COLOR = vec4(c, src.a) * vcol;
}
