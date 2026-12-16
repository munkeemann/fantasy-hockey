shader_type canvas_item;
// The compendium's figure (#286) as if drawn on the page: its colours worn toward sepia, an ink line round it and along
// its edges, pen hatching in its shadows, and faded out where the picture ends. tools/ui_shot.py does the same.

uniform vec3 ink = vec3(0.17, 0.09, 0.05);
uniform vec3 paper = vec3(1.0, 0.94, 0.82);
uniform float line = 1.6;      // the ink line's width, pixels of the picture
uniform float hatch = 5.0;     // pixels between two pen strokes
uniform float strength = 1.0;  // the page turning: 0 nothing there yet

float lum(vec4 c) {
	return dot(c.rgb, vec3(0.3, 0.59, 0.11));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * line;
	vec4 c = texture(TEXTURE, UV);
	vec4 l = texture(TEXTURE, UV - vec2(px.x, 0.0));
	vec4 r = texture(TEXTURE, UV + vec2(px.x, 0.0));
	vec4 u = texture(TEXTURE, UV - vec2(0.0, px.y));
	vec4 d = texture(TEXTURE, UV + vec2(0.0, px.y));
	float outer = max(max(l.a, r.a), max(u.a, d.a));
	vec3 rgb = c.rgb / max(c.a, 0.001);
	float y = dot(rgb, vec3(0.3, 0.59, 0.11));
	vec3 col = mix(vec3(y) * vec3(1.08, 0.94, 0.74), rgb, 0.72) * paper;
	float stroke = smoothstep(0.35, 0.65, abs(fract((UV.x / TEXTURE_PIXEL_SIZE.x + UV.y / TEXTURE_PIXEL_SIZE.y) / hatch) - 0.5) * 2.0);
	col = mix(col, ink, stroke * smoothstep(0.34, 0.10, y) * 0.45);
	float edge = length(vec2(lum(l) - lum(r), lum(u) - lum(d)));
	col = mix(col, ink, smoothstep(0.14, 0.40, edge) * 0.55 * c.a);
	float a = max(c.a, outer * 0.9);
	col = mix(ink, col, c.a);
	vec2 rim = min(UV, 1.0 - UV) / TEXTURE_PIXEL_SIZE;
	a *= smoothstep(0.0, 14.0, min(rim.x, rim.y));
	COLOR = vec4(col, a * strength);
}
