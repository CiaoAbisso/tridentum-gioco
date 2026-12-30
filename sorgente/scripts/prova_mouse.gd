extends Node
## Solo per le prove: ripete i gesti del Mac con il gioco in corso e misura come si muove la mappa.
## Si avvia con:  godot --path . --fixed-fps 60 -- --play --mousetest

var g: Game
var v: Visuale
var fails := 0


func _ready() -> void:
	g = Game.inst
	v = g.visuale
	_run()


func _check(nome: String, ok: bool) -> void:
	print(("OK    " if ok else "ERRORE ") + nome)
	if not ok:
		fails += 1


func _manda(ev: InputEvent) -> void:
	get_viewport().push_input(ev, true)


func _mouse(p: Vector2, rel := Vector2.ZERO) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	ev.relative = rel
	_manda(ev)


func _bottone(b: MouseButton, giu: bool, p: Vector2, fattore := 1.0) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = giu
	ev.position = p
	ev.global_position = p
	ev.factor = fattore
	_manda(ev)


## Avanza di n fotogrammi e restituisce gli spostamenti sullo schermo, in pixel.
func _segui(n: int, ad_ogni := Callable()) -> Array:
	var passi: Array = []
	for i in n:
		if ad_ogni.is_valid():
			ad_ogni.call(i)
		var prima := g.cam.position
		await get_tree().process_frame
		passi.append((g.cam.position - prima) * v.zoom)
	return passi


func _somma(p: Array) -> Vector2:
	var s := Vector2.ZERO
	for x in p:
		s += x
	return s


func _massimo(p: Array) -> float:
	var m := 0.0
	for x in p:
		m = maxf(m, x.length())
	return m


## Il salto più grande fra la velocità di un fotogramma e il successivo: è ciò che l'occhio vede come scatto.
func _scatto(p: Array) -> float:
	var m := 0.0
	for i in range(1, p.size()):
		m = maxf(m, (p[i] - p[i - 1]).length())
	return m


## Fotogrammi dopo "da" in cui la mappa si muove ancora.
func _coda(p: Array, da: int) -> int:
	var n := 0
	for i in range(da, p.size()):
		if p[i].length() > 0.3:
			n = i - da + 1
	return n


func _centro() -> void:
	Keys.pan = 1.0
	Keys.zoom = 1.0
	Keys.vel_bordi = 1.0
	Keys.bordi = true
	_mouse(Vector2(800, 400))
	v.imposta_zoom(1.5)
	v.vai(Arte.iso(Data.cell_center(Vector2i(64, 64))))


## Passata di due dita: accelera, rallenta, poi l'inerzia di macOS. "punti" è la velocità di punta per evento.
func _passata(punti: float) -> Array:
	var e: Array = []
	for i in 12:
		e.append(punti * sin(PI * (i + 1) / 13.0))
	var m := punti * 0.6
	while m > 0.4:
		e.append(m)
		m *= 0.93
	return e


func _run() -> void:
	get_tree().root.gui_disable_input = false
	g.hud.help.visible = false
	g.fog.disabled = true
	await _segui(5)
	print("PROVA MOUSE: gioco in corso, ", g.units.size(), " unità")

	for caso in [["lenta", 4.0], ["normale", 20.0], ["veloce", 70.0]]:
		_centro()
		await _segui(3)
		var tr := _passata(caso[1])
		var dita := 0.0
		for x in tr:
			dita += x
		var p := await _segui(tr.size() + 40, func(i: int):
			if i < tr.size():
				var ev := InputEventPanGesture.new()
				ev.delta = Vector2(tr[i] * 0.03, 0)
				ev.position = Vector2(800, 400)
				_manda(ev))
		var s := _somma(p)
		# prima: lo stesso gesto applicato di colpo a ogni evento, come nella tappa 3
		var vecchio: Array = tr.map(func(x): return Vector2(x * 0.03 * 8.0, 0).limit_length(60.0))
		print("  passata %s: dita %d punti, mappa %d px (tappa 3: %d), passo massimo %.1f, scatto %.2f (tappa 3: %.2f), coda %d fotogrammi" % [caso[0],
			dita, s.x, _somma(vecchio).x, _massimo(p), _scatto(p), _scatto([Vector2.ZERO] + vecchio), _coda(p, tr.size())])
		_check("passata %s: scorre nel verso giusto e non torna indietro" % caso[0], s.x > 0.0 and p.all(func(q): return q.x > -1.1))
		_check("passata %s: si ferma entro 0.3 s" % caso[0], _coda(p, tr.size()) <= 18)

	# eventi irregolari: due nello stesso fotogramma, poi nessuno
	_centro()
	var irr := await _segui(60, func(i: int):
		if i < 40:
			for k in [2, 0, 1, 0, 2][i % 5]:
				var ev := InputEventPanGesture.new()
				ev.delta = Vector2(0.6, 0)
				_manda(ev))
	var crudo: Array = []
	for i in 40:
		crudo.append(Vector2(0.6 * 8.0 * [2, 0, 1, 0, 2][i % 5], 0))
	print("  eventi irregolari: scatto %.2f px (tappa 3: %.2f)" % [_scatto(irr.slice(8, 40)), _scatto(crudo)])
	_check("eventi irregolari: movimento più liscio di prima", _scatto(irr.slice(8, 40)) < _scatto(crudo) * 0.6)

	# bordo dello schermo
	_centro()
	var passa := await _segui(30, func(i: int): _mouse(Vector2(800 + i * 60 if i < 14 else 800, 400)))
	_check("attraversare il bordo di sfuggita non sposta la mappa", _somma(passa).length() < 1.0)
	_centro()
	_mouse(Vector2(1597, 400))
	var b := await _segui(90)
	_mouse(Vector2(1200, 400))
	var bf := await _segui(30)
	print("  bordo: regime %.1f px a fotogramma, scatto %.2f, coda %d fotogrammi" % [b[80].x, _scatto(b), _coda(bf, 0)])
	_check("bordo destro: parte morbido e va verso destra", b[80].x > 8.0 and _scatto(b) < 3.0)
	_check("bordo: si ferma entro 0.4 s", _coda(bf, 0) <= 24)
	_centro()
	_mouse(Vector2(1584, 400))
	var piano := await _segui(90)
	_check("più lontano dal margine va più piano", piano[80].x > 1.0 and piano[80].x < b[80].x * 0.7)
	_centro()
	_mouse(Vector2(1590, 800))
	_check("sulla minimappa il bordo non scatta", _somma(await _segui(60)).length() < 1.0)
	_centro()
	_mouse(Vector2(1598, 400))
	v.notification(NOTIFICATION_WM_MOUSE_EXIT)
	_check("puntatore fuori dalla finestra: la mappa sta ferma", _somma(await _segui(60)).length() < 1.0)
	v.notification(NOTIFICATION_WM_MOUSE_ENTER)

	# trascinamento con il tasto centrale: il terreno resta sotto il puntatore
	_centro()
	_mouse(Vector2(800, 300))
	await _segui(2)
	var terra := g.mouse_world()
	_bottone(MOUSE_BUTTON_MIDDLE, true, Vector2(800, 300))
	var err := 0.0
	var p0 := Vector2(800, 300)
	for i in 40:
		var p1 := Vector2(800, 300) + Vector2(sin(i * 0.16) * 260.0, i * 4.0)
		_mouse(p1, p1 - p0)
		p0 = p1
		await get_tree().process_frame
		err = maxf(err, Arte.iso(g.mouse_world() - terra).length() * v.zoom)
	_bottone(MOUSE_BUTTON_MIDDLE, false, p0)
	print("  trascinamento: scarto massimo dal puntatore %.2f px" % err)
	_check("trascinamento: il terreno resta sotto il puntatore", err < 1.5)
	_check("trascinamento: nessun movimento dopo il rilascio", _somma(await _segui(20)).length() < 1.0)

	# barra spaziatrice + trascina
	_centro()
	await _segui(2)
	var c0 := g.cam.position
	var tasto := InputEventKey.new()
	tasto.keycode = Keys.code("allarme") as Key
	tasto.pressed = true
	_manda(tasto)
	_bottone(MOUSE_BUTTON_LEFT, true, Vector2(800, 400))
	_mouse(Vector2(700, 380), Vector2(-100, -20))
	_bottone(MOUSE_BUTTON_LEFT, false, Vector2(700, 380))
	tasto = tasto.duplicate()
	tasto.pressed = false
	_manda(tasto)
	await _segui(3)
	_check("spazio + trascina sposta la mappa e non seleziona", (g.cam.position - c0).x * v.zoom > 98.0 and not g.mouse_down and not g.box_active)

	# zoom verso il puntatore
	_centro()
	_mouse(Vector2(1100, 250))
	await _segui(2)
	var sotto := g.mouse_world()
	var z0 := v.zoom
	var zs: Array = []
	for i in 40:
		if i < 5:
			_bottone(MOUSE_BUTTON_WHEEL_UP, true, Vector2(1100, 250))
		await get_tree().process_frame
		zs.append(v.zoom)
	var salto := 0.0
	for i in range(1, zs.size()):
		salto = maxf(salto, zs[i] / zs[i - 1] - 1.0)
	var dz := Arte.iso(g.mouse_world() - sotto).length() * v.zoom
	print("  zoom: da %.2f a %.2f, salto massimo %.1f%% a fotogramma, punto sotto il puntatore spostato di %.1f px" % [z0, zs[-1], salto * 100.0, dz])
	_check("zoom verso il puntatore, graduale", zs[-1] > z0 * 1.4 and dz < 3.0 and salto < 0.09)
	for i in 60:
		_bottone(MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(1100, 250), 0.3)
	await _segui(60)
	_check("zoom minimo rispettato", is_equal_approx(v.zoom, Visuale.ZOOM_MIN))

	# angoli della mappa
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		_centro()
		for i in 200:
			v.gesto(d * 4.0)
		await _segui(40)
		var cc := Data.cell_of(Arte.INV * g.cam.position)
		_check("la mappa si ferma al margine %s (casella %s)" % [d, cc], cc.x >= -3 and cc.y >= -3 and cc.x <= Game.W + 3 and cc.y <= Game.H + 3)

	# unità in marcia mentre la mappa scorre: la loro velocità sullo schermo deve essere costante
	_centro()
	print("FINE PROVA MOUSE: ", fails, " errori")
	get_tree().quit()
