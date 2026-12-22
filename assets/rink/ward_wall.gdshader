shader_type spatial;
// The magic walls over the glass (#484; scripts/view/ward_wall.gd has what it shows and why). One strip on the boards'
// outline from the top of the glass up: rows of runes in a grid of cells, all of them unlit but
//   - the lowest row, faint, always;
//   - round each hit, a ring of them lighting up as it spreads from the spot;
//   - near a puck that is up there and close to the wall, a few, faintly.
// It only ever adds light (blend_add): nothing behind it gets darker. tools/rink/ward_shot.py has the same sums for the
// pictures: change them together.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D runes : filter_linear_mipmap_anisotropic, repeat_disable;   // r the strokes, g the glow round them
uniform vec3 tint : source_color = vec3(0.4, 0.75, 1.0);
uniform vec3 hot : source_color = vec3(0.9, 0.97, 1.0);
uniform float base = 3.4;        // the top of the glass
uniform float cell = 0.45;       // a rune's cell, m tall ...
uniform float cells = 394.0;     // ... and how many go round the rink
uniform float around = 177.0;    // m round the rink
uniform float gaps = 0.2;        // the share of cells above the lowest row with no rune
uniform float rest = 0.3;        // how bright the lowest row is
uniform mat4 hit_at = mat4(0.0);   // a hit a column: where (xyz), how far its ring gets (w, m; 0 none)
uniform mat4 hit_how = mat4(0.0);  // ... its age (x, 0..1), its strength (y)
uniform vec4 puck = vec4(0.0, -9.0, 0.0, 0.0);   // the puck as drawn, and how much the wall by it glows (w)

varying vec3 wp;
varying vec3 wn;

const float GLOW_R = 1.7;        // m: the runes that glow near a puck
const float SEEN_FROM_BEHIND = 0.3;   // what is left of the side between the camera and the ice

void vertex() {
	// UV.y 1 is the strip's top edge: just over the lowest row, and up past a hit or the puck only beside them (so an
	// idle wall fills next to no pixels).
	float top = base + cell;
	for (int i = 0; i < 4; i++) {
		float r = hit_at[i].w;
		if (r > 0.0 && distance(VERTEX.xz, hit_at[i].xz) < r + 2.6) {
			top = max(top, hit_at[i].y + r + cell);
		}
	}
	if (puck.w > 0.0 && distance(VERTEX.xz, puck.xz) < GLOW_R + 5.0) {
		top = max(top, puck.y + GLOW_R + cell);
	}
	VERTEX.y = mix(base, top, UV.y);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float w = around / cells;
	vec2 g = vec2(UV.x / w, (wp.y - base) / cell);
	vec2 dx = dFdx(g);
	vec2 dy = dFdy(g);
	g.x += 0.5 * mod(floor(g.y), 2.0);   // every other row half a cell along, as stones are laid
	vec2 id = floor(g);
	vec2 f = g - id;
	float low = 1.0 - step(0.5, id.y);
	float h = hash(id + 7.0);
	float gl = floor(hash(id + 71.0) * 16.0);
	vec2 tile = vec2(8.0, 2.0);
	vec2 uv = (vec2(mod(gl, 8.0), floor(gl / 8.0)) + vec2(f.x, 1.0 - f.y)) / tile;
	vec2 ink = textureGrad(runes, uv, dx / tile, dy / tile).rg;
	ink *= max(low, step(gaps, h)) * (0.75 + 0.25 * hash(id + 19.0));
	// the middle of this rune's cell: a rune lights up whole
	vec3 n = normalize(wn);
	vec3 mid = wp + vec3(-n.z, 0.0, n.x) * ((0.5 - f.x) * w) + vec3(0.0, (0.5 - f.y) * cell, 0.0);

	// the lowest row, a slow shimmer going round
	float lit = low * rest * (0.7 + 0.3 * sin(UV.x / around * 6.2831853 * 9.0 - TIME * 0.7));
	float ring = 0.0;
	for (int i = 0; i < 4; i++) {
		float r = hit_at[i].w;
		if (r <= 0.0) {
			continue;
		}
		float a = hit_how[i].x;
		float k = hit_how[i].y * (1.0 - a) * (1.0 - a * a);
		float front = r * (1.0 - (1.0 - a) * (1.0 - a)) + 0.15;
		float d = distance(mid, hit_at[i].xyz);
		float dp = distance(wp, hit_at[i].xyz);
		lit += k * 2.6 * (1.0 - smoothstep(front - 0.15, front + 0.2, d)) * exp(-max(front - d, 0.0) * 1.1) * (1.0 - smoothstep(r * 0.5, r + 0.4, d));
		ring += k * (0.5 * exp(-pow((dp - front) / 0.05, 2.0)) + 1.2 * exp(-dp * dp * 9.0) * max(1.0 - a * 3.5, 0.0));
	}
	if (puck.w > 0.0) {
		float d = distance(mid, puck.xyz);
		lit += puck.w * 0.55 * (1.0 - smoothstep(0.2, GLOW_R, d));
	}
	float amount = lit * (ink.r + 0.35 * ink.g) + ring;

	// from outside it is the side between the camera and the ice: faint; right by the camera: gone; and the puck
	// itself is never covered
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 to = wp - cam;
	float k = mix(1.0, SEEN_FROM_BEHIND, smoothstep(-0.2, 0.5, dot(-to.xz, n.xz)));
	k *= smoothstep(1.2, 4.0, length(to));
	vec3 pd = puck.xyz - cam;
	if (dot(pd, pd) > dot(to, to)) {
		k *= smoothstep(0.12, 0.45, length(cross(to, normalize(pd))));
	}
	ALBEDO = mix(tint, hot, clamp((lit * ink.r + ring) * 0.55 - 0.15, 0.0, 1.0)) * amount * k;
}
