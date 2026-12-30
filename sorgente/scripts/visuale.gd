class_name Visuale
extends Node
## La visuale: trackpad, Magic Mouse, trascinamento, bordi dello schermo, frecce e zoom.
## Ogni gesto sposta un bersaglio e la telecamera lo raggiunge in pochi centesimi di secondo:
## gli scatti dei singoli eventi spariscono, la prontezza resta. Lavora in tempo reale, mai nella simulazione.

const SEGUE := 0.045  # secondi con cui la visuale raggiunge il bersaglio
const SEGUE_ZOOM := 0.06
## Un punto di trackpad arriva da Godot come 0.03. Gesti lenti: precisi. Gesti ampi: fino a 1.8 volte più lunghi.
const GESTO := 10.0
const GESTO_SLANCIO := 0.8
const GESTO_AMPIO := 3.0
const VEL_BORDO := 950.0  # pixel di schermo al secondo
const FASCIA := 18.0  # larghezza del bordo sensibile
const FASCIA_PLANCIA := 6.0
const SOSTA := 0.12  # secondi sul bordo prima di partire: chi passa e basta non sposta la mappa
const ZOOM_MIN := 0.5
const ZOOM_MAX := 2.6

var cam: Camera2D
var posto := Vector2.ZERO  # posizione esatta, senza arrotondamento
var bersaglio := Vector2.ZERO
var zoom := 1.5
var zoom_b := 1.5
var vel := Vector2.ZERO  # bordi e frecce
var sul_bordo := 0.0
var mouse_dentro := false  # finché il puntatore non si muove non si sa dov'è
var trascina := false
var traccia := "--traccia" in OS.get_cmdline_user_args()  # solo per le prove: scrive dove va la mappa


func _ready() -> void:
	process_priority = -10


func _notification(che: int) -> void:
	if che == NOTIFICATION_WM_MOUSE_EXIT:
		mouse_dentro = false
	elif che == NOTIFICATION_WM_MOUSE_ENTER:
		mouse_dentro = true
	elif che == NOTIFICATION_APPLICATION_FOCUS_OUT:
		trascina = false
		vel = Vector2.ZERO


## Salta subito in un punto (coordinate di schermo del mondo, vedi Arte.iso).
func vai(p: Vector2) -> void:
	bersaglio = _dentro(p)
	posto = bersaglio
	vel = Vector2.ZERO
	_applica()


## Ci arriva scorrendo: per chi trascina sulla minimappa.
func scivola(p: Vector2) -> void:
	bersaglio = _dentro(p)


func imposta_zoom(z: float) -> void:
	zoom_b = clampf(z, ZOOM_MIN, ZOOM_MAX)
	zoom = zoom_b
	_applica()


## Due dita sul trackpad o dito sul Magic Mouse.
func gesto(d: Vector2) -> void:
	var slancio := 1.0 + GESTO_SLANCIO * (1.0 - exp(-d.length() / GESTO_AMPIO))
	_sposta(d * GESTO * slancio * Keys.pan)


## Trascinamento: la terra resta sotto il puntatore, senza ritardi.
func tira(rel: Vector2) -> void:
	bersaglio = _dentro(posto - rel / zoom)
	posto = bersaglio
	_applica()


func zooma(f: float) -> void:
	zoom_b = clampf(zoom_b * f, ZOOM_MIN, ZOOM_MAX)


func _sposta(px: Vector2) -> void:
	bersaglio = _dentro(bersaglio + px / zoom)


## Il centro della visuale resta sulla mappa. Il limite segue il rombo, così lungo i margini si scivola.
func _dentro(p: Vector2) -> Vector2:
	var giu := Vector2(0, Hud.BOTTOM_H * 0.35 / zoom)
	var w := Arte.INV * (p - giu)
	var m := Vector2(Data.MAP_W, Data.MAP_H) * Data.TILE
	return Arte.iso(w.clamp(Vector2.ZERO, m)) + giu


func _direzione() -> Vector2:
	var v := Vector2.ZERO
	if DisplayServer.window_is_focused():
		v.x = float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
		v.y = float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP))
	return v.normalized()


## Forza del bordo: cresce avvicinandosi al margine, da 0.3 a 1.
func bordo(mp: Vector2, sz: Vector2) -> Vector2:
	var v := Vector2.ZERO
	if not Rect2(Vector2.ZERO, sz).has_point(mp):
		return v
	# sopra la plancia ci sono pulsanti e minimappa: lì conta solo il margine estremo
	var fascia := FASCIA_PLANCIA if mp.y > sz.y - Hud.BOTTOM_H else FASCIA
	for i in 2:
		if mp[i] < fascia:
			v[i] = -lerpf(1.0, 0.3, mp[i] / fascia)
		elif mp[i] > sz[i] - fascia:
			v[i] = lerpf(1.0, 0.3, (sz[i] - mp[i]) / fascia)
	return v.limit_length(1.0)


func _process(delta: float) -> void:
	delta = minf(delta / maxf(0.01, Engine.time_scale), 0.05)
	var g := Game.inst
	var sz := get_viewport().get_visible_rect().size
	var v := _direzione()
	var b := Vector2.ZERO
	if Keys.bordi and mouse_dentro and not trascina and not g.box_active and not g.autotest \
			and not g.visuale_ferma() and DisplayServer.window_is_focused():
		b = bordo(g.mouse_screen, sz)
	sul_bordo = sul_bordo + delta if b != Vector2.ZERO else 0.0
	if sul_bordo > SOSTA:
		v = (v + b).limit_length(1.0)
	# parte morbida, si ferma più in fretta di come parte
	vel = vel.lerp(v * VEL_BORDO * Keys.vel_bordi, 1.0 - exp(-delta / (0.09 if v != Vector2.ZERO else 0.045)))
	if vel.length() < 2.0 and v == Vector2.ZERO:
		vel = Vector2.ZERO
	if vel != Vector2.ZERO:
		_sposta(vel * delta)
	# zoom: il punto sotto il puntatore resta fermo
	if zoom != zoom_b:
		var prima := zoom
		zoom = lerpf(zoom, zoom_b, 1.0 - exp(-delta / SEGUE_ZOOM))
		if absf(zoom - zoom_b) < 0.002:
			zoom = zoom_b
		var o := g.mouse_screen - sz * 0.5
		var d := o / prima - o / zoom
		posto = _dentro(posto + d)
		bersaglio = _dentro(bersaglio + d)
	posto = posto.lerp(bersaglio, 1.0 - exp(-delta / SEGUE))
	if posto.distance_to(bersaglio) * zoom < 0.2:
		posto = bersaglio
	_applica()
	if traccia:
		print("T %d %.1f %.1f %.3f %.0f %.0f %d" % [Time.get_ticks_msec(), cam.position.x, cam.position.y, zoom, g.mouse_screen.x, g.mouse_screen.y,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## La telecamera si appoggia sui pixel veri dello schermo: la pixel art scorre senza tremolare.
func _applica() -> void:
	if cam == null:
		return
	cam.zoom = Vector2(zoom, zoom)
	var k := zoom
	if is_inside_tree():
		k *= maxf(0.1, get_viewport().get_screen_transform().get_scale().x)
	cam.position = (posto * k).round() / k
