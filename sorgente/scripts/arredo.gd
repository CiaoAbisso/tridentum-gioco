class_name Arredo
extends Node2D
## Un oggetto solo da vedere, lasciato da un evento per qualche tempo: tavolo del processo, barricata, braciere.

var nome := ""
var resta := 0.0
var moving := false


static func metti(n: String, p: Vector2, secondi: float) -> void:
	var g := Game.inst
	if g.headless:
		return
	var a := Arredo.new()
	a.nome = n
	a.position = p
	a.resta = secondi
	g.entities.add_child(a)


func _process(delta: float) -> void:
	if Game.inst.paused:
		return
	visible = Game.inst.fog.is_visible_pos(position)
	resta -= delta
	if resta <= 0.0:
		queue_free()


func _draw() -> void:
	draw_set_transform_matrix(Arte.INV)
	Arte.disegna(self, nome + ("_n" if Game.inst.neve else ""), nome)
