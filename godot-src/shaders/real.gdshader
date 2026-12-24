// The realistic samurai: the body frame, with its helmet, beard, mantle and back swords laid in by depth,
// every part recoloured for the look. The group map holds the part (R / 20) and how far away it is (G).
// Groups: 1 lacing, 2 hakama, 3 under-robe, 4 skin, 5 lacquer, 6 gold, 8 hair, 9 mantle, 11 beard.
shader_type canvas_item;

uniform sampler2D gmap : filter_nearest;
uniform sampler2D parts : filter_linear_mipmap;
uniform sampler2D pmap : filter_nearest;
uniform vec2 bsize = vec2(1.0);
uniform vec2 psize = vec2(1.0);
uniform vec4 cell = vec4(0.0);          // this frame in the body atlas: atlas x, y and where it sits in the frame
uniform vec4 pr[4];                     // head, beard, mantle, swords: atlas rect
uniform vec2 po[4];                     // and where each sits in the frame
uniform float pon[4];
uniform vec4 face_r = vec4(0.0);        // face paint map (lips, cheeks, face) and stubble map
uniform vec2 face_o = vec2(0.0);
uniform vec4 stub_r = vec4(0.0);
uniform vec2 stub_o = vec2(0.0);
uniform int mk = 0;
uniform float stub = 0.0;
uniform vec3 tgt[12];
uniform float has[12];
uniform float rl[12];
uniform int pat = 0;                    // 1 bushi lacing on the hakama, 2 merchant lattice
uniform vec3 lace = vec3(1.0);
uniform vec4 silhouette = vec4(0.0);
uniform vec3 kg1 = vec3(0.0);
uniform vec3 kg2 = vec3(0.0);
uniform float kga = 0.0;

varying vec4 vcol;
void vertex() { vcol = COLOR; }

vec3 recol(vec3 o, int g, vec2 p) {
	if (g > 0 && g < 12 && has[g] > 0.5 && rl[g] > 0.0) {
		vec3 t = tgt[g];
		float k = dot(o * 255.0, vec3(0.3, 0.59, 0.11)) / rl[g];
		if (k <= 1.0) { o = t * k; } else { float q = min(1.0, (k - 1.0) * 0.7); o = t + (vec3(1.0) - t) * q; }
		if (g == 2 && pat > 0) {
			if (pat == 1) {
				float row = mod(p.y, 9.0);
				if (row < 0.7) { o *= 0.6; }
				else if (abs(row - 4.0) < 0.6 && mod(p.x + mod(floor(p.y / 9.0), 2.0) * 5.0, 10.0) < 2.5) { o = mix(o, lace, 0.8); }
			} else {
				float d1 = mod(p.x + p.y, 14.0);
				float d2 = mod(p.x - p.y + 1400.0, 14.0);
				if (d1 < 0.7 || d2 < 0.7) { o = o * 0.6 + vec3(201.0, 154.0, 46.0) / 255.0 * 0.4; }
			}
		}
	}
	return o;
}

// one part laid at frame point p: colour with coverage, and its depth (1 = far)
vec4 part(int i, vec2 p, out float z, out int g) {
	z = 2.0; g = 0;
	if (pon[i] < 0.5) return vec4(0.0);
	vec2 q = p - po[i];
	if (q.x < 0.0 || q.y < 0.0 || q.x >= pr[i].z || q.y >= pr[i].w) return vec4(0.0);
	vec2 uv = (pr[i].xy + q) / psize;
	vec4 c = texture(parts, uv);
	vec4 m = texture(pmap, uv);
	z = m.g; g = int(floor(m.r * 255.0 / 20.0 + 0.5));
	return c;
}

vec4 sample_map(vec4 r, vec2 o, vec2 p) {
	vec2 q = p - o;
	if (q.x < 0.0 || q.y < 0.0 || q.x >= r.z || q.y >= r.w) return vec4(0.0);
	return texture(parts, (r.xy + q) / psize);
}

float cover(sampler2D tx, vec2 uv, vec2 p) {
	float a = texture(tx, uv).a;
	float z; int g;
	a = max(a, part(0, p, z, g).a);
	return a;
}

void fragment() {
	vec2 apx = UV * bsize;
	vec2 p = cell.zw + (apx - cell.xy);
	vec4 c0 = texture(TEXTURE, UV);
	vec4 m0 = texture(gmap, UV);
	int g0 = int(floor(m0.r * 255.0 / 20.0 + 0.5));
	vec4 L[5]; float Z[5]; int G[5];
	L[0] = c0; Z[0] = c0.a > 0.0 ? m0.g : 2.0; G[0] = g0;
	for (int i = 0; i < 4; i++) {
		L[i + 1] = part(i, p, Z[i + 1], G[i + 1]);
	}
	float A = 0.0;
	for (int i = 0; i < 5; i++) { A = max(A, L[i].a); }
	if (silhouette.a > 0.0) {
		COLOR = vec4(silhouette.rgb, A * silhouette.a) * vcol;
	} else {
		// recolour every layer, paint the face on the head's skin
		for (int i = 0; i < 5; i++) {
			if (L[i].a > 0.0) {
				vec3 o = recol(L[i].rgb, G[i], p);
				if (i == 1 && G[i] == 4) {
					if (stub > 0.0) {
						float s = sample_map(stub_r, stub_o, p).r;
						o = mix(o, o * vec3(0.55, 0.52, 0.52), s * stub);
					}
					if (mk > 0) {
						vec4 fm = sample_map(face_r, face_o, p);
						float lum = dot(o, vec3(0.3, 0.59, 0.11));
						if (mk == 4) { o = mix(o, vec3(0.96, 0.94, 0.9) * (0.55 + 0.6 * lum), fm.b * 0.85); }
						if (mk == 2 || mk == 3 || mk == 4) { o = mix(o, o * vec3(1.15, 0.72, 0.74), fm.g * 0.6); }
						if (mk == 1 || mk == 3 || mk == 4) { o = mix(o, vec3(0.62, 0.07, 0.14) * (0.6 + lum), fm.r * 0.9); }
					}
				}
				L[i].rgb = o;
			}
		}
		// lay them back to front by depth
		vec4 acc = vec4(0.0);
		bool done[5] = bool[5](false, false, false, false, false);
		for (int n = 0; n < 5; n++) {
			int k = -1; float zf = -1.0;
			for (int i = 0; i < 5; i++) {
				if (!done[i] && L[i].a > 0.0 && Z[i] > zf) { zf = Z[i]; k = i; }
			}
			if (k < 0) break;
			done[k] = true;
			vec4 s = L[k];
			acc.rgb = s.rgb * s.a + acc.rgb * (1.0 - s.a);
			acc.a = s.a + acc.a * (1.0 - s.a);
		}
		vec3 o = acc.a > 0.0 ? acc.rgb / acc.a : vec3(0.0);
		if (kga > 0.0 && A > 0.05) {
			vec2 px = 5.0 / bsize;
			vec2 pp = vec2(5.0);
			float e = 0.0;
			e = max(e, A - cover(TEXTURE, UV + vec2(-px.x, -px.y * 0.6), p + vec2(-pp.x, -pp.y * 0.6)));
			e = max(e, A - cover(TEXTURE, UV + vec2(-px.x * 1.5, 0.0), p + vec2(-pp.x * 1.5, 0.0)));
			e = max(e, A - cover(TEXTURE, UV + vec2(0.0, -px.y), p + vec2(0.0, -pp.y)));
			e = max(e, (A - cover(TEXTURE, UV + vec2(px.x, 0.0), p + vec2(pp.x, 0.0))) * 0.5);
			vec3 kc = mix(kg1, kg2, smoothstep(0.25, 0.85, p.y / 640.0 + 0.12 * sin(TIME * 0.6)));
			float k = kga * (0.78 + 0.22 * sin(TIME * 1.4));
			o += kc * e * k * 1.3;
			o = mix(o, o * 0.7 + kc * 0.45, k * 0.22);
		}
		COLOR = vec4(o, acc.a) * vcol;
	}
}
