shader_type canvas_item;
// Il dipinto, con un filo di movimento dove c'è acqua (riconosciuta dal colore: niente altro è così azzurro).
uniform sampler2D rumore : filter_linear, repeat_enable;
uniform float quanta_neve = 0.0;
uniform float autunno = 0.0;  // i prati ingialliscono, il resto no
varying vec2 v;
void vertex() { v = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float a = smoothstep(0.05, 0.12, c.b - c.r) * smoothstep(0.3, 0.42, c.b) * (1.0 - quanta_neve);
	if (a > 0.0) {
		float o = texture(rumore, vec2(v.x / 420.0 + TIME * 0.012, v.y / 110.0 - TIME * 0.02)).r * 0.6 + texture(rumore, vec2(v.x / 230.0 - TIME * 0.017, v.y / 60.0)).g * 0.4;
		c = mix(c, vec3(0.80, 0.86, 0.82), a * smoothstep(0.60, 0.64, o) * 0.38);
		c *= 1.0 - a * smoothstep(0.42, 0.36, o) * 0.10;
	}
	float erba = smoothstep(0.925, 0.955, c.g / max(c.r, 0.01)) * smoothstep(0.04, 0.10, c.g - c.b) * autunno;
	c = mix(c, c * 0.45 + vec3(dot(c, vec3(0.3333))) * vec3(1.30, 1.0, 0.50) * 0.58, erba);
	COLOR = vec4(c, 1.0);
}
