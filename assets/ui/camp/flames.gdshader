shader_type canvas_item;
// The campfire's flames (#313): one painted fire, swaying and licking up, more the higher.
uniform float phase = 0.0;

void fragment() {
	float t = TIME + phase;
	float h = 1.0 - UV.y;
	vec2 uv = UV;
	uv.x += (sin(t * 5.3 + UV.y * 8.0) * 0.6 + sin(t * 9.1 + UV.y * 15.0) * 0.4) * 0.07 * h;
	uv.y = 1.0 - h / (0.92 + 0.07 * sin(t * 6.7) + 0.05 * sin(t * 11.9 + UV.x * 7.0));
	COLOR = uv.y < 0.0 ? vec4(0.0) : texture(TEXTURE, uv) * COLOR;
}
