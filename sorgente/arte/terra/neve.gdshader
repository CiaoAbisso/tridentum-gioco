shader_type canvas_item;
// Il dipinto innevato: entra a macchie man mano che la neve attacca.
uniform sampler2D rumore : filter_linear, repeat_enable;
uniform float quanta_neve = 0.0;
varying vec2 v;
void vertex() { v = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	float n = texture(rumore, v / 256.0).r * 0.35 + texture(rumore, v / 1024.0 + 0.3).g * 0.65;
	COLOR = vec4(texture(TEXTURE, UV).rgb, smoothstep(n - 0.06, n + 0.06, quanta_neve * 1.12 - 0.06));
}
