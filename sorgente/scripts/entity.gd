class_name Entity
extends Node2D
## Base comune per unità, edifici e risorse.

## Numero progressivo proprio del gioco: identico su ogni computer, a differenza di get_instance_id().
var sid := 0
var faction := -1
var hp := 1.0
var max_hp := 1.0
var dead := false
var type_id := ""
var selected := false


func _init() -> void:
	Game.next_sid += 1
	sid = Game.next_sid


func edge_distance(p: Vector2) -> float:
	return p.distance_to(position)


func take_damage(amount: float, _attacker) -> void:
	if dead:
		return
	hp -= amount
	if hp <= 0.0:
		die()


func die() -> void:
	if dead:
		return
	dead = true
	Game.inst.on_entity_died(self)
	queue_free()


func draw_hp_bar(y: float, w: float) -> void:
	var f := clampf(hp / max_hp, 0.0, 1.0)
	var col := Color(0.3, 0.85, 0.3)
	if f < 0.6:
		col = Color(0.95, 0.8, 0.2)
	if f < 0.3:
		col = Color(0.9, 0.25, 0.2)
	draw_rect(Rect2(-w * 0.5 - 1, y - 1, w + 2, 5), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(-w * 0.5, y, w * f, 3), col)
