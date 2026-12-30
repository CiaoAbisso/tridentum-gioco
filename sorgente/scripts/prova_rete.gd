extends Node
## Solo per i test: una persona finta che crea o raggiunge una stanza e dà ordini a caso.
## --rete-prova crea|entra CODICE NOME PERSONE  [--rete-server ws://...] [--rete-modo M] [--rete-pc N] [--rete-minuti M] [--rete-esce S] [--rete-guasto S]

var caso := RandomNumberGenerator.new()
var a: PackedStringArray
var minuto := 0
var _diario := 0.0
var _fermate := 0.0  # secondi passati ad aspettare gli altri


func _opz(n: String, d: String) -> String:
	return a[a.find(n) + 1] if n in a else d


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	a = OS.get_cmdline_user_args()
	if "--rete-foto-ingresso" in a:
		_foto_ingresso()
		return
	var i := a.find("--rete-prova")
	caso.seed = hash(a[i + 3])
	if "--rete-server" in a:
		Rete.server = Array(_opz("--rete-server", "").split(","))
	if Rete.inst == null:
		if a[i + 1] == "crea":
			Rete.crea(a[i + 3], int(_opz("--rete-popolo", "0")), Rete.codice_pulito(a[i + 2]))
			Rete.inst.scelte["modo"] = _opz("--rete-modo", "tutti")
			Rete.inst.scelte["computer"] = int(_opz("--rete-pc", "0"))
		else:
			Rete.entra(a[i + 3], int(_opz("--rete-popolo", "1")), a[i + 2])


func _process(_d: float) -> void:
	var r := Rete.inst
	if r == null:
		return
	if "--rete-foto" in a:
		_foto()
		return
	if r._ora > _diario:
		_diario = r._ora + 15.0
		print("STATO fase ", r.fase, " turno ", r.turno, " linee ", r.linee.map(func(l): return l.pronto), " andata ", r.andata, " fermate ", _fermate, " errore ", r.errore)
	if r.fase == Rete.F.PARTITA and r._ora - r.fermo_da > 0.5:
		_fermate += _d
	if r.fase == Rete.F.STANZA and not r.ospite and r.persone.size() == int(a[a.find("--rete-prova") + 4]):
		r._sistema()
		r.parti()
	elif r.fase == Rete.F.PARTITA and "--rete-togli" in a and not r.si_puo_togliere().is_empty() and r.capo() == r.posto:
		print("TOLGO ", r.si_puo_togliere())
		r.togli(r.si_puo_togliere())


## Una foto del foglio "Online con amici" e una della partita, senza cominciare davvero finché non è fatta.
var _scatti := 0
func _foto() -> void:
	RenderingServer.render_loop_enabled = _scatti > 54  # solo per le prove, con --fixed-fps
	_scatti += 1
	var g := Game.inst
	var dove := _opz("--rete-foto", "/tmp/foto")
	if _scatti == 1 or _scatti == 50:
		for c in g.get_children():
			if c is Menu:
				c._online = true
				c._disegna()
	if _scatti == 60:
		get_viewport().get_texture().get_image().save_png(dove + ".png")
		a.remove_at(a.find("--rete-foto"))


func _physics_process(_delta: float) -> void:
	var g := Game.inst
	if not Rete.in_gioco():
		return
	if g.paused and not Rete.inst.pausa:
		return
	if g.tick == 5 and "--rete-ricchi" in a:  # tutti i computer lo fanno allo stesso passo
		for f in Data.NEUTRALI:
			for r in ["cibo", "legno", "pietra", "argento", "fede"]:
				g.factions[f]["res"][r] = 30000.0
	if g.game_over:
		print("FINITA vince ", g.vincitore, " io ", g.me, " HASH ", g.state_hash(), " ", g.hud.end_label.text)
		set_physics_process(false)
		get_tree().create_timer(3.0, true, false, true).timeout.connect(get_tree().quit)
		return
	if g.tick % 1800 == 0 and g.tick / 1800 > minuto:
		minuto = g.tick / 1800
		print("HASH ", minuto, " ", g.state_hash(), " squadre ", Data.squadre, " pop ", g.factions.map(func(f): return f["pop"]), " cibo ", g.factions.map(func(f): return int(f["res"]["cibo"])), " edifici ", g.buildings.size(), " anticipo ", Rete.inst.ultimo - Rete.inst.turno + 1, " riallinei ", Rete.inst.riallinei)
		if minuto >= int(_opz("--rete-minuti", "10")):
			set_physics_process(false)
			get_tree().create_timer(3.0, true, false, true).timeout.connect(get_tree().quit)
	if g.game_time > float(_opz("--rete-guasto", "99999")) and Rete.inst.riallinei == 0:
		g.units[0].position += Vector2(3, 0)  # la partita si guasta apposta
	if g.game_time > float(_opz("--rete-esce", "99999")):
		print("ESCO")
		get_tree().create_timer(4.0, true, false, true).timeout.connect(get_tree().quit)
		g.hud.back_to_menu()
		set_physics_process(false)
		return
	if g.game_time > float(_opz("--rete-muore", "99999")):
		print("MUOIO")
		OS.kill(OS.get_process_id())
	if g.factions[g.me]["fuori"]:
		return
	if Rete.inst.pausa:
		if caso.randf() < 0.02:
			g.issue({"k": "pausa"})
	elif g.tick % 11 == 0:
		_ordine(g)


func _ordine(g: Game) -> void:
	var miei: Array = g.units.filter(func(u): return u.faction == g.me)
	var vv := miei.filter(func(u): return u.is_worker())
	var case: Array = g.buildings.filter(func(b): return b.faction == g.me)
	if g.tick % 55 == 0:  # ogni tanto qualcosa di sensato: gente nuova e case
		for b in case:
			if b.built and b.queue.is_empty() and not b.d.get("trains", []).is_empty():
				g.issue({"k": "train", "ids": [b.sid], "u": b.d["trains"][caso.randi() % b.d["trains"].size()], "n": 2})
	if miei.is_empty():
		return
	var u: Unit = miei[caso.randi() % miei.size()]
	match caso.randi() % 12:
		0, 1:
			g._order(miei.filter(func(q): return not q.is_worker()), "amove", null, Data.cell_center(g.base_cells[caso.randi() % g.base_cells.size()]) + Vector2(0, 150))
		2:
			g._order([u], "move", null, u.position + Vector2(caso.randf_range(-300, 300), caso.randf_range(-300, 300)), caso.randf() < 0.3)
		3, 4, 5:
			var v: Array = vv.filter(func(q): return q.is_idle())
			var r = g.find_resource_near(["cibo", "legno", "argento", "pietra"][caso.randi() % 4], u.position, 900.0, [])
			if r != null:
				g._order(v if not v.is_empty() else [u], "gather", r)
		6, 7:
			var t0: String = ["casa", "caserma", "campo", "magazzino", "mulino", "torre", "arcieria", "casa"][caso.randi() % 8] if g.pop_room(g.me) > 2 else "casa"
			var c := g.find_build_spot(t0, g.base_cells[g.me], 3, 20)
			vv = vv.filter(func(q): return q.state != Unit.S.BUILD)
			if c.x >= 0 and vv.size() > 1:
				g.issue({"k": "place", "b": t0, "cells": [c], "ids": [vv[0].sid, vv[-1].sid], "q": false})
		8, 9:
			if not case.is_empty():
				var b: Building = case[caso.randi() % case.size()]
				if not b.d.get("trains", []).is_empty():
					g.issue({"k": "train", "ids": [b.sid], "u": b.d["trains"][caso.randi() % b.d["trains"].size()], "n": 1})
		10:
			g.issue({"k": ["bell", "tasse", "age", "alms", "eject", "eject", "eject"][caso.randi() % 7], "ids": g._ids(case.filter(func(b): return b.type_id == "municipio"))})
		11:
			if caso.randf() < 0.05:
				g.issue({"k": "pausa"})


func _foto_ingresso() -> void:
	set_process(false)
	await get_tree().process_frame
	for giro in 2:
		for c in Game.inst.get_children():
			if c is Menu:
				c._online = giro == 1
				c._disegna()
		for k in 5:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_opz("--rete-foto-ingresso", "/tmp/x") + str(giro) + ".png")
	get_tree().quit()
