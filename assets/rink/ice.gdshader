// The ice's looks (#185): one shader, three settings in RinkView.ICE_LOOKS (polished arena ice, worn game ice, a
// frozen lake). Steam Deck friendly: five texture reads, no screen-space effects. The markings (ice_marks.png) are
// painted over everything except the reflection, so lines, circles and the crest stay crisp in every look.
// tools/rink/ice_bake.py is this file's twin for the background-Blender pictures: change one, change the other.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

uniform sampler2D marks_tex : source_color, filter_linear_mipmap_anisotropic;               // the markings (alpha)
uniform sampler2D layers_tex : filter_linear_mipmap_anisotropic, repeat_enable;           // R scratches G cracks B bubbles A cloud
uniform sampler2D snow_tex : filter_linear;                                               // where snow builds up
uniform vec3 ice_col : source_color = vec3(0.93, 0.96, 0.99);
uniform vec3 cloud_col : source_color = vec3(0.86, 0.9, 0.95);
uniform float layer_m = 7.0;          // metres a tile of ice_layers covers (cracks, bubbles, cloud)
uniform float scratch_m = 3.0;        // ... and for the scratches (a second, finer copy at 0.43 of it)
uniform float scratch_amt = 0.2;
uniform float scratch_patch = 0.0;    // 0: scratches even everywhere; 1: in patches (by the cloud), so they read from afar
uniform vec3 scratch_col : source_color = vec3(0.8, 0.84, 0.88);
uniform float snow_amt = 0.0;
uniform vec3 snow_col : source_color = vec3(0.97, 0.98, 1.0);
uniform float depth_amt = 0.0;        // 0: white ice; 1: the lake's deep water under a clear layer
uniform float depth_m = 0.25;         // how far under the surface the cracks seem (parallax, no extra geometry)
uniform vec3 deep_col : source_color = vec3(0.02, 0.16, 0.2);
uniform vec3 deep_light : source_color = vec3(0.1, 0.36, 0.4);
uniform float crack_amt = 0.0;
uniform float bubble_amt = 0.0;
uniform float marks_amt = 1.0;
uniform float pool_amt = 1.0;         // how much of the light pool shows: little on dark ice, or the puck is lost at the boards
uniform float rough = 0.2;
uniform float scratch_rough = 0.2;    // scratches and snow roughen the ice ...
uniform float snow_rough = 0.6;
uniform float coat = 0.0;             // ... and dull the clear coat
uniform float coat_rough = 0.05;
uniform float spec = 0.5;
uniform float refl_amt = 0.0;         // the faked reflection of the boards (a ray against the rink's box)
uniform vec4 rink = vec4(14.625, 33.75, 1.1, 0.28);   // HALF_W, HALF_L, BOARD_H, KICK_H
uniform vec3 board_col : source_color = vec3(0.3, 0.2, 0.12);
uniform vec3 cap_col : source_color = vec3(0.12, 0.1, 0.09);
uniform vec3 stands_col : source_color = vec3(0.3, 0.22, 0.3);   // above the boards: the glass, the crowd, the stands
uniform float stands_amt = 0.0;
uniform vec3 kick0 : source_color = vec3(0.18, 0.5, 0.9);
uniform vec3 kick1 : source_color = vec3(0.9, 0.4, 0.09);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w = wpos.xz;
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	vec4 L = texture(layers_tex, w / layer_m);
	float scr = max(texture(layers_tex, w / scratch_m).r, texture(layers_tex, w / (scratch_m * 0.43) + vec2(0.37, 0.71)).r * 0.7);
	vec3 col = mix(ice_col, cloud_col, L.a);
	// The lake: what lies under the clear layer, seen along the eye ray (refraction folded into the 0.75).
	vec2 dive = -V.xz / max(V.y, 0.2) * depth_m * 0.75;
	if (depth_amt > 0.0) {
		float crack = texture(layers_tex, (w + dive) / layer_m).g;
		float bub = texture(layers_tex, (w + dive * 0.5) / (layer_m * 0.5)).b;
		float shade = texture(layers_tex, (w + dive * 2.0) / (layer_m * 2.3)).a;
		vec3 deep = mix(deep_col, deep_light, shade);
		deep = mix(deep, vec3(0.8, 0.95, 1.0), clamp(crack * crack_amt, 0.0, 1.0));
		deep = mix(deep, vec3(0.92, 0.98, 1.0), clamp(bub * bubble_amt, 0.0, 1.0));
		col = mix(col, deep, depth_amt);
	}
	float sk = scratch_amt * mix(1.0, 0.2 + 1.6 * L.a, scratch_patch);
	col = mix(col, scratch_col, clamp(scr * sk, 0.0, 1.0));
	float sn = smoothstep(0.2, 0.75, texture(snow_tex, UV).r + (L.a - 0.5) * 0.6) * snow_amt;
	col = mix(col, snow_col, sn);
	vec4 mk = texture(marks_tex, UV);
	col = mix(col, mk.rgb, mk.a * marks_amt);
	if (refl_amt > 0.0) {
		vec3 R = vec3(-V.x, V.y, -V.z);
		float tx = (rink.x - sign(R.x) * wpos.x) / max(abs(R.x), 1e-4);
		float tz = (rink.y - sign(R.z) * wpos.z) / max(abs(R.z), 1e-4);
		float t = min(tx, tz);
		float h = R.y * t;
		vec3 rc = h < rink.w ? (wpos.z + R.z * t < 0.0 ? kick0 : kick1) : board_col;
		rc = mix(rc, cap_col, smoothstep(rink.z - 0.12, rink.z - 0.08, h));
		float soft = 0.04 + t * (0.01 + rough * 0.1);
		float on = 1.0 - smoothstep(rink.z - soft, rink.z + soft, h);
		float fres = 0.04 + 0.96 * pow(1.0 - clamp(V.y, 0.0, 1.0), 5.0);
		float k = refl_amt * mix(0.3, 1.0, fres) * (1.0 - sn);
		if (stands_amt > 0.0) {      // the stands above the boards: a mottled, darker band, fading by 8 m up
			vec2 hit = wpos.xz + R.xz * t;
			float mott = texture(layers_tex, vec2(hit.x + hit.y, h) / 2.5).a;
			vec3 sc = stands_col * (0.5 + mott);
			col = mix(col, sc, k * stands_amt * (1.0 - on) * (1.0 - smoothstep(3.0, 8.0, h)));
		}
		col = mix(col, rc, k * on);
	}
	ALBEDO = col * mix(vec3(1.0), COLOR.rgb, pool_amt);      // the light pool (RinkView._pool): bright middle, dusk at the boards, warm by the fires
	ROUGHNESS = clamp(rough + scr * scratch_rough * sk + sn * snow_rough, 0.0, 1.0);
	SPECULAR = spec;
	CLEARCOAT = coat * (1.0 - sn);
	CLEARCOAT_ROUGHNESS = clamp(coat_rough + scr * sk * 0.3, 0.0, 1.0);
}
