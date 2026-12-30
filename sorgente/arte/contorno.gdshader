shader_type canvas_item;
render_mode unshaded;
// Disegna solo il bordo di un'immagine: segue la sagoma, puntino per puntino. Le ombre (semitrasparenti) non contano.
const float SOGLIA = 0.75;

varying vec4 tinta;  // il colore chiesto da chi disegna: bianco, verde, rosso

void vertex() {
	tinta = COLOR;
}

float pieno(sampler2D t, vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;
	}
	return step(SOGLIA, textureLod(t, uv, 0.0).a);
}

void fragment() {
	float qui = pieno(TEXTURE, UV);
	float vicino = 0.0;
	float largo = 0.0;
	for (int y = -3; y <= 3; y++) {
		for (int x = -3; x <= 3; x++) {
			float p = pieno(TEXTURE, UV + vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE);
			largo = max(largo, p);
			if (abs(x) <= 2 && abs(y) <= 2) {
				vicino = max(vicino, p);
			}
		}
	}
	// bianco attorno alla figura, con un filo scuro fuori che lo stacca dallo sfondo
	COLOR = vec4(mix(vec3(0.08, 0.06, 0.04), tinta.rgb, vicino), tinta.a * (1.0 - qui) * max(vicino, largo * 0.7));
}
