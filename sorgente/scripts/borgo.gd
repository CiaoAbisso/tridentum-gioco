class_name Borgo
extends Luogo
## Un piccolo borgo: tre o quattro case attorno a una piazza, con qualche miliziano. Si sconfiggono, si resta lì coi soldati
## e il borgo passa di mano: chi lo tiene riceve cibo o argento finché non glielo tolgono. Non si distrugge e non addestra nessuno.
## Ha le stesse regole di conquista di un luogo storico, ma la porta non c'è: le vie sono aperte.

## Le piante, sette caselle per sette: [disegno, x, y, larghezza, altezza]. "?" diventa lo stile del posto.
const PIANTE := [
	[["pieve_2x2_0", 1, 0, 2, 2], ["casa_2x1_?0", 4, 1, 2, 1], ["casa_1x2_?1", 0, 3, 1, 2], ["casa_2x2_?2", 4, 4, 2, 2]],
	[["casa_2x2_?1", 0, 1, 2, 2], ["pieve_1x2_1", 5, 0, 1, 2], ["casa_2x1_?2", 1, 5, 2, 1], ["casa_1x1_?0", 5, 4, 1, 1]],
	[["casa_1x2_?2", 1, 0, 1, 2], ["casa_2x1_?1", 4, 0, 2, 1], ["pieve_2x1_0", 0, 5, 2, 1], ["casa_2x2_?0", 5, 4, 2, 2]],
	[["pieve_2x2_1", 4, 0, 2, 2], ["casa_2x2_?0", 0, 1, 2, 2], ["casa_1x1_?2", 1, 5, 1, 1], ["casa_1x2_?1", 5, 4, 1, 2]],
]
const LATO := 7

var rendita := "cibo"
var case_mie: Array = []


func setup_borgo(nome: String, a: Vector2i, cosa: String, quale: int, montano: bool) -> void:
	var g := Game.inst
	type_id = "borgo"
	rendita = cosa
	d = {"name": nome, "desc": "Un piccolo borgo che paga in %s chi lo protegge." % ("viveri" if cosa == "cibo" else "argento"), "size": LATO,
		"lati": Vector2i(LATO, LATO), "trains": [], "stars": 1, "income": {cosa: Data.BORGO_RENDITA[cosa]}}
	lati = d["lati"]
	size = 3
	angolo = a
	cell = a
	faction = Data.NEUTRALI
	built = true
	progress = 1.0
	position = (Vector2(a) + Vector2(lati) * 0.5) * Data.TILE
	for p in PIANTE[quale % PIANTE.size()]:
		var e := Casa.new()
		e.disegno = String(p[0]).replace("?", "m" if montano else "b")
		e.angolo = a + Vector2i(p[1], p[2])
		e.lati = Vector2i(p[3], p[4])
		e.position = (Vector2(e.angolo) + Vector2(e.lati) * 0.5) * Data.TILE
		case_mie.append(e)
		g.case.append(e)
		for y in e.lati.y:
			for x in e.lati.x:
				var c := e.angolo + Vector2i(x, y)
				g.occ[c.y * Game.W + c.x] = self
				g.set_solid(c, true)
	for y in LATO:
		for x in LATO:
			g.borgo[(a.y + y) * Game.W + a.x + x] = 1


func modello() -> String:
	return "casa"


func sprite_name() -> String:
	return "casa_%d" % Data.popoli[faction]


## Le caselle occupate dalle case: vie e piazza si attraversano.
func cells() -> Array:
	var out: Array = []
	for e in case_mie:
		for y in e.lati.y:
			for x in e.lati.x:
				out.append(e.angolo + Vector2i(x, y))
	return out


## Un borgo non ha porta: le vie sono sempre aperte.
func porta_aperta() -> bool:
	return true


func soldati_per_prenderlo() -> int:
	return Data.BORGO_SOLDATI


func tempo_per_prenderlo() -> float:
	return Data.BORGO_TEMPO


func frecce() -> int:
	return 0


func difesa() -> Dictionary:
	return Data.BORGO_DIFESA


func take_damage(_amount: float, _attacker) -> void:
	pass


## Lo stendardo in piazza dice di chi è.
func _draw() -> void:
	draw_set_transform_matrix(Arte.INV)
	var col: Color = Data.fazione(faction)["color"]
	draw_line(Vector2(0, 0), Vector2(0, -58), Color(0.23, 0.15, 0.12), 3.0)
	draw_circle(Vector2(0, -59), 3.0, Color(0.85, 0.66, 0.27))
	var drappo := PackedVector2Array([Vector2(1, -56), Vector2(27, -53), Vector2(20, -43), Vector2(27, -33), Vector2(1, -31)])
	draw_colored_polygon(drappo, col)
	drappo.append(drappo[0])
	draw_polyline(drappo, Color(0.23, 0.15, 0.12), 1.5)


## Una casa del borgo: solo aspetto. Niente sid, quindi non entra nei salvataggi: rinasce dalla mappa.
class Casa extends Node2D:
	var disegno := ""
	var angolo := Vector2i.ZERO
	var lati := Vector2i.ONE
	var moving := false

	func _draw() -> void:
		draw_set_transform_matrix(Arte.INV)
		Arte.disegna(self, disegno + ("_n" if Game.inst.neve else ""), disegno)
