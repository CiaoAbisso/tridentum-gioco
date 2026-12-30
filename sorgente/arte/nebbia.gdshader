shader_type canvas_item;
// La nebbia di guerra arriva come numeri: 0 mai visto, 1 già visto, 2 visibile adesso.
void fragment() {
	float v = texture(TEXTURE, UV).r * 255.0;
	COLOR = vec4(0.0, 0.0, 0.0, v < 1.0 ? mix(1.0, 0.5, v) : mix(0.5, 0.0, v - 1.0));
}
