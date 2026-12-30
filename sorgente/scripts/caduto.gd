class_name Caduto
extends Node2D
## Chi cade in battaglia: si accascia, resta a terra qualche secondo e svanisce. Solo da vedere.

const PASSI := 8.0  # fotogrammi al secondo
const A_TERRA := 6.0

var nome := ""
var popolo := 0
var dir := 0
var t := 0.0
var moving := false


## Vero se per questa unità c'è il disegno della caduta.
static func metti(u: Unit) -> bool:
	var g := Game.inst
	var n := "morte_" + ("sci_" + u.type_id if u.on_skis() else u.aspetto())
	var q: int = u._aspetto_popolo()
	if g.headless or not Arte.esiste(Arte.foglio("", n, q)):
		return false
	var c := Caduto.new()
	c.nome = n
	c.material = Unit.chiaro()
	c.popolo = q
	c.dir = Arte.direzione(u.guarda)
	c.position = u.position
	c.visible = g.fog.is_visible_pos(u.position)
	g.entities.add_child(c)
	c.reset_physics_interpolation()
	return true


func _process(delta: float) -> void:
	if Game.inst.paused:
		return
	var prima := int(t * PASSI)
	t += delta
	visible = Game.inst.fog.is_visible_pos(position)
	modulate.a = clampf((A_TERRA - t) / 1.5, 0.0, 1.0)
	if t >= A_TERRA:
		queue_free()
	elif int(t * PASSI) != prima:
		queue_redraw()


func _draw() -> void:
	draw_set_transform_matrix(Arte.INV)
	Arte.fotogramma(self, nome, popolo, mini(int(t * PASSI), 5), dir, Color.WHITE, "")
