class_name Paesaggio
extends Entity
## Un posto naturale riconoscibile, senza padrone: le piramidi di Segonzano o le marocche di Dro.

var angolo := Vector2i.ZERO
var lati := Vector2i(3, 3)
var d: Dictionary = {}


func setup(id: String, a: Vector2i) -> void:
	type_id = id
	d = Data.PAESAGGI[id]
	lati = d["lati"]
	angolo = a
	position = (Vector2(a) + Vector2(lati) * 0.5) * Data.TILE


## Le marocche sono terreno: di loro qui resta solo il nome.
func solido() -> bool:
	return not d.has("massi")


func edge_distance(p: Vector2) -> float:
	return Data.dist_point_rect(p, Rect2(Vector2(angolo) * Data.TILE, Vector2(lati) * Data.TILE))


func _draw() -> void:
	if solido():
		draw_set_transform_matrix(Arte.INV)
		Arte.disegna(self, type_id + ("_n" if Game.inst.neve else ""), type_id)
