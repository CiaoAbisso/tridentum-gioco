class_name Overlay
extends Node2D
## Rettangolo di selezione, sagoma dell'edificio da piazzare, punti di raccolta.


var sagome: Node2D  # contorno di risorse e luoghi scelti, sopra a tutto: anche nel bosco fitto si vede quale


func _ready() -> void:
	sagome = Node2D.new()
	sagome.material = Arte.contorno()
	sagome.draw.connect(_contorni)
	add_child(sagome)


const CONFERMA := 1.0
var conferme: Array = []  # {"e", "t", "col"}: chi ha appena ricevuto un ordine con il clic destro si illumina


## Il comando è arrivato: il bersaglio si accende per un secondo.
func conferma(e, col: Color) -> void:
	conferme = conferme.filter(func(c): return Game.alive(c["e"]) and c["e"] != e)
	conferme.append({"e": e, "t": CONFERMA, "col": col})


## Due lampi, poi svanisce.
static func _luce_conferma(c: Dictionary) -> Color:
	var q: float = c["t"] / CONFERMA
	return Color(c["col"], minf(1.0, q * 3.0) * (0.65 + 0.35 * cos((1.0 - q) * TAU * 2.0)))


func _contorni() -> void:
	for e in Game.inst.selected:
		if Game.alive(e) and e.visible:
			_contorno(e, Color.WHITE, false)
	for c in conferme:
		if Game.alive(c["e"]) and c["e"].visible:
			_contorno(c["e"], _luce_conferma(c), true)


## tutti: anche gli edifici comuni, che da selezionati hanno già il loro bordo.
func _contorno(e, col: Color, tutti: bool) -> void:
	if e is Borgo:
		for k in e.case_mie:
			var q := Arte.punti(k.disegno)
			sagome.draw_texture(Arte.tex(k.disegno + ("_n" if Game.inst.neve else "")), Vector2(-q[0], -q[1]).round() + Arte.iso(k.position).round(), col)
		return
	var nome := ""
	var modello := ""
	if e is ResourceNode and e.kind != "pesce":
		nome = e.sprite_name()
		modello = e.modello()
	elif e is Luogo:
		nome = e.sprite_name()
		modello = e.modello()
	elif e is Building and e.built and (tutti or e.grande()):
		nome = e.sprite_name()
		modello = e.modello()
	if nome != "":
		var p := Arte.punti(modello)
		sagome.draw_texture(Arte.tex(nome), Vector2(-p[0], -p[1]).round() + Arte.iso(e.position).round(), col)


func _process(delta: float) -> void:
	for c in conferme:
		c["t"] -= delta
	conferme = conferme.filter(func(c): return c["t"] > 0.0 and Game.alive(c["e"]))
	queue_redraw()
	sagome.queue_redraw()


## Pesci, unità e cantieri non hanno una sagoma da seguire: un ovale o il rombo delle caselle.
func _conferme_a_terra() -> void:
	for c in conferme:
		var e = c["e"]
		if not Game.alive(e) or not e.visible:
			continue
		if e is Building:
			if not e.built:
				_rombo(e.rect().grow(3), Color(0, 0, 0, 0), _luce_conferma(c), 3.0)
		elif e is Unit or e.kind == "pesce":
			var r: float = (e.radius + 5.0) * 1.4 if e is Unit else 23.0
			var giro := PackedVector2Array()
			for i in 33:
				giro.append(Arte.iso(e.position) + Vector2(cos(i * TAU / 32.0) * r, sin(i * TAU / 32.0) * r * 0.5))
			draw_polyline(giro, _luce_conferma(c), 3.0)


func _draw() -> void:
	var g := Game.inst
	if g == null:
		return
	# punto di raccolta dell'edificio selezionato
	for b in g.active_buildings():
		if b.rally == null:
			continue
		var p := Vector2.ZERO
		var ok := false
		if typeof(b.rally) == TYPE_VECTOR2:
			p = Arte.iso(b.rally)
			ok = true
		elif Game.alive(b.rally):
			p = Arte.iso(b.rally.position)
			ok = true
		if ok:
			draw_dashed_line(Arte.iso(b.position), p, Color(1, 1, 1, 0.5), 1.5, 6.0)
			draw_line(p, p + Vector2(0, -20), Color(0.3, 0.2, 0.1), 2.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -20), p + Vector2(12, -16), p + Vector2(0, -12)]),
				Data.fazione(g.me)["color"])
	# percorsi delle unità selezionate in coda di costruzione
	for u in g.sel_own_workers():
		var prev: Vector2 = Arte.iso(u.position)
		for f in u.build_queue:
			if Game.alive(f):
				draw_dashed_line(prev, Arte.iso(f.position), Color(1.0, 0.9, 0.5, 0.45), 1.2, 5.0)
				prev = Arte.iso(f.position)
	# ordini in fila e pattuglie
	for u in g.sel_own_units():
		var qui: Vector2 = Arte.iso(u.position)
		var prev: Vector2 = Arte.iso(u.move_goal) if u.state == Unit.S.MOVE else qui
		if u.state == Unit.S.MOVE and not u.order_queue.is_empty():
			draw_dashed_line(qui, prev, Color(0.6, 1.0, 0.6, 0.35), 1.2, 5.0)
		for o in u.order_queue:
			var p: Vector2 = Arte.iso(o["p"]) if o.has("p") else (Arte.iso(o["t"].position) if Game.alive(o["t"]) else prev)
			draw_dashed_line(prev, p, Color(0.6, 1.0, 0.6, 0.35), 1.2, 5.0)
			prev = p
		if u.patrol.size() == 2:
			draw_dashed_line(Arte.iso(u.patrol[0]), Arte.iso(u.patrol[1]), Color(0.5, 0.7, 1.0, 0.35), 1.2, 5.0)
	# passi alti: chiusi d'inverno
	var font := ThemeDB.fallback_font
	for passo in g.pass_centers:
		var centro: Vector2 = passo[1]
		if not g.fog.is_explored(Data.cell_of(centro)):
			continue
		var pc := Arte.iso(centro)
		if g.is_winter():
			draw_line(pc + Vector2(-26, -26), pc + Vector2(26, 26), Color(0.85, 0.15, 0.1, 0.85), 4.0)
			draw_line(pc + Vector2(26, -26), pc + Vector2(-26, 26), Color(0.85, 0.15, 0.1, 0.85), 4.0)
			draw_string_outline(font, pc + Vector2(-90, -34), passo[0] + ", chiuso", HORIZONTAL_ALIGNMENT_CENTER, 180, 14, 5,
				Color(0.15, 0.05, 0.05))
			draw_string(font, pc + Vector2(-90, -34), passo[0] + ", chiuso", HORIZONTAL_ALIGNMENT_CENTER, 180, 14,
				Color(1, 0.85, 0.8))
		else:
			draw_string_outline(font, pc + Vector2(-90, -34), passo[0], HORIZONTAL_ALIGNMENT_CENTER, 180, 13, 4,
				Color(0, 0, 0, 0.6))
			draw_string(font, pc + Vector2(-90, -34), passo[0], HORIZONTAL_ALIGNMENT_CENTER, 180, 13,
				Color(1, 1, 1, 0.75))
	# nomi dei luoghi
	for l in g.luoghi + g.paesaggi + g.borghi:
		if not g.fog.is_explored(Data.cell_of(l.position)):
			continue
		var pl: Vector2 = Arte.iso(l.position) + Vector2(-110, (l.lati.x + l.lati.y) * 8.0 + 18.0)
		if not l is Borgo:  # il nome dei borghi è fra quelli geografici
			draw_string_outline(font, pl, l.d["name"], HORIZONTAL_ALIGNMENT_CENTER, 220, 14, 5, Color(0.08, 0.06, 0.04, 0.85))
			draw_string(font, pl, l.d["name"], HORIZONTAL_ALIGNMENT_CENTER, 220, 14, Color(0.96, 0.9, 0.74))
		if l is Paesaggio:
			continue
		if l.presa > 0.0:  # quanto manca a chi lo sta prendendo
			_barra(pl + Vector2(110, 7), 130.0, l.presa / l.tempo_per_prenderlo(), Data.fazione(l.chi_prende)["color"].lightened(0.2))
		elif not l is Borgo and (l.selected or l.hp < l.max_hp):  # la porta
			_barra(pl + Vector2(110, 7), 130.0, l.hp / l.max_hp, Color(0.75, 0.5, 0.25))
	for b in g.buildings:
		if b.grande() and b.visible:
			var pb := Arte.iso(b.position) + Vector2(0, -170)
			if b.selected and not b.built:
				_rombo(b.rect().grow(3), Color(0, 0, 0, 0), Color(1, 1, 1, 0.9), 1.5)
			if not b.built:
				_barra(pb, 120.0, b.progress, Color(0.95, 0.8, 0.3))
			elif b.selected or b.hp < b.max_hp:
				_barra(pb, 120.0, b.hp / b.max_hp, Color(0.3, 0.85, 0.3))
	# la risorsa scelta: il contorno segue il disegno, la freccia la fa ritrovare nel bosco
	for e in g.selected:
		if not e is ResourceNode or not Game.alive(e):
			continue
		var qui := Arte.iso(e.position).round()
		if e.kind == "pesce":
			var giro := PackedVector2Array()
			for i in 33:
				giro.append(qui + Vector2(cos(i * TAU / 32.0) * 21.0, sin(i * TAU / 32.0) * 11.0))
			draw_polyline(giro, Color.WHITE, 2.0)
		var su := qui + Vector2(0, -20.0 if e.kind == "pesce" else -e.altezza() - 6.0)
		var punta := PackedVector2Array([su, su + Vector2(-9, -13), su + Vector2(9, -13)])
		draw_colored_polygon(punta, Color(1.0, 0.86, 0.4))
		punta.append(su)
		draw_polyline(punta, Color(0.1, 0.07, 0.04), 2.0)
	_conferme_a_terra()
	_nomi_geografici(font)
	# rettangolo di selezione
	if g.box_active:
		var r := Rect2(Arte.iso(g.drag_start), Vector2.ZERO).expand(Arte.iso(g.mouse_world()))
		draw_rect(r, Color(1, 1, 1, 0.08))
		draw_rect(r, Color(1, 1, 1, 0.85), false, 1.0)
	# sagoma dell'edificio
	if g.placing != "":
		var s := Data.lati(g.placing)
		var celle: Array = g.ghost_cells()
		celle.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
		for c in celle:
			var ok := g.can_place(g.placing, c, g.me)
			var col := Color(0.3, 1.0, 0.4, 0.35) if ok else Color(1.0, 0.25, 0.2, 0.4)
			var r := Rect2(Vector2(c) * Data.TILE, Vector2(s) * Data.TILE)
			_rombo(r, col, Color(col, 0.9))
			var a := Arte.punti(g.placing)
			draw_texture(Arte.tex(g.placing if g.placing == "campo" else "%s_%d" % [g.placing, Data.popoli[g.me]]),
				Arte.iso(r.get_center()) - Vector2(a[0], a[1]), Color(1, 1, 1, 0.6))
	if g.attack_armed or g.patrol_armed:
		var m := Arte.iso(g.mouse_world())
		draw_arc(m, 10.0, 0.0, TAU, 20, Color(1.0, 0.4, 0.3), 2.0)
		draw_line(m + Vector2(-14, 0), m + Vector2(14, 0), Color(1.0, 0.4, 0.3), 1.5)
		draw_line(m + Vector2(0, -14), m + Vector2(0, 14), Color(1.0, 0.4, 0.3), 1.5)


## Fiumi, monti e città sulla carta, solo dove si è già stati.
func _nomi_geografici(font: Font) -> void:
	var g := Game.inst
	var d := Mappa.dati()
	for n in d["fiumi"]:
		var v: Array = d["fiumi"][n]
		for i in range(12, v.size() - 4, 26):
			_nome(font, Mappa.cella(v[i]), n, 15, Color(0.82, 0.92, 0.95), Color(0.06, 0.14, 0.2, 0.8))
	for m in d["nomi"]:
		_nome(font, Vector2i(int(m[1]), int(m[2])), m[0], 17, Color(0.95, 0.92, 0.86), Color(0.1, 0.08, 0.07, 0.85))
	for b in g.borghi:
		_nome(font, b.angolo + Vector2i(8, 8), b.d["name"], 16, Color(1.0, 0.9, 0.62), Color(0.1, 0.06, 0.03, 0.85))
	for f in Data.NEUTRALI:  # i paesi di partenza: il nome sta sotto la corte del municipio
		_nome(font, g.base_cells[f] + Vector2i(3, 3), g.base_nomi[f], 20, Color(1.0, 0.9, 0.62), Color(0.1, 0.06, 0.03, 0.85))


func _nome(font: Font, c: Vector2i, testo: String, corpo: int, col: Color, orlo: Color) -> void:
	if not Game.inst.fog.is_explored(c):
		return
	# da lontano la scritta resta leggibile: cresce quanto rimpicciolisce la mappa
	var grande := roundi(corpo / minf(1.0, Game.inst.visuale.zoom))
	var p := Arte.iso(Data.cell_center(c)) + Vector2(-200, 5)
	for l in Game.inst.luoghi:  # la scritta del luogo storico resta leggibile: l'altra scende sotto
		var s: Vector2 = p + Vector2(200, 0) - Arte.iso(l.position) - Vector2(0, (l.lati.x + l.lati.y) * 8.0 + 18.0)
		if absf(s.x) < 150.0 and s.y > -14.0 and s.y < 34.0:
			p.y += 40.0 - s.y
	draw_string_outline(font, p, testo, HORIZONTAL_ALIGNMENT_CENTER, 400, grande, 6, orlo)
	draw_string(font, p, testo, HORIZONTAL_ALIGNMENT_CENTER, 400, grande, col)


func _rombo(r: Rect2, dentro: Color, bordo: Color, spesso := 2.0) -> void:
	var p := PackedVector2Array([Arte.iso(r.position), Arte.iso(Vector2(r.end.x, r.position.y)), Arte.iso(r.end),
		Arte.iso(Vector2(r.position.x, r.end.y))])
	if dentro.a > 0.0:
		draw_colored_polygon(p, dentro)
	p.append(p[0])
	draw_polyline(p, bordo, spesso)


func _barra(p: Vector2, w: float, q: float, col: Color) -> void:
	draw_rect(Rect2(p.x - w * 0.5 - 1, p.y - 1, w + 2, 7), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(p.x - w * 0.5, p.y, w * clampf(q, 0.0, 1.0), 5), col)
