extends Node
## Solo per i test automatici: simula mouse e tastiera e controlla che i comandi funzionino.
## Si avvia con:  godot --path . -- --inputtest

var g: Game
var fails := 0


func _ready() -> void:
	g = Game.inst
	_run()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, true).timeout


func _screen(world: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * Arte.iso(world)


func _move(world: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _screen(world)
	ev.global_position = ev.position
	get_viewport().push_input(ev, true)


func _click(world: Vector2, button := MOUSE_BUTTON_LEFT, shift := false, ctrl := false, alt := false) -> void:
	_move(world)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.shift_pressed = shift
		ev.ctrl_pressed = ctrl
		ev.alt_pressed = alt
		ev.position = _screen(world)
		ev.global_position = ev.position
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
	await _ticks()


## Gli ordini si eseguono al passo di simulazione successivo.
func _ticks(n := 3) -> void:
	for i in n:
		await get_tree().physics_frame


func _click_screen(p: Vector2, shift: bool, button := MOUSE_BUTTON_RIGHT) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.shift_pressed = shift
		ev.position = p
		ev.global_position = p
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
	await _ticks()


func _drag(a: Vector2, b: Vector2) -> void:
	_move(a)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = _screen(a)
	ev.global_position = ev.position
	get_viewport().push_input(ev, true)
	await get_tree().process_frame
	for k in 5:
		_move(a.lerp(b, (k + 1) / 5.0))
		await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = _screen(b)
	up.global_position = up.position
	get_viewport().push_input(up, true)
	await get_tree().process_frame


func _key(code: Key, ctrl := false, shift := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = pressed
		ev.ctrl_pressed = ctrl
		ev.shift_pressed = shift
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
	await _ticks()


func _check(name: String, ok: bool) -> void:
	print(("OK    " if ok else "ERRORE ") + name)
	if not ok:
		fails += 1


func _run() -> void:
	# niente disegno durante il test: serve --fixed-fps 60. Da togliere se il gioco usa particelle su GPU.
	RenderingServer.render_loop_enabled = false
	print("TEST avviato")
	await _wait(0.5)
	print("attesa ok")
	g.hud.help.visible = false
	if "--codici" in OS.get_cmdline_user_args():
		await _codici()
		print("FINE TEST: ", fails, " errori")
		get_tree().quit()
		return
	var base := Data.cell_center(g.base_cells[0])
	g.visuale.imposta_zoom(1.0)
	g.visuale.vai(Arte.iso(base))
	await get_tree().process_frame

	# selezione a rettangolo
	_move(base)
	await get_tree().process_frame
	print("base ", base, " schermo ", _screen(base), " mouse globale ", g.mouse_world(), " vp ", get_viewport().get_visible_rect().size)
	await _drag(base + Arte.INV * Vector2(-240, -200), base + Arte.INV * Vector2(240, 200))
	print("drag_start ", g.drag_start, " sel ", g.selected.size())
	_check("selezione a rettangolo (4 unità)", g.sel_own_units().size() == 4)

	# piazzare una casa con Q
	await _key(KEY_Q)
	_check("tasto Q avvia la casa", g.placing == "casa")
	var angolo := _posto_fila("casa", Data.cell_of(base), 3, Vector2i(3, 0))
	var spot := Data.cell_center(angolo) + Vector2(16, 16)
	g.center_on(spot)
	await get_tree().process_frame
	_move(spot)
	await get_tree().process_frame
	var mine := func(): return g.buildings.filter(func(b): return b.faction == 0)
	var n_before: int = mine.call().size()
	await _click(spot)
	_check("casa piazzata", mine.call().size() == n_before + 1 and g.placing == "")
	var house = mine.call().back()
	_check("i villici costruiscono", not g.sel_own_workers().is_empty() and g.sel_own_workers().all(func(u): return house in u.build_queue))

	# coda di costruzioni con Maiusc
	await _key(KEY_Q)
	await _click(spot + Vector2(96, 0), MOUSE_BUTTON_LEFT, true)
	await _click(spot + Vector2(192, 0), MOUSE_BUTTON_LEFT, true)
	await _key(KEY_ESCAPE)
	var w = g.sel_own_workers()[0]
	_check("coda di 3 case con Maiusc", w.build_queue.size() == 3)

	# gruppi
	await _key(KEY_1, true)
	_check("Ctrl+1 salva il gruppo", g.groups.get(1, []).size() == 4)
	await _key(KEY_ESCAPE)
	_check("Esc deseleziona", g.selected.is_empty())
	await _key(KEY_1)
	_check("1 richiama il gruppo", g.sel_own_units().size() == 4)

	# F2 e F3
	await _key(KEY_F2)
	_check("F2 seleziona l'esercito", g.sel_own_units().size() == 1 and not g.sel_own_units()[0].is_worker())
	await _key(KEY_F3)
	_check("F3 seleziona i villici", g.sel_own_workers().size() == 3)

	# clic destro su una risorsa
	var berry = g.find_resource_near("cibo", base, 12 * Data.TILE, [])
	await _click(berry.position, MOUSE_BUTTON_RIGHT)
	_check("clic destro sulle bacche: raccolta", g.sel_own_workers().all(func(u): return u.state == Unit.S.GATHER))

	# punto di raccolta e addestramento
	await _key(KEY_H)
	var tc = g.sel_own_building()
	_check("H seleziona il municipio", tc != null and tc.type_id == "municipio")
	await _key(KEY_Q)
	_check("Q addestra un villico", tc.queue.size() == 1)
	await _click(berry.position, MOUSE_BUTTON_RIGHT)
	_check("clic destro imposta il punto di raccolta", tc.rally == berry)

	# doppio clic
	await _key(KEY_ESCAPE)
	await _wait(20.0)
	_check("il nuovo villico va alle bacche",
		g.units.filter(func(u): return u.faction == 0 and u.is_worker()).size() == 4)

	# attacco-movimento
	await _key(KEY_F2)
	await _key(KEY_A)
	_check("A arma l'attacco-movimento", g.attack_armed)
	await _click(base + Vector2(300, 0))
	_check("attacco-movimento dato", g.sel_own_units()[0].aggressive)

	# raccolta reale
	await _wait(25.0)
	var res: Dictionary = g.factions[0]["res"]
	print("Risorse dopo 40 s: ", res)
	await _key(KEY_F3)
	await _click(house.position, MOUSE_BUTTON_RIGHT)
	await _wait(17.0)
	if not house.built:
		print("  casa ", house.cell, " base ", g.base_cells[0], " ", house.progress, " ", g.units.filter(func(u): return u.faction == 0 and u.is_worker()).map(func(u): return [Data.cell_of(u.position), u.state_text()]))
	_check("clic destro sul cantiere: la casa viene finita", Game.alive(house) and house.built)
	_check("popolazione salita a 10", g.factions[0]["cap"] == 10)
	_check("cibo raccolto e consegnato", res["cibo"] > 150.0)

	# nebbia di guerra
	var enemy_tc = g.buildings.filter(func(b): return b.faction == 1 and b.type_id == "municipio")[0]
	_check("la base nemica è nascosta dalla nebbia", not enemy_tc.visible)
	_check("la propria base è visibile", g.fog.is_visible_pos(base))

	# avanzamento d'era
	g.factions[0]["res"]["cibo"] += 1000.0
	g.factions[0]["res"]["legno"] += 1000.0
	var home := Data.cell_of(base)
	for t in ["magazzino", "mulino"]:
		g.place_building(t, g.find_build_spot(t, home, 4, 14), 0, true)
	await _key(KEY_H)
	await _key(KEY_A)
	_check("A sul municipio avvia l'Età dei Castelli", g.factions[0]["aging"])
	await _wait(62.0)
	_check("Età dei Castelli raggiunta", g.age(0) == 2)

	# mercato
	var m := g.place_building("mercato", g.find_build_spot("mercato", home, 4, 16), 0, true)
	g.select_entities([m])
	await get_tree().process_frame
	g.hud._refresh_commands()
	var ag: float = g.factions[0]["res"]["argento"]
	await _key(KEY_Q)
	_check("Q al mercato vende 100 di cibo", g.factions[0]["res"]["argento"] > ag)

	# inverno
	g.season_offset = Data.SEASON_LEN * 3.0 - g.game_time + 0.5
	await _wait(1.5)
	_check("è inverno", g.is_winter())
	_check("i passi alti sono chiusi", g.pass_cells.is_empty() or not g.walkable(g.pass_cells[0]))
	var farm = g.place_building("campo", g.find_build_spot("campo", home, 3, 12), 0, true)
	_check("d'inverno i campi non rendono", farm.harvest(5.0) == 0.0)
	g.season_offset += Data.SEASON_LEN
	await _wait(1.5)
	_check("in primavera i passi riaprono", g.pass_cells.is_empty() or g.walkable(g.pass_cells[0]))

	await _stage3(base, home)
	await _tappa13()
	await _tappa15()
	await _tappa153()
	await _tappa16()
	await _seibug()
	_tappa17()
	await _rovereto()
	await _tre_castelli()
	print("FINE TEST: ", fails, " errori")
	get_tree().quit()


## Novità della tappa 3.
func _stage3(base: Vector2, home: Vector2i) -> void:
	var res: Dictionary = g.factions[0]["res"]
	for r in res:
		res[r] += 5000.0
	for u in g.units.duplicate():
		if u.faction == 1:
			u.die()
	g.ais[0].set_physics_process(false)

	# più edifici insieme
	var b1 := g.place_building("caserma", g.find_build_spot("caserma", home, 5, 18), 0, true)
	var b2 := g.place_building("caserma", g.find_build_spot("caserma", home, 5, 18), 0, true)
	for i in 8:
		g.place_building("casa", g.find_build_spot("casa", home, 5, 20), 0, true)
	g.visuale.imposta_zoom(0.6)
	g.center_on(b1.position)
	await get_tree().process_frame
	await _click(b1.position)
	await _click(b2.position, MOUSE_BUTTON_LEFT, true)
	_check("Maiusc+clic seleziona due caserme", g.active_buildings().size() == 2)
	await _key(KEY_5, true)
	await _key(KEY_ESCAPE)
	await _key(KEY_5)
	_check("il gruppo 5 richiama le due caserme", g.active_buildings().size() == 2)
	for i in 4:
		await _key(KEY_Q)
	_check("quattro soldati divisi fra le due caserme", b1.queue.size() == 2 and b2.queue.size() == 2)
	await _wait(32.0)
	var army := g.units.filter(func(u): return u.type_id == "milizia" and u.faction == 0)
	_check("i quattro soldati escono", army.size() == 4)

	# fila di ordini e pattuglia
	g.select_entities(army)
	var p1 := _prato(base + Vector2(120, 170))
	var p2 := _prato(base + Vector2(-60, 200))
	g.center_on(base)
	await get_tree().process_frame
	await _click(p1, MOUSE_BUTTON_RIGHT)
	await _click(p2, MOUSE_BUTTON_RIGHT, true)
	_check("Maiusc+clic destro mette il secondo ordine in fila", army.all(func(u): return u.order_queue.size() == 1))
	for i in 5:  # le caserme possono essere dall'altra parte del villaggio
		if not army.all(func(u): return u.position.distance_to(p2) < 90.0):
			await _wait(9.0)
	_check("i soldati arrivano alla seconda tappa", army.all(func(u): return u.position.distance_to(p2) < 90.0))
	await _key(KEY_R)
	await _click(p1)
	await _wait(12.0)
	# chi è appena arrivato a un capo resta fermo per un istante prima di tornare indietro
	_check("R: pattuglia attiva", army.all(func(u): return u.patrol.size() == 2 and (u.state == Unit.S.MOVE or u.position.distance_to(u.patrol[u.patrol_i]) < 2.0)))
	await _key(KEY_S)
	_check("S ferma la pattuglia", army.all(func(u): return u.patrol.is_empty() and u.state == Unit.S.IDLE))

	# tappe miste: schermo e minimappa
	var mm: Minimap = g.hud.minimap
	# nei paesi stretti i prati coincidono: servono tappe lontane fra loro e dai soldati
	var lontane: Array = []
	for c in g.cells_around(Data.cell_of(base), 20):
		var q := Data.cell_center(c)
		if lontane.size() < 2 and g.raggiunte.has(c) and g.cells_around(c, 1).all(func(k): return g.libera(k)) \
				and (lontane + [p1, p2] + army.map(func(u): return u.position)).all(func(k): return k.distance_to(q) > 130.0):
			lontane.append(q)
	await _click(lontane[0], MOUSE_BUTTON_RIGHT)
	for w in [lontane[1], p1]:
		await _click_screen(mm.global_position + mm.punto(w), true)
	await _click(p2, MOUSE_BUTTON_RIGHT, true)
	_check("Maiusc: tappe in fila da schermo e minimappa", army.any(func(u): return u.order_queue.size() == 3) and army.all(func(u): return u.order_queue.size() > 0))
	await _key(KEY_S)

	# esplorazione automatica
	var sc := g.spawn_unit("esploratore", 0, _prato(base + Vector2(0, 170)))
	g.select_entities([sc])
	await get_tree().process_frame
	var seen0: int = g.fog.maps[0].count(0)
	await _key(KEY_E)
	await _wait(60.0)
	print("  terra mai vista: ", seen0, " -> ", g.fog.maps[0].count(0))
	_check("E: l'esploratore scopre la mappa da solo", sc.exploring and g.fog.maps[0].count(0) < seen0 - 1200)
	await _click(p1, MOUSE_BUTTON_RIGHT)
	_check("un ordine manuale interrompe l'esplorazione", not sc.exploring)

	# l'esploratore del computer guarda e scappa, quello di chi gioca combatte come prima
	var spia := g.spawn_unit("esploratore", 1, _prato(base + Vector2(0, 260)))
	var preda := g.spawn_unit("villico", 0, spia.position + Vector2(40, 0))
	spia.prudente = true
	await _wait(2.0)
	_check("esploratore del computer: non attacca chi ha vicino", spia.state != Unit.S.ATTACK and preda.hp == preda.max_hp)
	var qui: Vector2 = spia.position
	spia.take_damage(5.0, preda)
	await _wait(2.0)
	_check("esploratore del computer: colpito, si allontana", spia.position.distance_to(preda.position) > qui.distance_to(preda.position) + 3.0 * Data.TILE and spia.state != Unit.S.ATTACK)
	spia.die()
	var mio := g.spawn_unit("esploratore", 0, _prato(base + Vector2(0, 260)))
	var intruso := g.spawn_unit("villico", 1, mio.position + Vector2(40, 0))
	await _wait(2.0)
	_check("esploratore di chi gioca: si difende come prima", intruso.dead or intruso.hp < intruso.max_hp)
	for e in [preda, mio, intruso]:
		if Game.alive(e):
			e.die()

	# campana
	await _key(KEY_H)
	var tc = g.sel_own_building()
	await _key(KEY_B)
	await _wait(25.0)
	var nv := g.units.filter(func(u): return u.faction == 0 and u.is_worker()).size()
	print("  al riparo ", tc.garrison.size(), "/", nv, " ", g.units.filter(func(u): return u.faction == 0 and u.is_worker()).map(func(u): return [Data.cell_of(u.position), u.state_text()]))
	_check("B: i villici entrano al riparo", tc.garrison.size() == nv and nv > 0)
	await _key(KEY_H)
	await _key(KEY_N)
	_check("N: escono tutti", tc.garrison.is_empty())
	g.select_entities(army)
	await _click(tc.position, MOUSE_BUTTON_RIGHT, false, false, true)
	await _wait(8.0)
	_check("Alt+clic destro: i soldati entrano", tc.garrison.size() == 4)
	tc.eject_all()

	# tecnologie
	var sm := g.place_building("fucina", g.find_build_spot("fucina", home, 5, 60), 0, true)
	var atk: float = army[0].attack_value()
	g.select_entities([sm])
	await get_tree().process_frame
	g.hud._refresh_commands()
	await _key(KEY_Z)
	_check("Z alla fucina avvia la ricerca", sm.queue.size() == 1)
	await _wait(37.0)
	_check("Lame temprate: attacco +1", army[0].attack_value() == atk + 1.0)

	# mura trascinate e porta
	await _key(KEY_F3)
	var w0 := Vector2i.ZERO
	for c in g.cells_around(home, 28):
		var free := true
		for i in 6:
			for k in [-1, 0, 1]:  # con un passaggio da entrambi i lati
				free = free and g.can_place("palizzata", c + Vector2i(i, k)) and g.raggiunte.has(c + Vector2i(i, k))
		if free:
			w0 = c
			break
	g.center_on(Data.cell_center(w0))
	await get_tree().process_frame
	await _key(KEY_J)
	_check("J prepara la palizzata", g.placing == "palizzata")
	await _drag(Data.cell_center(w0), Data.cell_center(w0 + Vector2i(5, 0)))
	await _ticks()
	var walls := g.buildings.filter(func(b): return b.type_id == "palizzata")
	_check("trascinando nasce un muro di 6 caselle", walls.size() == 6)
	await _wait(70.0)
	for b in walls:
		if not b.built:
			print("  non finito ", b.cell, " ", b.progress, " base ", home)
	for u in g.units:
		if u.faction == 0 and u.is_worker():
			print("  villico ", Data.cell_of(u.position), " ", u.state_text(), " ", u.build_queue.size())
	_check("i villici finiscono il muro", walls.all(func(b): return b.built))
	await _key(KEY_F3)
	await _key(KEY_L)
	await _click(Data.cell_center(w0 + Vector2i(2, 0)))
	await _wait(12.0)
	var gc := w0 + Vector2i(2, 0)
	_check("la porta sostituisce un tratto di muro", g.occ[gc.y * Game.W + gc.x].is_gate())
	_check("dalla porta passo io ma non il nemico", g.walkable(gc, 0) and not g.walkable(gc, 1))

	# il nemico abbatte il muro se la strada è chiusa
	var inner := _spiazzo(g.base_cells[0], 3, 3, 24)
	for lontano in [16, 10]:  # nelle valli strette ci si accontenta di uno spiazzo più vicino
		if inner == g.base_cells[0]:
			inner = _spiazzo(g.base_cells[0], 3, 3, lontano)
	if inner == g.base_cells[0]:
		inner = _spiazzo(g.base_cells[0], 2, 2, 10)
	_check("uno spiazzo per provare l'assedio", inner != g.base_cells[0])
	for c in g.cells_around(inner, 4):
		var o = g.occ[c.y * Game.W + c.x]
		if o is ResourceNode:
			o.deplete()
	for c in g.cells_around(inner, 2):
		if maxi(absi(c.x - inner.x), absi(c.y - inner.y)) == 2 and g.can_place("palizzata", c):
			g.place_building("palizzata", c, 0, true)
	var bait := g.place_building("casa", inner, 0, true)
	var foes: Array = []
	for i in 6:
		foes.append(g.spawn_unit("milizia", 1, Data.cell_center(g.nearest_walkable(inner + Vector2i(5, i - 3), 5))))
	for u in foes:
		u.cmd_attack(bait)
	await _wait(75.0)
	if Game.alive(bait):
		print("  esca in ", inner, " vita ", bait.hp, " nemici ", foes.filter(func(u): return Game.alive(u)).map(func(u): return [Data.cell_of(u.position), u.state_text()]))
	_check("i nemici sfondano la palizzata e distruggono la casa", not Game.alive(bait))
	for u in foes:
		if Game.alive(u):
			u.die()

	# carestia e granaio
	g.season_offset = Data.SEASON_LEN * 3.0 - g.game_time + 0.5
	await _wait(2.0)
	var eat := g.winter_eat(0)
	g.place_building("granaio", g.find_build_spot("granaio", home, 5, 40), 0, true)
	_check("il granaio riduce il consumo", g.winter_eat(0) < eat * 0.85)
	res["cibo"] = 0.0
	await _wait(3.0)
	_check("senza cibo c'è fame", g.is_hungry(0) and g.gather_mult(0, "legno") < 1.0)
	res["fede"] = 500.0
	g.issue({"k": "alms"})
	await _wait(2.5)
	_check("l'elemosina ferma la fame", not g.is_hungry(0))

	# sci
	var sk := g.spawn_unit("lanciere", 0, Data.cell_center(g.nearest_walkable(home + Vector2i(0, 6), 5)))
	_check("senza ricerca niente sci", not sk.on_skis())
	g.factions[0]["fx"]["ski"] = 1.0
	_check("con la ricerca il lanciere scia", sk.on_skis())

	await _prova_luogo()
	await _prova_popolo(home)
	await _prova_eventi(home)
	await _prova_suoni(home)
	await _prova_guida(home)
	await _prova_salvataggio()

	# visuale e tasti
	var x0: float = g.cam.zoom.x
	g.visuale.zooma(1.2)
	await _wait(0.5)
	_check("zoom", g.cam.zoom.x > x0)
	_check("minimappa in basso a destra", g.hud.minimap.global_position.x > 1350.0 and g.hud.minimap.global_position.y > 650.0)
	await _prova_plancia()
	_check("tasto già usato: segnalato", Keys.conflict("esercito", KEY_F3) != "")
	var clash: Array = Keys.defaults().keys().filter(func(a): return Keys.conflict(a, Keys.code(a)) != "")
	_check("nessun conflitto fra i tasti iniziali %s" % [clash], clash.is_empty())
	_check("gli ordini sono registrati", g.cmd_log.size() > 20)


## Il luogo storico: porta, difensori, conquista, unità speciali e riconquista.
func _prova_luogo() -> void:
	g.season_offset += Data.SEASON_LEN  # primavera
	_check("un solo luogo storico", g.luoghi.size() == 1 and g.paesaggi.size() <= 2)
	var l: Luogo = g.luoghi[0]
	_check("in mano ai difensori", l.faction == Data.NEUTRALI and l.difensori_vivi() > 0)
	var qui := func(i: int): return Data.cell_center(g.nearest_walkable(Vector2i(l.angolo.x + i % 4, l.angolo.y + l.lati.y), 6))
	var scout := g.spawn_unit("esploratore", 0, qui.call(0))
	await _wait(6.0)
	_check("i difensori lasciano passare l'esploratore", Game.alive(scout) and scout.hp == scout.max_hp)
	var truppa: Array = []
	for i in 24:
		var u := g.spawn_unit("cavaliere" if i < 18 else "ariete", 0, qui.call(i))
		u.max_hp *= 6.0
		u.hp = u.max_hp
		truppa.append(u)
	g.select_entities(truppa)
	g.visuale.imposta_zoom(0.8)
	g.center_on(l.position)
	await get_tree().process_frame
	await _click(l.position, MOUSE_BUTTON_RIGHT)
	_check("clic destro: assedio della porta", truppa.any(func(u): return u.target == l))
	var inizio: float = g.game_time
	for u in l.difensori:
		if Game.alive(u):
			u.hp = minf(u.hp, 20.0)
	for i in 50:  # il Duomo sta dentro le mura di Trento: serve più tempo
		await _wait(4.0)
		if l.faction == 0:
			break
		if l.porta_aperta() and i % 4 == 0:
			g.select_entities(truppa.filter(func(u): return Game.alive(u)))
			await _click(l.position, MOUSE_BUTTON_RIGHT)
	print("  dopo ", int(g.game_time - inizio), " s porta ", l.hp, " difensori ", l.difensori_vivi(), " presa ", l.presa)
	if l.faction != 0:
		print("  luogo ", l.angolo, " ", l.lati, " truppa ", truppa.filter(func(u): return Game.alive(u)).map(func(u): return [u.type_id, Data.cell_of(u.position), u.state_text(), int(u.hp)]))
		print("  restano ", l.difensori.filter(func(u): return Game.alive(u)).map(func(u): return [u.type_id, Data.cell_of(u.position), u.state_text(), int(u.hp)]))
	_check("il luogo è conquistato", l.faction == 0)
	# le sue unità speciali
	var ut: String = l.d["trains"][0]
	g.factions[0]["age"] = 4
	for r in g.factions[0]["res"]:
		g.factions[0]["res"][r] = 9000.0
	for i in 12:
		var pc := g.find_build_spot("casa", g.base_cells[0], 5, 45)
		if pc.x >= 0:
			g.place_building("casa", pc, 0, true)
	g.select_entities([l])
	await _wait(0.4)
	await _key(KEY_Q)
	_check("Q addestra l'unità speciale: %s" % ut, l.queue == [ut])
	for i in 15:
		await _key(KEY_Q)
	_check("massimo per giocatore rispettato", l.queue.size() == mini(10, Data.UNITS[ut]["limit"]))
	await _wait(float(Data.UNITS[ut]["time"]) + 3.0)
	_check("l'unità speciale esce", g.units.any(func(u): return u.faction == 0 and u.type_id == ut))
	# il Vescovo ridà la vita a chi è con lui, non a se stesso
	var ves := g.spawn_unit("vescovo", 0, qui.call(1))
	ves.hp = 500.0
	ves.benedizione = 1.0
	truppa = truppa.filter(func(u): return Game.alive(u))
	if truppa.is_empty():  # caduti tutti nella presa del luogo
		truppa = [g.spawn_unit("milizia", 0, ves.position)]
	truppa[0].position = ves.position + Vector2(60, 0)
	truppa[0].hp = 10.0
	await _wait(1.5)
	_check("il Vescovo ridà tutta la vita all'esercito", truppa[0].hp == truppa[0].max_hp and ves.hp == 500.0)
	# riconquista: lontani tutti, anche i soldati di un terzo giocatore
	for u in g.units.duplicate():
		if u.faction in range(Data.NEUTRALI) and u.position.distance_to(l.position) < 900.0:
			u.die()
	while l.queue.size() > 1:  # resta una sola unità in coda: deve sparire col cambio di padrone
		g.cancel_train(l)
	l.train_t = -100.0
	l.hp = 0.0
	l.colpito = g.game_time
	for i in 3:
		g.spawn_unit("milizia", 1, qui.call(i))
	await _wait(23.0)
	print("  padrone ", l.faction, " vicini ", g.units.filter(func(u): return u.position.distance_to(l.position) < 500.0).map(func(u): return [u.type_id, u.faction, u.position]))
	_check("l'altro può riprenderselo", l.faction == 1 and l.queue.is_empty())
	# marocche: terreno lento
	var massi := g.terrain.count(Data.T.SCREE)
	if massi > 0:
		var i := g.terrain.find(Data.T.SCREE)
		_check("sulle marocche (%d caselle) si va a metà velocità" % massi, massi > 100 and is_equal_approx(g.speed_mult(Data.cell_center(Vector2i(i % Game.W, i / Game.W))), Data.SCREE_SPEED))
	# vittoria tenendo il luogo
	Game.cfg["win"] = "luogo"
	await _wait(2.5)
	_check("parte il conto alla rovescia", g.tenuta[1] > 0.0 and g.manca(1) < Data.TENUTA_LUOGO)
	_check("il Duomo non si costruisce se la sua vittoria è spenta", not g.can_build(0, "duomo"))
	Game.cfg["win"] = "duomo"
	for b in g.buildings.duplicate():  # posto libero: le prove di prima hanno riempito la valle
		if b.faction == 0 and b.type_id == "casa":
			b.die()
	if l.type_id != "duomo":
		_check("il Duomo si può costruire", g.can_build(0, "duomo"))
		var posto := g.find_build_spot("duomo", g.base_cells[0], 6, 70)
		print("  duomo in ", posto, " paese ", g.base_cells[0])
		var duomo := g.place_building("duomo", posto, 0, true)
		await _wait(2.5)
		_check("il Duomo occupa 7 per 4 caselle e fa partire il conto", duomo.cells().size() == 28 and g.gloria[0] > 0.0)
		duomo.die()
	Game.cfg["win"] = "conquista"
	await _wait(1.5)
	_check("senza Duomo il conto si azzera", g.gloria[0] == 0.0 and g.tenuta[1] == 0.0)


## La plancia: ogni comando ha casella e icona, e i clic arrivano dove devono.
## Tasse, peste, rivolta e accuse, con i pulsanti veri.
func _prova_eventi(home: Vector2i) -> void:
	var ev := g.eventi
	var s: Dictionary = ev.stato[0]
	var res: Dictionary = g.factions[0]["res"]
	Game.cfg["season"] = 0
	g.season_offset += Data.SEASON_LEN - fposmod(g.game_time + g.season_offset, 4.0 * Data.SEASON_LEN) + 4.0 * Data.SEASON_LEN  # estate
	res["cibo"] = 3000.0
	res["argento"] = 1000.0
	res["fede"] = 500.0
	var posto := _prato(Data.cell_center(home) + Vector2(0, 160))
	for i in 12:
		g.spawn_unit("villico", 0, posto + Vector2((i % 4) * 26, (i / 4) * 26))
	# tasse
	await _key(KEY_H)
	await _wait(0.3)
	await _key(KEY_T)
	await _wait(0.2)
	_check("T al municipio: tasse moderate", s["tasse"] == 1)
	await _key(KEY_T)
	var a0: float = res["argento"]
	await _wait(3.0)
	_check("le tasse pesanti rendono argento", s["tasse"] == 2 and res["argento"] > a0 + 0.5)
	_check("e portano malcontento", s["malcontento"] > 0.0 and ev.meta_malcontento(0) >= 40.0)
	var cap0: int = g.factions[0]["cap"]
	# peste
	var case: Array = []
	for i in 3:
		case.append(g.place_building("casa", g.find_build_spot("casa", home, 4, 40), 0, true))
	await _wait(0.3)
	cap0 = g.factions[0]["cap"]
	ev.scoppia_peste(0)
	await _wait(0.4)
	var inf: Array = ev.infette(0)
	_check("la peste colpisce una casa e apre la scheda", inf.size() == 1 and g.hud.schede.visible and g.hud.schede.id == "peste")
	await _clic_scheda("chiudi_case")
	await _wait(0.4)
	_check("pulsante della scheda: case in quarantena", inf[0].chiusa and not g.hud.schede.visible)
	_check("la casa chiusa non dà popolazione", g.factions[0]["cap"] < cap0 or cap0 >= Data.POP_LIMIT)
	g.select_entities([inf[0]])
	await _wait(0.3)
	await _key(KEY_Q)
	await _wait(0.2)
	_check("Q riapre la casa scelta", not inf[0].chiusa)
	var lz := g.place_building("lazzaretto", g.find_build_spot("lazzaretto", home, 5, 40), 0, true)
	var mal := g.spawn_unit("villico", 0, _prato(lz.position + Vector2(0, 110)))
	ev.ammala(mal)
	mal.grave = true
	await _wait(9.0)
	_check("il villico malato va da solo al lazzaretto", mal.inside == lz)
	await _wait(26.0)
	_check("ne esce guarito e immune", Game.alive(mal) and mal.malato == 0.0 and mal.inside == null and mal.immune_fino > g.game_time)
	var ch := g.place_building("chiesa", g.find_build_spot("chiesa", home, 5, 40), 0, true)
	var mal2 := g.spawn_unit("milizia", 0, posto)
	ev.ammala(mal2)
	mal2.grave = true
	s["paura"] = 40.0
	g.select_entities([ch])
	await _wait(0.3)
	await _key(KEY_R)
	await _wait(0.2)
	_check("R alla chiesa: la processione cala la paura e salva i malati", s["paura"] < 20.0 and not mal2.grave and res["fede"] < 420.0)
	for b in ev.infette(0):
		b.infetta = 1.0
	for u in ev.malati(0):
		u.malato = 1.0
	await _wait(2.5)
	_check("la peste finisce", not s["peste"])
	# rivolta
	for u in g.units.duplicate():
		if u.faction == 0 and u.is_military():
			u.die()
	var vill: int = g.units.filter(func(u): return u.faction == 0 and u.is_worker()).size()
	s["malcontento"] = 95.0
	s["tregua"] = 0.0
	s["colmo"] = 19.0
	await _wait(1.5)
	var rib: Array = ev.ribelli(0)
	_check("oltre la soglia i contadini si ribellano (%d)" % rib.size(), s["rivolta"] and rib.size() >= 3 and rib.any(func(u): return u.type_id == "ribelle_capo"))
	await _wait(20.0)
	_check("i ribelli attaccano gli edifici", rib.any(func(u): return Game.alive(u) and u.target is Building) and g.buildings.any(func(b): return b.faction == 0 and b.hp < b.max_hp - 1.0))
	res["argento"] = 400.0
	await _clic_scheda("concedi")
	await _wait(0.4)
	_check("ascoltare le richieste: tornano ai campi, tasse tolte", not s["rivolta"] and ev.ribelli(0).is_empty() and s["tasse"] == 0 and res["argento"] <= 260.0 \
		and g.units.filter(func(u): return u.faction == 0 and u.is_worker()).size() >= vill - 1)
	ev.ribellati(0)
	rib = ev.ribelli(0)
	rib.filter(func(u): return u.type_id == "ribelle_capo")[0].die()
	await _wait(1.5)
	_check("senza capo la rivolta si disperde", ev.ribelli(0).is_empty())
	await _wait(1.5)
	# accuse
	res["fede"] = 200.0
	s["malcontento"] = 40.0
	s["paura"] = 50.0
	ev.accusa(0)
	await _wait(0.4)
	await _clic_scheda("grazia")
	await _wait(0.4)
	_check("difendere le accusate: paura giù, malcontento su", s["scelta"] == 0.0 and s["paura"] < 35.0 and s["malcontento"] > 50.0 and res["fede"] < 125.0)
	ev.accusa(0)
	await _wait(0.4)
	vill = g.units.filter(func(u): return u.faction == 0 and u.is_worker()).size()
	var f0: float = res["fede"]
	await _clic_scheda("processo")
	await _wait(0.4)
	_check("il processo: fede su, due villici in meno, la paura resta", res["fede"] >= f0 + 150.0 and s["sospetto"] > 0.0 \
		and g.units.filter(func(u): return u.faction == 0 and u.is_worker()).size() == vill - 2)
	g.hud.schede.visible = false
	var senza: Array = SchedaEvento.TESTI.keys().filter(func(k): return Plancia.icona("ev_" + SchedaEvento.TESTI[k][2]) == null)
	_check("ogni scheda ha la sua illustrazione %s" % [senza], senza.is_empty())
	ev.acceso = false  # le prove che seguono non vogliono sorprese
	s["malcontento"] = 0.0
	s["sciopero"] = false
	s["mugugno"] = false


## Musica che cambia con la partita, effetti sullo schermo, volumi.
func _prova_suoni(home: Vector2i) -> void:
	var sx: Sfx = g.hud.sfx
	var muti: Array = Sfx.SOLI.filter(func(k): return sx._suoni[k][0] == null)
	for k in Sfx.MONDO:
		if sx._suoni[k].any(func(x): return x == null):
			muti.append(k)
	_check("tutti gli effetti si aprono %s" % [muti], muti.is_empty())
	sx._battaglia = 0.0
	sx._colpi = 0.0
	sx._pausa = 0.0
	sx._adesso = "stagione"
	await _wait(1.0)
	_check("suona il brano della stagione (%s)" % sx.brano, sx.brano == Sfx.STAGIONI[g.season()] and sx._musica[sx._attivo].playing)
	await _wait(3.0)
	_check("la musica entra in dissolvenza", absf(sx._musica[sx._attivo].volume_db - Sfx.MUSICA_DB) < 0.5)
	sx._fine_brano(sx._attivo)
	await _wait(1.0)
	_check("fra un brano e l'altro resta l'ambiente", sx.brano == "" and sx._ambiente.values().any(func(p): return p.playing and p.volume_db > -20.0))
	sx._pausa = 0.0
	await _wait(1.0)
	_check("poi ne arriva un altro, diverso (%s)" % sx.brano, sx.brano != "" and sx.brano != Sfx.STAGIONI[g.season()])
	var p := Data.cell_center(_spiazzo(home, 2, 1, 9))
	g.center_on(p)
	await _wait(1.0)
	var a := g.spawn_unit("lanciere", 0, p)
	var b := g.spawn_unit("lanciere", 1, p + Vector2(30, 0))
	a.hp = 5000.0
	b.hp = 5000.0
	await _wait(8.0)
	_check("si combatte: parte la musica di battaglia", sx.brano == "battaglia")
	_check("e si sentono i colpi", sx._ultimo.has("spada"))
	b.die()
	await _wait(0.2)
	_check("chi cade fa rumore", sx._ultimo.has("cade"))
	await _wait(Sfx.DOPO_BATTAGLIA + 1.0)
	_check("tornata la calma, la battaglia sfuma", sx.brano != "battaglia" or Data.NEUTRALI > 2)
	a.die()
	var prima: float = Keys.volumi["Musica"]
	Keys.volumi["Musica"] = 0.0
	Sfx.prepara_canali()
	_check("volume a zero: musica muta", AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Effetti")))
	Keys.volumi["Musica"] = prima
	Sfx.prepara_canali()


## La guida si spunta da sola facendo le cose.
func _prova_guida(home: Vector2i) -> void:
	g.center_on(Data.cell_center(home))
	await _wait(0.6)
	g.hud.schede.visible = false
	g.hud.apri_guida()
	var gu: Guida = g.hud.get_node("Guida")
	var visti: Array = []
	g.select_entities([])
	g.center_on(Data.cell_center(home) + Vector2(260, 0))
	await _wait(2.0)
	visti.append(gu.passo)
	g.select_entities(g.units.filter(func(u): return u.faction == 0 and u.type_id == "villico").slice(0, 1))
	await _wait(1.8)
	visti.append(gu.passo)
	_check("la guida va avanti da sola %s" % [visti], visti[0] == 1 and visti[1] >= 2 and gu.visible)
	for i in 9:
		if is_instance_valid(gu) and not gu.is_queued_for_deletion():
			gu._vai(gu.passo + 1)
	await _wait(0.2)
	_check("alla fine la guida si chiude", g.hud.get_node_or_null("Guida") == null)
	g.select_entities([])


## Salva, legge l'elenco, rimette lo stato e controlla che sia lo stesso.
func _prova_salvataggio() -> void:
	g.select_entities([])  # qui la ripresa avviene nella stessa scena: chi era scelto non esiste più
	g.paused = true
	await get_tree().process_frame
	var prima := g.state_hash()
	var n := Salvataggio.elenco().size()
	_check("la partita si salva", Salvataggio.salva(g, "prova_automatica"))
	var l := Salvataggio.elenco()
	_check("e compare nell'elenco", l.any(func(e): return e["nome"] == "prova_automatica") and l.size() >= n)
	_check("si rilegge", Salvataggio.carica("prova_automatica"))
	Salvataggio.applica(g, Game.ripresa)
	Game.ripresa = {}
	_check("la partita ripresa è identica", g.state_hash() == prima)
	Salvataggio.elimina("prova_automatica")
	_check("e si può eliminare", not Salvataggio.elenco().any(func(e): return e["nome"] == "prova_automatica"))
	g.paused = false
	await _wait(1.0)


func _clic_scheda(comando: String) -> void:
	for b in g.hud.schede.fila.get_children():
		if b.name == comando:
			await _click_screen(b.get_global_rect().get_center(), false, MOUSE_BUTTON_LEFT)
			return
	_check("pulsante %s nella scheda" % comando, false)


## Il popolo di chi gioca: colori, bonus, unità ed edifici suoi. Gli altri popoli non devono poterli usare.
func _prova_popolo(home: Vector2i) -> void:
	var p: int = Data.popoli[0]
	var info := Data.fazione(0)
	_check("due popoli diversi, neutrali a parte %s" % [Data.popoli], Data.popoli[0] != Data.popoli[1] and Data.popoli[Data.NEUTRALI] == 4)
	_check("la plancia è del popolo scelto", Plancia.tema() == p)
	var mancano: Array = []
	for q in 4:
		for tipo in Data.UNITS:
			if not Data.UNITS[tipo].has("ribelle") and int(Data.UNITS[tipo].get("only", q)) == q and Plancia.icona("i_%s_%d" % [tipo, q]) == null and tipo != "martin":  # Martin è uguale per tutti
				mancano.append("i_%s_%d" % [tipo, q])
		for tipo in Data.BUILDINGS:
			if int(Data.BUILDINGS[tipo].get("only", q)) == q and Plancia.icona("i_%s_%d" % [tipo, q]) == null and Plancia.icona("i_" + tipo) == null:
				mancano.append("i_%s_%d" % [tipo, q])
	_check("icone di unità ed edifici per i quattro popoli %s" % [mancano], mancano.is_empty())
	var fs: Dictionary = g.factions[0]
	fs["age"] = 4
	for rt in Data.RES_ORDER:
		fs["res"][rt] = 2000.0
	for r in [info["unique"], info["crop"]]:
		var c := g.find_build_spot(r, home, 4, 40)
		var b := g.place_building(r, c, 0, true)
		_check("%s: costruito e disegnato" % r, b.built and Data.allowed_for(b.d, 0) and not Data.allowed_for(b.d, 1))
		g.select_entities([b])
		await _wait(0.4)
		if b.d.has("income"):
			var rt: String = b.d["income"].keys()[0]
			var prima: float = fs["res"][rt]
			await _wait(3.0)
			_check("%s: rende %s" % [r, rt], fs["res"][rt] > prima or b.d["income"][rt] < 0.5)
		if b.d.has("lavoro"):
			var f0: float = 1.0 + 0.05 * 3 + fs["gather"].get("pietra", 0.0)
			_check("La Regola fa lavorare meglio", is_equal_approx(g.gather_mult(0, "pietra"), f0 * 1.1 * (Data.FAMINE_WORK if g.is_hungry(0) else 1.0)))
		if int(b.d.get("garrison", 0)) > 0:
			var m := g.spawn_unit("milizia", 0, _prato(b.position + Vector2(0, 100)))
			g._order([m], "enter", b, b.position, false)
			await _wait(6.0)
			_check("%s: dà riparo" % r, b.garrison.has(m))
	var uniche: Array = Data.UNITS.keys().filter(func(t): return Data.UNITS[t].get("only", -1) == p)
	_check("una unità unica: %s" % [uniche], uniche.size() == 1)
	for tipo in Data.UNITS:
		if Data.UNITS[tipo].has("only") and g.can_train(0, tipo) != uniche.has(tipo):
			_check("%s: addestramento vietato agli altri" % tipo, false)
	var posto := _prato(Data.cell_center(home) + Vector2(0, 220))
	var u := g.spawn_unit(uniche[0], 0, posto)
	g.select_entities([u])
	await _wait(0.4)
	_check("unità unica selezionata", g.selected == [u])
	# la neve
	var largo := _spiazzo(home, 4, 1, 12)
	var v := g.spawn_unit("cavaliere", 0, Data.cell_center(largo - Vector2i(3, 0)))
	g.season_offset += 3.0 * Data.SEASON_LEN - fposmod(g.game_time + g.season_offset, 4.0 * Data.SEASON_LEN) + 5.0
	await _wait(0.1)
	v.cmd_move(Data.cell_center(largo + Vector2i(3, 0)))
	await _wait(0.2)
	var x0 := v.position
	await _wait(0.5)
	var media: float = v.position.distance_to(x0) / 0.5
	var attesa: float = v.speed * (1.0 if info.get("neve", false) else Data.SNOW_SPEED)
	_check("neve: inverno %s, velocità %.0f, attesa %.0f" % [g.is_winter(), media, attesa], g.is_winter() and absf(media - attesa) < attesa * 0.16)
	for x in [u, v]:
		x.die()


func _prova_plancia() -> void:
	var pl: Plancia = g.hud.bottom
	var home := Data.cell_of(g.buildings.filter(func(q): return q.faction == 0 and q.type_id == "municipio")[0].position)
	var senza: Array = []
	for t in Data.BUILDINGS:
		var spec: String = Data.BUILDINGS[t].get("faction", "")
		if g.find_build_spot(t, home, 4, 30).x < 0:
			continue
		var b := g.place_building(t, g.find_build_spot(t, home, 4, 30), 0, true)
		g.select_entities([b])
		var cmds: Array = g.hud.compute_commands()
		if pl.assegna(cmds).size() != cmds.size():
			senza.append(t + ": caselle")
		for c in cmds:
			if pl._icona_comando(c["id"]) == null:
				senza.append(c["id"])
		if Plancia.icona_di(t, 0) == null and Data.allowed_for(Data.BUILDINGS[t], 0):
			senza.append(t + ": icona")
		b.die()
	for u in Data.UNITS.keys().filter(func(t): return not Data.UNITS[t].has("ribelle")):
		if Plancia.icona_di(u, 0) == null and Data.allowed_for(Data.UNITS[u], 0):
			senza.append(u + ": ritratto")
	_check("ogni comando ha casella e icona %s" % [senza], senza.is_empty())

	var ws: Array = g.units.filter(func(u): return u.faction == 0 and u.is_worker()).slice(0, 3)
	g.select_entities(ws)
	var cw: Array = g.hud.compute_commands()
	_check("villici: ogni comando ha una casella", pl.assegna(cw).size() == cw.size())
	g.factions[0]["res"]["legno"] = 500.0
	await _wait(0.4)
	await _click_screen(_zona("cmd:build:casa"), false, MOUSE_BUTTON_LEFT)
	_check("clic sulla casella: si piazza la casa", g.placing == "casa")
	await _key(KEY_ESCAPE)
	g.select_entities(ws)
	await _wait(0.3)
	await _click_screen(_zona("uno:%d" % ws[1].sid), true, MOUSE_BUTTON_LEFT)
	_check("Maiusc+clic su una scheda la toglie", g.selected.size() == 2 and not ws[1] in g.selected)
	g.select_entities(ws)
	await _wait(0.3)
	await _click_screen(_zona("uno:%d" % ws[1].sid), false, MOUSE_BUTTON_LEFT)
	_check("clic su una scheda seleziona solo lei", g.selected == [ws[1]])
	g.select_entities(ws)
	g._group_key(4, true, false)
	g.select_entities([])
	await _wait(0.3)
	await _click_screen(_zona("gruppo:4"), false, MOUSE_BUTTON_LEFT)
	_check("clic sulla linguetta richiama il gruppo", g.selected.size() == 3)
	await _click_screen(_zona("tasto:municipio"), false, MOUSE_BUTTON_LEFT)
	_check("pulsante del municipio", g.sel_own_building() != null and g.sel_own_building().type_id == "municipio")

	# coda: si toglie proprio la voce cliccata, le risorse tornano, e il resto prosegue
	var tc: Building = g.sel_own_building()
	while not tc.queue.is_empty():
		g.cancel_train(tc)
	g.factions[0]["res"]["cibo"] = 1000.0
	g.factions[0]["res"]["legno"] = 1000.0
	g.train_many([tc], "villico", 3)
	g.start_tech(tc, "gerla")
	var in_coda: int = tc.queue.size()
	await _wait(0.4)
	var cibo: float = g.factions[0]["res"]["cibo"]
	await _click_screen(_zona("coda:3"), false, MOUSE_BUTTON_LEFT)
	await _wait(0.2)
	_check("clic sulla coda: tolta la ricerca, risorse restituite", in_coda == 4 and tc.queue == ["villico", "villico", "villico"] and g.factions[0]["res"]["cibo"] >= cibo + 149.0)
	await _click_screen(_zona("coda:0"), false, MOUSE_BUTTON_LEFT)
	await _wait(0.1)
	_check("clic sulla prima voce: la seguente riparte da zero", tc.queue.size() == 2 and tc.train_t < 1.0)
	# quadro del regno
	g.select_entities(ws)
	g.issue({"k": "stop", "ids": g._ids(ws)})
	g.select_entities([])
	await _wait(0.6)
	await _click_screen(_zona("uno:lavoro"), false, MOUSE_BUTTON_LEFT)
	_check("quadro del regno: clic su chi è senza lavoro", not g.selected.is_empty() and g.selected.all(func(u): return u.is_worker() and u.is_idle()))
	# esercito: metà e feriti
	var us: Array = []
	for i in 6:
		us.append(g.spawn_unit(["milizia", "arciere"][i % 2], 0, tc.position + Vector2(i * 24 - 60, 110)))
	us[0].hp = 5.0
	g.select_entities(us)
	await _wait(0.3)
	await _click_screen(_zona("scegli:feriti"), false, MOUSE_BUTTON_LEFT)
	_check("pulsante Feriti", g.selected == [us[0]])
	g.select_entities(us)
	await _wait(0.3)
	await _click_screen(_zona("scegli:meta"), false, MOUSE_BUTTON_LEFT)
	_check("pulsante Metà: metà di ogni tipo", g.selected.size() == 4 and g.selected.filter(func(u): return u.type_id == "arciere").size() == 2)
	for u in us:
		u.die()
	# ogni popolo ha tutte le sue immagini
	var mancano: Array = []
	for n in 4:
		for q in ["cornice", "fondo", "stemma", "barra", "neve", "foglie", "fiori"]:
			if Plancia.icona("%s_%d" % [q, n]) == null:
				mancano.append("%s_%d" % [q, n])
	_check("cornici dei quattro popoli complete %s" % [mancano], mancano.is_empty())


func _zona(id: String) -> Vector2:
	for z in g.hud.bottom.zone:
		if z["id"] == id:
			return g.hud.bottom.global_position + z["r"].get_center()
	return Vector2(5, 895)


## Il primo angolo da cui n edifici uguali stanno in fila.
func _posto_fila(t: String, vicino: Vector2i, n: int, passo: Vector2i) -> Vector2i:
	for c in g.cells_around(vicino, 14):
		if range(n).all(func(i): return g.can_place(t, c + passo * i) and g.raggiunte.has(c + passo * i)):
			return c
	return vicino


## Il prato libero e raggiungibile più vicino, con un giro di caselle libere attorno.
func _prato(p: Vector2) -> Vector2:
	var g := Game.inst
	for c in g.cells_around(Data.cell_of(p), 6):
		if g.raggiunte.has(c) and g.cells_around(c, 1).all(func(q): return g.libera(q)):
			return Data.cell_center(c)
	return p


## La casella più vicina, oltre una certa distanza, con attorno prato libero (con ry > 1 anche con alberi).
func _spiazzo(da: Vector2i, rx: int, ry: int, lontano: int) -> Vector2i:
	var g := Game.inst
	for c in g.cells_around(da, 60):
		if Vector2(c - da).length() < lontano:
			continue
		var ok := true
		for y in range(-ry, ry + 1):
			for x in range(-rx, rx + 1):
				var n: Vector2i = c + Vector2i(x, y)
				var o = g.occ[n.y * Game.W + n.x] if g.in_bounds(n) else null
				if not g.in_bounds(n) or g.terrain_at(n) != Data.T.GRASS or g.borgo[n.y * Game.W + n.x] != 0 or not (o == null or (ry > 1 and o is ResourceNode)):
					ok = false
		if ok and g._strada(g.nearest_walkable(da + Vector2i(0, 3), 8), c) > 0.0:
			return c
	return da


## Novità della tappa 13: mappe a scelta, borghi, più avversari, bosco che finisce.
func _tappa13() -> void:
	_check("la mappa è quella chiesta", Mappa.dati()["id"] == Mappa.richiesta(Game.cfg)[0] and g.terrain.size() == Game.W * Game.H)
	_check("ci sono i borghi", g.borghi.size() >= 2)
	var b: Borgo = g.borghi[0]
	for u in g.units.duplicate():
		if u.position.distance_to(b.position) < 20.0 * Data.TILE:
			u.die()
	_check("un borgo parte neutrale", b.faction == Data.NEUTRALI)
	_check("nel borgo non si costruisce", not g.can_place("casa", b.angolo + Vector2i(3, 3)))
	var qui := g.approach_point(b, b.position + Vector2(0, 400), 0)
	for i in 3:
		g.spawn_unit("milizia", 0, qui + Vector2(i * 8, 0))
	await _wait(Data.BORGO_TEMPO + 3.0)
	_check("tre soldati prendono il borgo", b.faction == 0)
	var prima: float = g.factions[0]["res"][b.rendita]
	for u in g.units:
		if u.faction == 0 and u.is_worker():
			u.cmd_stop()
	await _wait(3.0)
	_check("il borgo rende", g.factions[0]["res"][b.rendita] > prima or g.is_winter())
	g.center_on(b.position)
	await _wait(0.6)
	g.select_entities([b])
	await _wait(0.3)
	_check("il borgo si seleziona", b in g.selected and g.active_buildings().size() == 1)
	var albero: ResourceNode = null
	for r in g.resources:
		if r.res_type == "legno":
			albero = r
			break
	var c := albero.cell
	albero.harvest(10000.0)
	await _wait(0.3)
	_check("un albero abbattuto lascia la casella libera", g.occ[c.y * Game.W + c.x] == null and g.walkable(c))
	_check("la risorsa più vicina è quella giusta", _vicina_giusta())
	if Data.NEUTRALI > 2:
		g.factions[Data.NEUTRALI - 1]["resigned"] = true
		await _wait(1.6)
		_check("chi si arrende esce e la partita continua", not g.game_over and not g.units.any(func(u): return u.faction == Data.NEUTRALI - 1))


func _vicina_giusta() -> bool:
	var p := Data.cell_center(g.base_cells[0])
	var meglio := INF
	for r in g.resources:
		if r.res_type == "legno" and g.has_free_side(r.cell):
			meglio = minf(meglio, r.position.distance_to(p))
	var n = g.find_resource_near("legno", p, 40.0 * Data.TILE, [])
	return n != null and is_equal_approx(n.position.distance_to(p), meglio)


## Tappa 15.3: distruggere con conferma e recupero, unità ben distanziate.
func _tappa153() -> void:
	var res: Dictionary = g.factions[0]["res"]
	var posto: Vector2i = g.find_build_spot("caserma", g.base_cells[0], 6, 30)
	var b := g.place_building("caserma", posto, 0, true)
	res["cibo"] += 500.0
	g.train_many([b], "milizia", 2)
	g.select_entities([b])
	g.hud.refresh_commands_now()
	_check("il pulsante Distruggi c'è", g.hud.current_commands.any(func(c): return c["id"] == "delete"))
	var prima: Dictionary = res.duplicate()
	g.execute_command("delete", false)
	await _ticks()
	_check("un clic solo non distrugge", Game.alive(b) and g.conferma_attiva())
	await _key(KEY_BACKSPACE)
	await _ticks()
	_check("il secondo comando distrugge", not Game.alive(b))
	var legno: float = float(Data.BUILDINGS["caserma"]["cost"]["legno"]) * 0.1
	_check("torna il 10%% dei materiali (%.1f)" % (res["legno"] - prima["legno"]), absf(res["legno"] - prima["legno"] - legno) < 1.0)
	_check("torna per intero ciò che era in coda", res["cibo"] - prima["cibo"] > float(Data.UNITS["milizia"]["cost"]["cibo"]) * 2.0 - 1.0)
	var cantiere := g.place_building("casa", g.find_build_spot("casa", g.base_cells[0], 6, 30), 0, false)
	g.select_entities([cantiere])
	g.hud.refresh_commands_now()
	_check("anche un cantiere si può distruggere", g.hud.current_commands.any(func(c): return c["id"] == "delete"))
	cantiere.die()
	# musica: finito un brano ne parte sempre un altro, diverso
	var sfx: Sfx = g.hud.sfx
	var sentiti: Array = []
	var peste: bool = g.eventi.stato[0]["peste"]
	g.eventi.stato[0]["peste"] = false
	for i in 6:
		sfx._battaglia = 0.0
		sfx._pausa = 0.0
		sfx.brano = sfx._brano_giusto()
		sentiti.append(sfx.brano)
		sfx._fine_brano(sfx._attivo)
	g.eventi.stato[0]["peste"] = peste
	_check("la musica non si ferma e non si ripete subito %s" % [sentiti], not "" in sentiti and range(5).all(func(i): return sentiti[i] != sentiti[i + 1]) and Sfx.RESPIRO < 3.0)
	var lunghi := range(1, 13).filter(func(i): return ResourceLoader.exists(Sfx.CARTELLA % ("partita_%d" % i)) and load(Sfx.CARTELLA % ("partita_%d" % i)).get_length() > 200.0)
	_check("ci sono i dodici brani lunghi (%d)" % lunghi.size(), lunghi.size() == 12)
	var versioni := range(6).map(func(_i): return sfx._versione("battaglia"))
	_check("la battaglia cambia brano %s" % [versioni], range(5).all(func(i): return versioni[i] != versioni[i + 1]))
	_check("niente brani d'inverno d'estate", sfx._stona("partita_7") == (g.season() == 1) and not sfx._stona("tema_7"))
	# clic destro: la fonte si illumina per un secondo
	var fonte = g.find_resource_near("legno", g.buildings[0].position, 60.0 * Data.TILE, [])
	var vill = g.units.filter(func(u): return u.faction == 0 and u.type_id == "villico" and u.inside == null)
	if fonte != null and not vill.is_empty():
		g.fog.esplora(0, fonte.cell, 6)
		g.select_entities([vill[0]])
		g.overlay.conferma(fonte, Game.SI)
		_check("la fonte scelta col clic destro si illumina", g.overlay.conferme.any(func(c): return c["e"] == fonte))
		await _wait(1.3)
		_check("dopo un secondo si spegne", g.overlay.conferme.is_empty())
	var us: Array = []
	var qui: Vector2 = Data.cell_center(g.nearest_walkable(posto + Vector2i(1, 1), 8))
	for i in 6:
		us.append(g.spawn_unit("milizia", 0, qui))
	await _wait(4.0)
	var minima := INF
	for i in us.size():
		for j in i:
			minima = minf(minima, us[i].position.distance_to(us[j].position))
	_check("sei soldati nello stesso punto si allargano (%.1f)" % minima, minima > 21.0)
	for u in us:
		u.sparisce = true
		u.die()


## Tappa 16: ogni popolo ha i suoi edifici, che a ogni era cambiano e si rinforzano.
func _tappa16() -> void:
	var mancano: Array = []
	var storti := {}
	for t in Data.BUILDINGS:
		if t in ["duomo", "campo"]:
			continue
		var b0: Dictionary = Data.BUILDINGS[t]
		for p in 4:
			if b0.has("only") and int(b0["only"]) != p:
				continue
			for e in range(int(b0["age"]), 5):
				var m := "%s_%d_e%d" % [t, p, e]
				if not Arte.esiste(m) or not Arte.esiste(m + "_n"):
					mancano.append(m)
					continue
				var im: Image = Arte.immagine(m)
				var giu := 0
				for y in range(im.get_height() - 1, 0, -1):
					if range(0, im.get_width(), 2).any(func(x): return im.get_pixel(x, y).a > 0.8):
						giu = y
						break
				var fuori: float = giu - float(Arte.punti(m)[1]) - int(b0["size"]) * 16.0
				if fuori > 8.0 or fuori < -34.0:  # davanti può restare un cortile vuoto, ma niente deve sporgere
					storti[m] = snappedf(fuori, 0.1)
	_check("ogni edificio ha il disegno di ogni popolo ed era %s" % [mancano], mancano.is_empty())
	_check("i disegni delle ere poggiano sulle loro caselle %s" % storti, storti.is_empty())
	var prima: int = g.factions[0]["age"]
	g.factions[0]["age"] = 1
	var posto: Vector2i = g.find_build_spot("caserma", g.base_cells[0], 6, 30)
	var b := g.place_building("caserma", posto, 0, true)
	b.hp = b.max_hp * 0.5
	var viste := {b.sprite_name(): true}
	for i in 3:
		g.complete_age_up(b)
		viste[b.sprite_name()] = true
	var atteso := roundf(float(Data.BUILDINGS["caserma"]["hp"]) * (1.0 + Data.TEMPRA_ERA * 3))
	_check("l'edificio cambia aspetto a ogni era %s" % [viste.keys()], viste.size() == 4)
	_check("a ogni era resiste di più (%d) e le ferite restano" % b.max_hp, b.max_hp == atteso and absf(b.hp / b.max_hp - 0.5) < 0.01)
	var c2: Vector2i = g.find_build_spot("fucina", g.base_cells[0], 6, 30)
	var n := g.place_building("fucina", c2, 0, true)
	_check("chi si costruisce tardi nasce già rinforzato", n.max_hp == roundf(float(Data.BUILDINGS["fucina"]["hp"]) * (1.0 + Data.TEMPRA_ERA * 2)))
	b.die()
	n.die()
	g.factions[0]["age"] = prima
	for q in g.buildings:
		q.rinnova()
	await _ticks()


## Tappa 17: ogni popolo veste le sue unità a modo suo.
func _tappa17() -> void:
	var uguali: Array = []
	var fuori: Array = []
	for t in ["villico", "milizia", "lanciere", "arciere", "cavaliere", "frate", "esploratore", "ariete", "bombarda", "sci_milizia", "sci_lanciere", "sci_arciere",
			"legno", "scavo", "campo", "raccolta", "caccia", "pesca", "costruisce", "legname", "formaggio", "sale", "vino",
			"porta", "porta_cibo", "porta_legno", "porta_pietra", "porta_argento", "porta_sale", "porta_vino", "porta_legname", "porta_formaggio"]:
		for pre in ["u_", "morte_"]:
			var nome: String = t
			if Arte.esiste("lavoro_%s_0" % t):
				if pre == "u_":
					continue
				nome = "lavoro_" + t
			elif pre == "morte_":
				nome = "morte_" + t
			var viste := {}
			for q in 4:
				var im := Arte.immagine("%s%s_%d" % ["u_" if pre == "u_" else "", nome, q])
				viste[hash(im.get_data())] = true
				for r in Arte.punti_figura(nome, q)[5]:
					if not Rect2i(Vector2i.ZERO, im.get_size()).encloses(Rect2i(r[0], r[1], r[2], r[3])) or im.get_region(Rect2i(r[0], r[1], r[2], r[3])).is_invisible():
						fuori.append("%s_%d" % [nome, q])
						break
			if viste.size() < 4:
				uguali.append(nome)
	_check("ogni unità, lavoro e caduta ha quattro disegni diversi %s" % [uguali], uguali.is_empty())
	_check("ogni fotogramma sta nel suo foglio e non è vuoto %s" % [fuori], fuori.is_empty())
	_check("i neutrali usano ancora il foglio comune", Arte.punti_figura("milizia", 4) == Arte.punti("milizia"))


## Stenico, Ossana e Castel Pietra: stanno solo sul Trentino intero, e le loro unità funzionano ovunque.
func _tre_castelli() -> void:
	for id in ["stenico", "ossana", "castelpietra"]:
		if Mappa.ha_luogo(id):
			var l := g.evoca_luogo(id, 0)
			_check("%s compare sulle sue caselle" % id, l != null and l.faction == 0 and l.cells().all(func(c): return g.occ[c.y * Game.W + c.x] == l))
	var p := Data.cell_center(g.nearest_walkable(g.base_cells[0] + Vector2i(0, 8), 8))
	var m := g.spawn_unit("milizia", 0, p)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var a0: float = m.attack_value()
	var cap := g.spawn_unit("capitano", 0, p + Vector2(40, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("vicino al capitano la milizia colpisce più forte", is_equal_approx(m.attack_value(), a0 * 1.2) and cap._guida() == 1.0)
	var fab := g.spawn_unit("fabbro", 0, p + Vector2(20, 20))
	var ar := g.spawn_unit("ariete", 0, p + Vector2(60, 20))
	ar.hp = ar.max_hp * 0.5
	var h0: float = ar.hp
	var su := 0.0  # solo le salite: se qualcuno lo colpisce intanto, la prova vale lo stesso
	for i in 14:
		await _wait(0.25)
		su += maxf(0.0, ar.hp - h0)
		h0 = ar.hp
	_check("il fabbro ripara l'ariete vicino", su > 10.0)
	_check("il fabbro non costruisce e non raccoglie", not fab.builds() and not fab.can_gather("legno") and fab.sa_riparare())
	var casa: Building = g.buildings.filter(func(b): return b.faction == 0 and b.type_id == "municipio" and b.built and not b.dead)[0]
	for r in g.factions[0]["res"]:
		g.factions[0]["res"][r] = 5000.0
	casa.hp = casa.max_hp * 0.8
	g._order([fab], "repair", casa, casa.position, false)
	for i in 30:
		await _wait(1.0)
		if casa.hp >= casa.max_hp:
			break
	_check("il fabbro ripara un edificio", casa.hp > casa.max_hp * 0.85)
	var mon := g.spawn_unit("montanaro", 0, p)
	_check("il montanaro non sente neve e ghiaioni", mon.d["alpine"] and g.speed_mult(mon.position, true) >= g.speed_mult(mon.position))
	for u in [m, cap, fab, ar, mon]:
		u.sparisce = true
		u.die()


## Il castello di Rovereto e la sua unità; un luogo storico che arriva a partita iniziata e si salva.
func _rovereto() -> void:
	if not Mappa.ha_luogo("rovereto"):
		_check("dove Rovereto non c'è, il castello non compare", g.evoca_luogo("rovereto", 0) == null)
		return
	var n := g.luoghi.size()
	var gia := g.luoghi.any(func(x): return x.type_id == "rovereto")
	var l := g.evoca_luogo("rovereto", 0)
	_check("il castello di Rovereto compare ed è di chi lo chiama", l != null and l.faction == 0 and g.luoghi.size() == (n if gia else n + 1))
	if l == null:
		return
	_check("chiamarlo due volte non lo raddoppia", g.evoca_luogo("rovereto", 0) == l and g.luoghi.count(l) == 1)
	_check("sta sulle sue caselle", l.cells().all(func(c): return g.occ[c.y * Game.W + c.x] == l and not g.walkable(c)) and l.cells().size() == 42)
	var citta: Array = Mappa.dati()["borghi"].filter(func(v): return v[0] == "Rovereto")
	_check("accanto alla sua città", citta.size() == 1 and Vector2(int(citta[0][1]) - l.angolo.x, int(citta[0][2]) - l.angolo.y).length() < 12.0)
	_check("addestra il bombardiere", l.d["trains"] == ["bombardiere"] and Data.UNITS["bombardiere"]["site"] == "rovereto")
	await _prova_salvataggio()
	_check("dopo la ripresa il castello è ancora suo", l.faction == 0 and g.luoghi.has(l))
	# come alla ripresa vera, quando la scena nuova non lo conosce ancora
	var s := Salvataggio.stato(g)
	var h := g.state_hash()
	if not gia:
		var posto := l.get_index()
		g.luoghi.erase(l)
		g.by_id.erase(l.sid)
		for c in l.cells():
			g.occ[c.y * Game.W + c.x] = null
		l.get_parent().remove_child(l)
		l.queue_free()
		Salvataggio.applica(g, s)
		l = g.luoghi[-1]
		_check("la ripresa rifà il castello arrivato dopo", l.type_id == "rovereto" and l.faction == 0 and g.state_hash() == h and l.get_index() == posto)
	# il fuoco: prende i nemici vicini, non i propri
	var p := _prato(Data.cell_center(g.nearest_walkable(l.angolo + Vector2i(3, 8), 8)))
	var b := g.spawn_unit("bombardiere", 0, p)
	var a := g.spawn_unit("milizia", 1, p + Vector2(60, 0))
	var v := g.spawn_unit("milizia", 1, p + Vector2(80, 0))
	var mio := g.spawn_unit("milizia", 0, p + Vector2(70, 12))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var vite := [a.hp, v.hp, mio.hp]
	b._strike(a)
	_check("la pignatta colpisce il bersaglio e chi gli sta attorno", a.hp < vite[0] and v.hp < vite[1] and vite[0] - a.hp > vite[1] - v.hp)
	_check("ma non i propri soldati", mio.hp == vite[2])
	for u in [a, v, mio, b]:
		u.sparisce = true
		u.die()


## Correzioni della tappa 15: si clicca ciò che si vede, e ogni edificio sta sulle sue caselle.
func _tappa15() -> void:
	var intero := Keys.intero
	for t in [KEY_ENTER, KEY_F11]:
		var era := Game.a_schermo_intero()
		var ev := InputEventKey.new()
		ev.keycode = t
		ev.pressed = true
		Input.parse_input_event(ev)
		for i in 20:
			await get_tree().process_frame
		_check("%s cambia fra schermo intero e finestra" % Keys.key_name(t), Game.a_schermo_intero() != era)
	Keys.intero = intero
	var tutti := {}
	for t in Data.BUILDINGS:
		if t == "duomo" or not Arte.esiste("%s_%d" % [t, Data.popoli[0]]):
			continue
		# i bordi del disegno, in basso, devono combaciare col rombo delle caselle
		var im: Image = Arte.immagine("%s_%d" % [t, Data.popoli[0]])
		var giu := 0
		for y in range(im.get_height() - 1, 0, -1):
			if range(im.get_width()).any(func(x): return im.get_pixel(x, y).a > 0.8):
				giu = y
				break
		var fuori: float = giu - float(Arte.punti(t)[1]) - int(Data.BUILDINGS[t]["size"]) * 16.0
		if absf(fuori) > 14.0:
			tutti[t] = fuori
	_check("ogni edificio poggia sulle sue caselle %s" % tutti, tutti.is_empty())
	g.select_entities([])
	var posto: Vector2i = g.find_build_spot("castello", g.base_cells[0], 6, 30)
	var b := g.place_building("caserma", posto + Vector2i(1, 1), 0, true)
	var dietro: Array = []
	for c in [posto, posto + Vector2i(1, 0), posto + Vector2i(2, 0), posto + Vector2i(0, 1)]:
		g.add_resource("legno", c, 100.0)
		dietro.append(g.occ[c.y * Game.W + c.x])
	g.fog.esplora(0, posto, 8)
	var presi := {}
	for y in range(-120, 60, 6):
		for x in range(-110, 110, 6):
			if Arte.tocca(b.sprite_name(), b.modello(), Vector2(x, y)):
				var e = g.entity_at(Arte.INV * (Arte.iso(b.position) + Vector2(x, y)))
				presi[e] = presi.get(e, 0) + 1
	_check("il tetto prende la caserma, non gli alberi dietro", presi.has(b) and not dietro.any(func(r): return presi.has(r)))
	b.die()
	await _ticks()
	for r in dietro:
		g.center_on(r.position)
		await _wait(0.4)
		await _click(_punto_visibile(r))
		_check("un albero si seleziona cliccandolo", g.selected == [r])
	var v := g.spawn_unit("villico", 0, Data.cell_center(posto + Vector2i(3, 4)))
	g.select_entities([v])
	await _click(_punto_visibile(dietro[3]), MOUSE_BUTTON_RIGHT)
	_check("il villico va all'albero cliccato", v.gather_target == dietro[3])
	var nera = g.resources.filter(func(r): return not g.fog.is_explored(r.cell))
	# una chioma già vista può sporgere sul nero, ma ciò che non si è mai visto non risponde
	var svelate: Array = nera.slice(0, 200).filter(func(r):
		var e = g.entity_at(r.position)
		return e is ResourceNode and not g.fog.is_explored(e.cell))
	if not nera.is_empty() and g.entity_at(nera[0].position) != null:
		var e = g.entity_at(nera[0].position)
		print("      sul nero sporge: ", e.type_id, " vista ", g.fog.is_explored(Data.cell_of(e.position)), " distanza ", e.position - nera[0].position)
	_check("nel nero non si seleziona niente di mai visto", svelate.is_empty())
	var tc = g.buildings.filter(func(q): return q.faction == 0 and q.d.has("garrison") and q.built)
	if not tc.is_empty():
		var posti: int = tc[0].garrison_room()
		tc[0].garrison.append(v)
		v.inside = tc[0]
		v.take_damage(999.0, null)
		_check("chi muore al riparo libera il posto", tc[0].garrison_room() == posti)
	for f in Data.NEUTRALI:
		var w := g.spawn_unit("villico", f, Data.cell_center(posto + Vector2i(1, 1)))
		g.eventi.ammala(w)
		_check("la peste colpisce il giocatore %d" % f, w.malato > 0.0)
		w.sparisce = true
		w.die()


## Un punto del disegno di una risorsa che nessun'altra copre.
func _punto_visibile(r: ResourceNode) -> Vector2:
	var qui := Arte.iso(r.position)
	for y in range(-130, 20, 4):
		for x in range(-40, 41, 4):
			var s := qui + Vector2(x, y)
			if r.tocca(s - qui) and not g.resources.any(func(o): return o != r and Arte.iso(o.position).y >= qui.y and o.tocca(s - Arte.iso(o.position))):
				return Arte.INV * s
	return r.position


## I sei errori corretti il 29 dicembre.
func _seibug() -> void:
	var fs: Dictionary = g.factions[0]
	var res: Dictionary = fs["res"]
	for r in res:
		res[r] = 9000.0
	var base: Vector2i = g.base_cells[0]
	var eta: int = fs["age"]
	var tec: Dictionary = fs["techs"].duplicate()
	var in_corso: bool = fs["aging"]
	# 1: il municipio cade durante il passaggio d'era
	fs["age"] = 1
	fs["aging"] = false
	for t in Data.AGE_UP[2]["needs"]:
		g.place_building(t, g.find_build_spot(t, base, 5, 40), 0, true)
	var m := g.place_building("municipio", g.find_build_spot("municipio", base, 5, 45), 0, true)
	var m2 := g.place_building("municipio", g.find_build_spot("municipio", base, 5, 45), 0, true)
	_check("il passaggio d'era parte", g.start_age_up(m) and fs["aging"])
	m.take_damage(999999.0, null)
	_check("caduto il municipio, si può ricominciare", not fs["aging"] and g.start_age_up(m2))
	g.cancel_train(m2, 0, "@eta")
	# 2: cade l'edificio che ricerca
	fs["age"] = 4
	fs["techs"].erase("scure")
	var mz := g.place_building("magazzino", g.find_build_spot("magazzino", base, 5, 40), 0, true)
	_check("la ricerca parte", g.start_tech(mz, "scure"))
	mz.take_damage(999999.0, null)
	_check("caduto l'edificio, la ricerca si può rifare", g.tech_problem(0, "scure") == "")
	fs["age"] = eta
	fs["techs"] = tec
	fs["aging"] = in_corso
	# 3: chi entra al riparo non viene più colpito
	var torre := g.place_building("torre", g.find_build_spot("torre", base, 5, 40), 0, true)
	torre.atk_cd = 9999.0
	var qui: Vector2 = Data.cell_center(g.nearest_walkable(torre.cell + Vector2i(0, 2), 5))
	var v := g.spawn_unit("villico", 0, qui)
	v.max_hp = 500.0
	v.hp = 500.0
	var a := g.spawn_unit("arciere", 1, Data.cell_center(g.nearest_walkable(torre.cell + Vector2i(3, 4), 6)))
	a.max_hp = 9999.0
	a.hp = 9999.0
	a.cmd_attack(v)
	v.cmd_enter(torre)
	for i in 20:
		if v.inside == null:
			await _wait(0.5)
	var vita: float = v.hp
	await _wait(5.0)
	_check("al riparo nessuno lo colpisce", v.inside == torre and v.hp == vita and a.target != v)
	a.sparisce = true
	a.die()
	torre.eject_all(false)
	# 4: riparazione, col clic destro vero
	torre.hp = torre.max_hp - 100.0
	g.center_on(torre.position)
	await get_tree().process_frame
	g.select_entities([v])
	var pietra: float = res["pietra"]
	var mira := torre.position
	for i in 12:  # un punto della torre non coperto da altro
		if g.entity_at(mira) != torre:
			mira = Arte.INV * (Arte.iso(torre.position) + Vector2(0, 8 - i * 8))
	_check("la torre si lascia cliccare", g.entity_at(mira) == torre)
	g._right_click(mira, false)
	await _ticks()
	_check("il villico ripara", v.ripara and v.state_text() == "Ripara")
	await _wait(14.0)
	_check("la torre torna intera (%.0f, %s)" % [torre.hp, v.state_text()], torre.hp == torre.max_hp and not v.ripara and v.state == Unit.S.IDLE)
	var speso: float = pietra - res["pietra"]
	_check("costa metà dei materiali in proporzione (%.1f)" % speso, absf(speso - 125.0 * 0.5 * 100.0 / torre.max_hp) < 0.6)
	torre.hp = torre.max_hp - 100.0
	for r in res:
		res[r] = 0.0
	g._right_click(mira, false)
	await _wait(2.0)
	_check("senza materiali smette", not v.ripara and torre.hp < torre.max_hp - 90.0)
	for r in res:
		res[r] = 9000.0
	# 5: tre caserme nello stesso istante, un posto solo
	var cs: Array = []
	for i in 3:
		cs.append(g.place_building("caserma", g.find_build_spot("caserma", base, 5, 45), 0, true))
	await _ticks()
	var tolte: Array = []
	var tetto: int = mini(fs["cap"], Data.POP_LIMIT)
	while g.units.filter(func(u): return u.faction == 0).size() < tetto - 1:
		tolte.append(g.spawn_unit("villico", 0, qui))
	await _ticks()
	var stanza: int = g.pop_room(0)
	for c in cs:
		g.train_many([c], "milizia", 1)
		c.train_t = c.item_time("milizia") - 0.01
	await _wait(1.0)
	var quanti: int = g.units.filter(func(u): return u.faction == 0).size()
	_check("tre caserme insieme non superano il limite (posti %d, %d su %d)" % [stanza, quanti, tetto], quanti <= maxi(tetto, tetto - stanza))
	for c in cs:
		c.die()
	for u in tolte:
		u.sparisce = true
		u.die()
	# 6: i ribelli di chi è eliminato se ne vanno
	if Data.NEUTRALI > 2:
		g.factions[1]["fuori"] = false
		# il terzo si era arreso in una prova precedente: torna in gioco, così la partita non finisce
		g.factions[2]["fuori"] = false
		g.factions[2]["resigned"] = false
		g.spawn_unit("villico", 2, Data.cell_center(g.nearest_walkable(g.base_cells[2] + Vector2i(0, 6), 6)))
		for i in 10:
			g.spawn_unit("villico", 1, Data.cell_center(g.nearest_walkable(g.base_cells[1] + Vector2i(i, 6), 6)))
		g.eventi.ribellati(1)
		_check("i villici si ribellano", g.eventi.ribelli(1).size() >= 4)
		g.factions[1]["resigned"] = true
		await _wait(5.0)
		_check("eliminato: niente ribelli e niente villici", g.factions[1]["fuori"] and g.eventi.ribelli(1).is_empty() and not g.units.any(func(u): return u.faction == 1))


## I codici segreti (tappa 18), in una partita tutta loro: --inputtest --codici
func _scrivi(testo: String) -> void:
	await _key(KEY_0)
	for ch in testo:
		for pressed in [true, false]:
			var ev := InputEventKey.new()
			ev.unicode = ch.unicode_at(0)
			ev.keycode = OS.find_keycode_from_string(ch.to_upper())
			ev.pressed = pressed
			get_viewport().push_input(ev, true)
	await get_tree().process_frame


func _codice(c: String) -> void:
	await _scrivi(c)
	await _key(KEY_ENTER)
	await _ticks(4)


func _scade(nome: String) -> void:
	g.trucchi.stato[nome] = g.game_time + 0.1
	await _wait(0.4)


func _di(f: int, tipo: String) -> Array:
	return g.units.filter(func(u): return u.faction == f and u.type_id == tipo and not u.dead)


func _codici() -> void:
	var fs: Dictionary = g.factions[0]
	var casa: Building = g.buildings.filter(func(b): return b.faction == 0 and b.type_id == "municipio")[0]
	var suo: Building = g.buildings.filter(func(b): return b.faction == 1 and b.type_id == "municipio")[0]
	var qui: Vector2 = casa.position + Vector2(0, 200)
	for a in g.ais:
		a.set_physics_process(false)
	_check("senza codici non c'è niente da salvare", g.trucchi.stato.is_empty())

	# la casella
	await _scrivi("Q")
	var cas: CasellaCodici = null
	for c in g.get_children():
		if c is CasellaCodici:
			cas = c
	_check("il tasto 0 apre la casella e lo zero non ci finisce dentro", cas != null and cas.riga.text == "Q")
	_check("mentre si scrive i tasti del gioco non rispondono", g.placing == "" and not g.paused)
	cas.conferma()
	_check("un codice sbagliato viene segnalato", cas.esito.text.begins_with("Questo codice non esiste") and CasellaCodici.aperta)
	await _key(KEY_ESCAPE)
	await _ticks()
	_check("Esc chiude la casella e basta", not CasellaCodici.aperta and not g.paused and g.trucchi.stato.is_empty())
	for c in Trucchi.CODICI:
		if Trucchi.riconosci(" " + c.to_upper() + " ") != c:
			_check("maiuscole e spazi non contano: " + c, false)
	_check("i codici sono 21", Trucchi.CODICI.size() == 21)

	# risorse
	fs["res"]["legno"] = 123.0
	await _codice("chiaraVIVAIOgrosso")
	_check("legno infinito", fs["res"]["legno"] == Trucchi.INFINITO and fs["res"]["argento"] < 9000.0 and g.trucchi.infinita(0, "legno"))
	_check("il riquadro dice quanto manca", g.trucchi.righe().size() == 1 and "5:00" in g.trucchi.righe()[0] or "4:59" in g.trucchi.righe()[0])
	await _codice("Gretacucinaaltop")
	_check("cibo infinito", fs["res"]["cibo"] == Trucchi.INFINITO)
	await _codice("Zambocapodanno")
	_check("argento infinito", fs["res"]["argento"] == Trucchi.INFINITO)
	await _codice("Cipollotti666")
	_check("tutte le risorse infinite", fs["res"].values().all(func(v): return v == Trucchi.INFINITO))
	_check("il nemico non ne ha", g.factions[1]["res"]["legno"] < 9000.0)
	for r in g.trucchi.stato["scorte"]:
		g.trucchi.stato["scorte"][r][0] = g.game_time + 0.1
	await _wait(0.4)
	_check("alla fine torna quello che c'era prima", fs["res"]["legno"] == 123.0 and not g.trucchi.stato.has("scorte"))

	# inverno
	await _codice("Anitababywhite")
	_check("inverno perenne", g.is_winter())
	await _scade("inverno")
	_check("l'inverno finisce", not g.is_winter())

	# ballo
	await _codice("Rechdance")
	var v: Unit = _di(0, "villico")[0]
	_check("i villici ballano", v._gesto() == "lavoro_balla" and v._figura("lavoro_balla")[0] == "lavoro_balla" and Arte.esiste("lavoro_balla_%d" % Data.popoli[0]))
	v.cmd_move(v.position + Vector2(200, 0))
	var p0 := v.position
	await _wait(0.6)
	_check("chi balla non si muove", v.position == p0)
	await _scade("ballo")
	await _wait(0.6)
	_check("poi torna a camminare", v.position != p0 and v._gesto() != "lavoro_balla")

	# nessun ostacolo
	await _codice("grOSS")
	var roccia := Vector2i(-1, -1)
	for r in range(4, 90):
		for x in range(-r, r + 1):
			for c in [Data.cell_of(casa.position) + Vector2i(x, -r), Data.cell_of(casa.position) + Vector2i(x, r)]:
				if roccia.x < 0 and g.in_bounds(c) and g.terrain_at(c) == Data.T.ROCK and g.dentro[c.y * Game.W + c.x] != 0:
					roccia = c
	var su := g.spawn_unit("cavaliere", 0, Data.cell_center(roccia) + Vector2(120, 120))
	su.cmd_move(Data.cell_center(roccia))
	await _wait(3.0)
	_check("si sale sulla montagna", Data.cell_of(su.position) == roccia)
	var tetto := g.spawn_unit("milizia", 0, qui)
	tetto.cmd_move(casa.position)
	await _wait(4.0)
	_check("si sale sugli edifici", casa.cells().has(Data.cell_of(tetto.position)))
	for i in 40:
		tetto._sali()
	_check("chi è sul tetto si vede sopra", tetto.alzata > 50.0 and tetto.z_index == 1)
	await _scade("scala")
	_check("alla fine si scende dove si può stare", not g.grids[0].is_point_solid(Data.cell_of(su.position)) and not casa.cells().has(Data.cell_of(tetto.position)))
	su.cmd_move(su.position + Vector2(64, 0))
	await _wait(0.5)

	# cavalieri
	var n := _di(0, "villico").size()
	var cav := _di(0, "cavaliere").size()
	await _codice("Liquidpioneer93")
	_check("i villici diventano cavalieri", n > 0 and _di(0, "villico").is_empty() and _di(0, "cavaliere").size() == cav + n)
	_check("i villici nemici restano", not _di(1, "villico").is_empty())

	# Martin
	await _codice("MartinGodOfWar")
	var m: Unit = _di(0, "martin")[0]
	_check("Martin: vita 10000, attacco 800", m.hp == 10000.0 and m.d["atk"] == 800)
	m.position = qui + Vector2(0, 260)
	var bersaglio := g.spawn_unit("cavaliere", 1, m.position + Vector2(150, 0))
	var vicino := g.spawn_unit("cavaliere", 1, m.position + Vector2(170, 10))
	m.cmd_attack(bersaglio)
	await _wait(1.5)
	_check("un colpo di Martin abbatte un cavaliere", not Game.alive(bersaglio))
	_check("la palla di fuoco scoppia e colpisce anche chi sta vicino", not Game.alive(vicino))
	var terzo := g.spawn_unit("cavaliere", 1, m.position + Vector2(160, 0))
	m.cmd_attack(terzo)
	await _wait(3.5)
	_check("poi tocca al laser", m.colpi >= 2 and not Game.alive(terzo))
	_check("Martin non occupa posto nella popolazione", fs["pop"] <= fs["cap"] or fs["pop"] < 100)
	_check("cliccando sul petto si sceglie Martin", g.entity_at(m.position + Arte.INV * Vector2(0, -190)) == m)
	await _codice("MartinGodOfWar")
	var m2: Unit = _di(1, "martin")[0]
	_check("la seconda volta sta col nemico", m2 != null and _di(0, "martin").size() == 1)
	m2.position = qui + Vector2(400, 260)
	var cavia := g.spawn_unit("cavaliere", 0, m2.position + Vector2(140, 0))
	m.position = qui + Vector2(-900, 260)
	await _codice("Anastasiaslavaukraini")
	m2.cmd_attack(cavia)
	await _wait(4.0)
	_check("con Anastasia i suoi colpi non fanno niente (%d colpi, vita %d su %d, %s)" % [m2.colpi, cavia.hp, cavia.max_hp, Data.cell_of(m2.position)], m2.colpi >= 1 and cavia.hp > cavia.max_hp - 60.0)  # un suo colpo ne toglie 800, le frecce di altri poche
	await _scade("fiori")
	await _wait(4.0)
	_check("dopo torna pericoloso", not Game.alive(cavia))
	m2.die()
	m.die()
	await _ticks()
	_check("anche Martin può cadere", _di(0, "martin").is_empty() and _di(1, "martin").is_empty())

	# gatti
	var cervi := g.resources.filter(func(r): return r.kind == "cervi" and not r.dead).size()
	var g1 := g.spawn_unit("cavaliere", 0, qui)
	await _codice("Musacatwoman")
	_check("i cervi diventano gatti (%d)" % cervi, cervi > 0 and _di(0, "gatto").size() == cervi and g.resources.filter(func(r): return r.kind == "cervi" and not r.dead).is_empty())
	await _wait(3.0)
	_check("i gatti si mettono in cammino", _di(0, "gatto").any(func(u): return u.moving))
	g.select_all_military()
	_check("'tutto l'esercito' lascia stare i gatti", g.selected.all(func(u): return u.type_id != "gatto"))
	await _scade("gatti")
	_check("poi ridiventano cervi", _di(0, "gatto").is_empty() and g.resources.filter(func(r): return r.kind == "cervi" and not r.dead).size() > 0)

	# laser
	var mil := g.spawn_unit("milizia", 0, qui + Vector2(0, 150))
	var nem := g.spawn_unit("milizia", 1, qui + Vector2(130, 150))
	var amico := g.spawn_unit("milizia", 0, qui + Vector2(60, 150))
	nem.hp = 400.0
	await _codice("LaserLoris")
	await _wait(2.0)
	_check("i laser dei miliziani colpiscono i nemici", not Game.alive(nem) or nem.hp < 400.0)
	_check("e anche i tuoi", not Game.alive(amico) or amico.hp < amico.max_hp)
	await _scade("laser")
	_check("i laser finiscono", not g.trucchi.attivo("laser"))
	for u in _di(1, "milizia"):
		u.die()

	# lite
	var a1 := g.spawn_unit("milizia", 1, suo.position + Vector2(0, 200))
	var a2 := g.spawn_unit("milizia", 1, suo.position + Vector2(30, 200))
	await _codice("Leopoldox")
	await _wait(5.0)
	_check("i nemici si combattono fra loro", not Game.alive(a1) or not Game.alive(a2) or a1.hp < a1.max_hp or a2.hp < a2.max_hp)
	await _scade("lite")
	await _wait(0.5)
	_check("poi fanno pace", not _di(1, "milizia").any(func(u): return Game.alive(u.target) and u.target.faction == 1))

	# case
	g.place_building("casa", g.find_build_spot("casa", Data.cell_of(suo.position), 5, 20), 1, true)
	await _ticks()
	await _codice("Isabellaswing")
	_check("le case avversarie diventano tue", not g.buildings.any(func(b): return b.type_id == "casa" and b.faction == 1 and not b.dead))

	# ere
	await _codice("Alviseviateatro")
	var mori := g.borghi.filter(func(b): return b.d["name"] == "Mori")
	if mori.is_empty():
		_check("senza Mori non succede niente", g.age(0) == 1)
	else:
		_check("Mori è tuo e si passa di era", mori[0].faction == 0 and g.age(0) == 2)
	await _codice("Perghemjack")
	var nomi := g.borghi.filter(func(b): return b.d["name"] == "Nomi")
	if nomi.is_empty():
		_check("senza Nomi non succede niente", _di(0, "cav_oro").is_empty())
	else:
		_check("Nomi è tuo, 10 stalle e 50 cavalieri d'oro", nomi[0].faction == 0 and _di(0, "cav_oro").size() == 50 and g.buildings.filter(func(b): return b.faction == 0 and b.type_id == "stalla").size() == 10)
		_check("i cavalieri d'oro hanno il doppio di vita e attacco", Data.UNITS["cav_oro"]["hp"] == Data.UNITS["cavaliere"]["hp"] * 2 and Data.UNITS["cav_oro"]["atk"] == Data.UNITS["cavaliere"]["atk"] * 2)
	await _codice("Patroclotech")
	_check("ultima era e tutte le ricerche", g.age(0) == 4 and Data.TECHS.keys().all(func(t): return not Data.allowed_for(Data.TECHS[t], 0) or g.tech_known(0, t)))
	_check("il nemico resta dov'era", g.age(1) == 1)
	await _codice("Olloseiunmito")
	if Mappa.ha_luogo("rovereto"):
		_check("il castello di Rovereto è tuo", g.luoghi.any(func(l): return l.type_id == "rovereto" and l.faction == 0))
	else:
		_check("dove Rovereto non c'è arriva solo un messaggio", not g.luoghi.any(func(l): return l.type_id == "rovereto"))

	# Duomo di Milano
	await _codice("BonaMILANESE")
	_check("il municipio diventa il Duomo di Milano", casa.milano and casa.modello().begins_with("milano") and Arte.esiste(casa.modello()) and casa.hp == casa.max_hp)
	for r in fs["res"]:
		fs["res"][r] = 90000.0
	g.select_entities([casa])
	var ids := {}
	for pag in 2:
		var cc: Array = g.hud.compute_commands()
		for c in cc:
			if c["id"].begins_with("train:") or c["id"].begins_with("t:") or Data.UNITS.has(c["id"].get_slice(":", 1)):
				ids[c["id"].get_slice(":", 1)] = true
		g.execute_command("pagina", false)
	_check("le due pagine mostrano tutte le unità (%d)" % ids.size(), Data.MILANO["trains"].all(func(t): return ids.has(t)))
	var mancano: Array = []
	fs["cap"] = 100
	for t in Data.MILANO["trains"]:
		var prima: int = casa.queue.size()
		g.issue({"k": "train", "ids": [casa.sid], "u": t, "n": 1})
		await _ticks(3)
		if casa.queue.size() != prima + 1:
			mancano.append(t)
		while not casa.queue.is_empty():
			g.cancel_train(casa)
	_check("il Duomo addestra ogni unità; non riuscite: %s" % [mancano], mancano.is_empty())

	# salvataggio con codici attivi
	await _codice("Anitababywhite")
	await _codice("Cipollotti666")
	var s: Dictionary = Salvataggio.stato(g)
	_check("i codici attivi entrano nel salvataggio", s["trucchi"].has("inverno") and s["trucchi"].has("scorte") and var_to_bytes(s).size() > 0)

	await _prova_salvataggio()
	casa = g.buildings.filter(func(b): return b.faction == 0 and b.type_id == "municipio")[0]
	suo = g.buildings.filter(func(b): return b.faction == 1 and b.type_id == "municipio")[0]
	_check("dopo la ripresa Duomo, inverno e risorse infinite ci sono ancora", casa.milano and casa.d["name"] == "Duomo di Milano" and casa.max_hp == casa.vita_piena() and g.is_winter() and g.trucchi.infinita(0, "sale"))

	# Pegaso e sacrificio
	for b in g.buildings:  # con più avversari Pegaso va dal più vicino
		if b.type_id == "municipio" and b.faction != 0 and b.position.distance_to(casa.position) < suo.position.distance_to(casa.position):
			suo = b
	var guardia := g.spawn_unit("milizia", 1, suo.position + Vector2(0, 150))
	await _codice("Sosipower")
	await _wait(2.5)
	_check("Pegaso lascia il municipio a 1 di vita", Game.alive(suo) and suo.hp <= 1.0)
	_check("i fulmini colpiscono le unità intorno", not Game.alive(guardia))
	await _wait(9.0)
	_check("poi il temporale finisce", not g.trucchi.stato.has("fulmini"))
	g.spawn_unit("villico", 0, qui)
	await _codice("ValentinaAI")
	_check("cadono tutti gli edifici avversari e i tuoi villici", _di(0, "villico").is_empty() and not g.buildings.any(func(b): return b.faction == 1 and not b.dead))
	await _wait(2.0)
