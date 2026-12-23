// Recolours the ByteBox samurai for a look. A second picture (the group map) says which
// part each pixel belongs to: 1 dark, 2 main (pants, scarf), 3 robe, 4 skin, 5 hat, 6 tan,
// 7 belt, 8 petals, 9 cap, 10 face. Each part keeps its shading but takes the look's colour.
shader_type canvas_item;

uniform sampler2D gmap : filter_nearest;
uniform vec3 tgt[11];
uniform float has[11];
uniform float rl[11];
uniform int pat = 0;           // 1 bushi lacing, 2 merchant lattice
uniform vec3 lace = vec3(1.0);
uniform vec2 tsize = vec2(1.0);
uniform float fw = 453.0;
uniform vec4 silhouette = vec4(0.0); // when alpha > 0, draw a flat shadow of this colour
// kago light: the colours of the gods you carry, glowing faintly on the armour and along its edge
uniform vec3 kg1 = vec3(0.0);
uniform vec3 kg2 = vec3(0.0);
uniform float kga = 0.0;

varying vec4 vcol;
void vertex() { vcol = COLOR; }

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (silhouette.a > 0.0) {
		COLOR = vec4(silhouette.rgb, c.a * silhouette.a) * vcol;
	} else {
		vec3 o = c.rgb;
		int g = int(floor(texture(gmap, UV).r * 255.0 / 20.0 + 0.5));
		if (g > 0 && g < 11 && has[g] > 0.5 && rl[g] > 0.0) {
			vec3 t = tgt[g];
			float k = dot(o * 255.0, vec3(0.3, 0.59, 0.11)) / rl[g];
			if (k <= 1.0) { o = t * k; } else { float q = min(1.0, (k - 1.0) * 0.7); o = t + (vec3(1.0) - t) * q; }
			if (g == 3 && pat > 0) {
				vec2 p = floor(UV * tsize);
				float fx = mod(p.x, fw);
				float y = p.y;
				if (pat == 1) {
					float row = mod(y, 7.0);
					if (row < 0.5) { o *= 0.55; }
					else if (abs(row - 3.0) < 0.5 && mod(fx + mod(floor(y / 7.0), 2.0) * 4.0, 8.0) < 2.0) { o = lace; }
				} else {
					float d1 = mod(fx + y, 12.0);
					float d2 = mod(fx - y + 1200.0, 12.0);
					if (d1 < 0.5 || d2 < 0.5) { o = o * 0.6 + vec3(201.0, 154.0, 46.0) / 255.0 * 0.4; }
				}
			}
		}
		if (kga > 0.0 && c.a > 0.05) {
			// light from behind and above: brightest where the figure's edge faces it
			vec2 px = TEXTURE_PIXEL_SIZE * 5.0;
			float e = 0.0;
			e = max(e, c.a - texture(TEXTURE, UV + vec2(-px.x, -px.y * 0.6)).a);
			e = max(e, c.a - texture(TEXTURE, UV + vec2(-px.x * 1.5, 0.0)).a);
			e = max(e, c.a - texture(TEXTURE, UV + vec2(0.0, -px.y)).a);
			e = max(e, (c.a - texture(TEXTURE, UV + vec2(px.x, 0.0)).a) * 0.5);
			vec3 kc = mix(kg1, kg2, smoothstep(0.25, 0.85, UV.y + 0.12 * sin(TIME * 0.6)));
			float k = kga * (0.78 + 0.22 * sin(TIME * 1.4));
			o += kc * e * k * 1.3;
			o = mix(o, o * 0.7 + kc * 0.45, k * 0.22);
		}
		COLOR = vec4(o, c.a) * vcol;
	}
}
