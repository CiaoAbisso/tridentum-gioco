class_name Arte
extends RefCounted
## Tutta la grafica passa da qui: vista isometrica, immagini di unità, edifici, alberi e rupi.
## Le regole del gioco restano su una griglia quadrata: cambia solo il modo di disegnarla.

## Da coordinate di gioco a coordinate di schermo (rombi 2:1) e ritorno.
const ISO := Transform2D(Vector2(1.0, 0.5), Vector2(-1.0, 0.5), Vector2.ZERO)
const INV := Transform2D(Vector2(0.5, -0.5), Vector2(1.0, 1.0), Vector2.ZERO)

static var _tex := {}
static var _img := {}
static var _punti := {}
static var _ce := {}


static func iso(p: Vector2) -> Vector2:
	return ISO * p


static func punti(nome: String) -> Array:
	if _punti.is_empty():
		for f in ["edifici", "insediamenti", "figure", "ere"]:
			if FileAccess.file_exists("res://arte/%s.json" % f):
				_punti.merge(JSON.parse_string(FileAccess.get_file_as_string("res://arte/%s.json" % f)), true)
	return _punti[nome]


## Misure del foglio di un'unità: ogni popolo ha i suoi vestiti e quindi il suo foglio.
## Neutrali e unità di un popolo solo usano il foglio comune.
static func punti_figura(tipo: String, popolo: int) -> Array:
	var comune := punti(tipo)
	return _punti.get("%s_%d" % [tipo, popolo], comune)


## Il file del foglio: quello del popolo; se non c'è, quello unico; se no quello di un altro popolo.
static var _fogli := {}
static func foglio(prefisso: String, tipo: String, popolo: int) -> String:
	var k := "%s%s_%d" % [prefisso, tipo, popolo]
	if not _fogli.has(k):
		_fogli[k] = k
		if not esiste(k):
			for n in [prefisso + tipo] + range(5).map(func(q): return "%s%s_%d" % [prefisso, tipo, q]):
				if esiste(n):
					_fogli[k] = n
					break
	return _fogli[k]


static func esiste(nome: String) -> bool:
	if not _ce.has(nome):
		_ce[nome] = ResourceLoader.exists("res://arte/%s.png" % nome)
	return _ce[nome]


static func tex(nome: String) -> Texture2D:
	if not _tex.has(nome):
		_tex[nome] = load("res://arte/%s.png" % nome)
	return _tex[nome]


## Vero se il punto (relativo al centro dell'oggetto, in pixel di schermo) cade sul disegno.
## quota: quanta parte si vede dal basso, per i cantieri.
static func tocca(nome: String, modello: String, p: Vector2, quota := 1.0) -> bool:
	var a := punti(modello)
	var q := Vector2i((p + Vector2(a[0], a[1])).floor())
	if not Rect2i(Vector2i.ZERO, tex(nome).get_size()).has_point(q) or q.y < tex(nome).get_height() * (1.0 - quota):
		return false
	return immagine(nome).get_pixelv(q).a > 0.5


static var _contorno: ShaderMaterial
static func contorno() -> ShaderMaterial:
	if _contorno == null:
		_contorno = ShaderMaterial.new()
		_contorno.shader = load("res://arte/contorno.gdshader")
	return _contorno


static func immagine(nome: String) -> Image:
	if not _img.has(nome):
		_img[nome] = tex(nome).get_image()
	return _img[nome]


## Come tocca(), per il fotogramma di un'unità: stessi argomenti di fotogramma().
static func tocca_fotogramma(tipo: String, fazione: int, col: int, dir: int, prefisso: String, p: Vector2) -> bool:
	var a := punti_figura(tipo, fazione)
	var q: Array = a[5][dir * int(a[5].size() / 8.0) + col]
	var k := Vector2i(((p + Vector2(a[2], a[3])) * a[4] - Vector2(q[4], q[5])).floor())
	if not Rect2i(0, 0, int(q[2]), int(q[3])).has_point(k):
		return false
	return immagine(foglio(prefisso, tipo, fazione)).get_pixelv(k + Vector2i(int(q[0]), int(q[1]))).a > 0.5


static func scarto(p: Vector2) -> Vector2:
	var s := iso(p)
	return s.round() - s


## Disegna un'immagine intera sull'oggetto. L'oggetto deve stare nel nodo isometrico.
static func disegna(n: Node2D, nome: String, modello: String, colore := Color.WHITE, spostato := Vector2.ZERO) -> void:
	var a := punti(modello)
	n.draw_texture(tex(nome), Vector2(-a[0], -a[1]).round() + scarto(n.position) + spostato, colore)


## Disegna un fotogramma di un'unità. Righe = 8 direzioni, colonne = fotogrammi.
static func fotogramma(n: Node2D, tipo: String, fazione: int, col: int, dir: int, colore := Color.WHITE, prefisso := "u_") -> void:
	var a := punti_figura(tipo, fazione)
	# pixel art: puntini netti, senza sfumare; ogni fotogramma è ritagliato e torna al suo posto
	var q: Array = a[5][dir * int(a[5].size() / 8.0) + col]
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw_texture_rect_region(tex(foglio(prefisso, tipo, fazione)),
		Rect2(Vector2(q[4], q[5]) / a[4] - Vector2(a[2], a[3]), Vector2(q[2], q[3]) / a[4]), Rect2(q[0], q[1], q[2], q[3]), colore)


## Piccolo segno sopra la testa di un'unità o sopra un tetto.
static func segno(n: Node2D, nome: String, p: Vector2) -> void:
	var t := tex(nome)
	n.draw_texture(t, (p - t.get_size() * 0.5).round() + (Vector2.ZERO if n is Unit else scarto(n.position)))


## Edificio in fiamme: otto fotogrammi in fila, tanti fuochi quanto è grande.
static func fiamme(n: Node2D, lato: int) -> void:
	for i in lato + 1:
		var nome := "fiamme" if i == 1 else "fiamme_piccole"
		var t := tex(nome)
		var a := punti(nome)
		var s := Vector2(t.get_width() / 8.0, t.get_height())
		var col := (int(Game.inst.game_time * 10.0) + i * 3) % 8
		var p := Vector2((i - lato * 0.5) * 26.0, -14.0 * lato + 10.0 * (i % 3))
		n.draw_texture_rect_region(t, Rect2(p - Vector2(a[0], a[1]), s), Rect2(col * s.x, 0, s.x, s.y))


static func direzione(v: Vector2) -> int:
	return posmod(roundi(v.angle() / (PI / 4.0)), 8)

const FETTA := 32


## Disegna un oggetto lungo a fette verticali, così chi passa davanti o dietro si vede nel modo giusto.
## cosa() restituisce [nome dell'immagine, quota visibile dal basso] e, se serve, [immagine da sovrapporre, suo angolo].
static func fette(n: Node2D, modello: String, lati: Vector2i, cosa: Callable) -> void:
	n.y_sort_enabled = true
	var a := punti(modello)
	var largo := tex(cosa.call()[0]).get_width()
	var m := Vector2(lati) * Data.TILE * 0.5
	for x in range(0, largo, FETTA):
		var s := clampf(x + FETTA * 0.5 - a[0], 1.0 - m.x - m.y, m.x + m.y - 1.0)
		var gx := (maxf(-m.x, s - m.y) + minf(m.x, s + m.y)) * 0.5
		var f := Node2D.new()
		f.position = Vector2(gx, gx - s)
		f.draw.connect(_disegna_fetta.bind(n, f, x, modello, cosa))
		n.add_child(f)


static func _disegna_fetta(n: Node2D, f: Node2D, x: int, modello: String, cosa: Callable) -> void:
	var a := punti(modello)
	var c: Array = cosa.call()
	var t := tex(c[0])
	var y: float = roundf(t.get_height() * (1.0 - c[1]))
	var r := Rect2(x, y, mini(FETTA, t.get_width() - x), t.get_height() - y)
	if r.size.y <= 0.0:
		return
	var p := Vector2(-a[0], -a[1]).round() + scarto(n.position) + r.position - iso(f.position)
	f.draw_set_transform_matrix(INV)
	f.draw_texture_rect_region(t, Rect2(p, r.size), r)
	if c.size() > 2:  # anche la toppa va tagliata a fette
		var sopra := tex(c[2])
		var q := Rect2(c[3], sopra.get_size()).intersection(r)
		if q.size.x > 0.0 and q.size.y > 0.0:
			f.draw_texture_rect_region(sopra, Rect2(p + q.position - r.position, q.size), Rect2(q.position - c[3], q.size))
