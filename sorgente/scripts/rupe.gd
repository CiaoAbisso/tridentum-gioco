class_name Rupe
extends Node2D
## Roccia di montagna: solo aspetto, le regole restano sulla griglia.

var cell := Vector2i.ZERO
var modello := "rupe0"
var scala := 1.0


func _draw() -> void:
	draw_set_transform_matrix(Arte.INV.scaled_local(Vector2(scala, scala)))
	var coda := "_n" if Game.inst.neve else ""
	Arte.disegna(self, modello + coda, modello)
