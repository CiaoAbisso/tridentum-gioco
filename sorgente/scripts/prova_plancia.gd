extends RefCounted
## Solo per le prove: prepara una selezione e la fotografa con --shot.


func prepara(g: Game, scena: String) -> void:
	var args := OS.get_cmdline_user_args()
	if "--tema" in args:
		Plancia.tema_prova = int(args[args.find("--tema") + 1])
	g.fog.disabled = true
	for r in g.factions[g.me]["res"]:
		g.factions[g.me]["res"][r] = 640.0
	g.factions[g.me]["age"] = 2 if scena != "castello" else 4
	var casa := Data.cell_of(Arte.INV * g.cam.position)
	var c: Vector2 = Arte.INV * g.cam.position
	if scena.begins_with("citta"):  # citta1 ... citta4: una città nell'era indicata
		g.factions[g.me]["age"] = int(scena.substr(5, 1))
		g.hud.visible = false
		if scena.ends_with("n"):  # citta3n: d'inverno
			g.season_offset = Data.SEASON_LEN * 3.0 - g.game_time + 0.5
			await g.get_tree().create_timer(4.0).timeout
		g.fog.esplora(g.me, g.base_cells[g.me], 40)
		g.fog.update_faction(g.me)
		for q in [["caserma", 5, -3], ["torre", 9, 0], ["casa", -5, 0], ["casa", -5, 3], ["casa", 1, -5], ["magazzino", -2, -5], ["mulino", -8, 2], ["granaio", -8, -1],
				["fucina", 5, 1], ["mercato", 0, 5], ["stalla", 4, 5], ["arcieria", 9, 3], ["chiesa", -5, -5], ["officina", 8, 7], ["lazzaretto", -4, 6], ["castello", -10, -7],
				["zecca", -8, 5], ["dogana", -8, 5], ["regola", -8, 5], ["maso", -8, 5], ["vigneto", -8, 8], ["salina", -8, 8], ["segheria", -8, 8], ["malga", -8, 8],
				["mura", 0, 9], ["mura", 1, 9], ["porta", 2, 9], ["mura", 3, 9], ["mura", 4, 9], ["mura", 4, 10], ["palizzata", -1, 9], ["palizzata", -2, 9], ["palizzata", -3, 9]]:
			var def: Dictionary = Data.BUILDINGS[q[0]]
			if int(def["age"]) > g.age(g.me) or (def.has("only") and int(def["only"]) != Data.popoli[g.me]):
				continue
			var k: Vector2i = g.base_cells[g.me] + Vector2i(q[1], q[2])
			var nodi := {}
			for y in def["size"]:
				for x in def["size"]:
					var o = g.occ[(k.y + y) * g.W + k.x + x]
					if o is ResourceNode:
						nodi[o] = true
			for o in nodi:
				if Game.alive(o):
					o.die()
			g.place_building(q[0], k, g.me, true)
		g.select_entities([])
		for b in g.buildings:
			b.rinnova()
		return
	if scena.begins_with("codice_"):
		var q := scena.get_slice("_", 1)
		var k := Trucchi.riconosci(q)
		var att := 1.0
		casa = g.base_cells[0] + Vector2i(0, 1)
		c = Data.cell_center(casa)
		g.center_on(c)
		g.fog.esplora(0, casa, 45)
		g.fog.esplora(0, g.base_cells[1], 20)
		g.fog.update_faction(0)
		for u in g.units:
			if u.faction == 0:
				u.clear_orders()
		if q == "casella":
			g.fog.disabled = false
			CasellaCodici.apri()
			await g.get_tree().create_timer(0.3).timeout
			for n in g.get_children():
				if n is CasellaCodici:
					n.riga.text = "MartinGodOfWar"
					n._mostra_elenco()
			return
		if q.to_lower() == "martingodofwar":
			for i in 9:
				g.spawn_unit(["cavaliere", "lanciere", "milizia"][i % 3], 1, c + Vector2(230 + 34 * (i % 3), 30 + 34 * (i / 3)))
			for _i in 2:
				g.place_building("torre", g.find_build_spot("torre", casa, 3, 9), 0, true)
			att = 0.4
		if q.to_lower() == "laserloris":
			for i in 6:
				g.spawn_unit("milizia", 0, c + Vector2(100, -80 + 40 * i))
				g.spawn_unit("milizia", 1, c + Vector2(230, -80 + 40 * i))
			att = 0.5
		if q.to_lower() == "gross":
			for i in 8:
				g.spawn_unit(["cavaliere", "milizia", "arciere"][i % 3], 0, c + Vector2(-150 + 40 * i, 100)).cmd_move.call_deferred(c + Vector2(-60 + 14 * i, -10 + 4 * (i % 3)))
			att = 3.0
		if q.to_lower() == "perghemjack":
			for l in g.borghi:
				if l.d["name"] == "Nomi":
					g.center_on(l.position)
		g.trucchi.esegui(0, k)
		if q.to_lower() == "martingodofwar":
			for u in g.units:
				if u.type_id == "martin":
					u.position = c + Vector2(60, 120)
					u.cmd_attack(g.units.filter(func(v): return v.faction == 1 and v.position.distance_to(c) < 400.0)[4])
		if q.to_lower() == "sosipower":
			att = 2.2
		if q.to_lower() == "musacatwoman":
			g.select_entities([])
			att = 12.0
		if q.to_lower() == "bonamilanese":
			if scena.ends_with("n"):
				g.trucchi.esegui(0, "Anitababywhite")
				att = 4.0
			g.select_entities(g.buildings.filter(func(b): return b.milano))
		g.visuale.imposta_zoom(1.0 if q.to_lower() == "perghemjack" else 1.6)
		await g.get_tree().create_timer(att).timeout
		for i in 200:  # l'attimo in cui si vedono raggi, fuoco o fulmini
			var e := g.effects
			if (scena.ends_with("_l") and not e.laser.is_empty() and e.laser[-1]["t"] < 0.08) or (scena.ends_with("_f") and not e.palle.is_empty() and e.palle[-1]["t"] > 0.2) \
					or (scena.ends_with("_t") and not e.fulmini.is_empty() and e.fulmini[-1]["t"] < 0.08) or scena.count("_") < 2 or scena.ends_with("_n"):
				break
			await g.get_tree().physics_frame
		return
	if scena.begins_with("parata"):  # le unità dei quattro popoli in fila (serve --avversari 3); parata2: in marcia
		g.hud.visible = false
		g.factions[g.me]["age"] = 4
		for n in g.units + g.buildings + g.resources:
			n.visible = false
		g.select_entities([])
		var fila := ["villico", "milizia", "lanciere", "arciere", "cavaliere", "frate", "esploratore", "ariete", "bombarda"]
		for f in 4:
			for i in fila.size():
				var u := g.spawn_unit(fila[i], f, Arte.INV * (g.cam.position + Vector2(i * 62 - 250, f * 84 - 130)))
				u.guarda = Arte.INV * Vector2(0.6, 1.0)
				u.set_physics_process(false)
				if scena == "parata2":
					u.die()
		g.visuale.imposta_zoom(1.5)
		return
	match scena:
		"villici":
			g.select_entities(g.units.filter(func(u): return u.faction == g.me and u.is_worker()))
			_sopra(g, 0)
		"villico":
			g.select_entities(g.units.filter(func(u): return u.faction == g.me and u.is_worker()).slice(0, 1))
		"esercito", "folla":
			var us: Array = []
			for i in (22 if scena == "esercito" else 90):
				var t: String = ["milizia", "lanciere", "arciere", "cavaliere", "frate"][i % 5]
				var u := g.spawn_unit(t, g.me, c + Vector2((i % 11) * 28 - 150, 130 + (i / 11) * 28))
				u.hp *= 1.0 - (i * 7 % 10) * 0.08
				us.append(u)
			g.select_entities(us)
			g._group_key(1, true, false)
			g.groups[2] = us.slice(0, 5)
		"caserma", "castello", "mercato", "fucina", "municipio":
			var b: Building
			if scena == "municipio":
				b = g.buildings.filter(func(q): return q.faction == g.me and q.type_id == scena)[0]
			else:
				b = g.place_building(scena, g.find_build_spot(scena, casa, 3, 12), g.me, true)
			g.select_entities([b])
			for voce in g.hud.compute_commands():
				if voce["id"].begins_with("train:") and b.queue.is_empty():
					for i in 6:
						b.queue.append(voce["id"].substr(6))
					b.train_t = 6.0
		"scheda":
			var b := g.place_building("caserma", g.find_build_spot("caserma", casa, 3, 12), g.me, true)
			g.select_entities([b])
			g.hud.bottom.sopra_id = "cmd:train:lanciere"
		"soldato":
			g.factions[g.me]["fx"]["melee"] = 3.0
			g.factions[g.me]["fx"]["armor"] = 1.0
			var u := g.spawn_unit("cavaliere", g.me, c + Vector2(0, 130))
			u.hp = 71.0
			g.select_entities([u])
		"luogo", "luogo_mio", "assedio", "breccia":
			var l: Luogo = g.luoghi[0]
			g.visuale.imposta_zoom(1.0 if l.lati.x < 10 else 0.9)
			g.center_on(l.position)
			if scena != "luogo":
				for i in 26:
					var t: String = ["milizia", "arciere", "lanciere", "cavaliere", "milizia", Data.LUOGHI[l.type_id]["unit"]][i % 6]
					var u := g.spawn_unit(t, g.me, Data.cell_center(g.nearest_walkable(Data.cell_of(l.position) + Vector2i(i % 7 - 3, l.lati.y / 2 + 3 + i / 7), 6)))
					u.hp *= 0.6
			if scena == "assedio":
				l.hp = l.max_hp * 0.4
			if scena == "breccia":
				l.hp = 0.0
				var v := g.spawn_unit("vescovo", g.me, g.units[-1].position)
				v._benedici()
				for e in g.effects.get_children():
					if e is Luce:
						e.t = 0.9
			if scena == "luogo_mio":
				for u in l.difensori:
					u.die()
				l.faction = g.me
				l.queue = [l.d["trains"][0]]
				l.train_t = 14.0
			g.select_entities([l])
		"popolo", "popolo_castello":
			g.factions[g.me]["age"] = 4
			var info := Data.fazione(g.me)
			var primo: Building
			for t in [info["unique"], info["crop"], "caserma", "castello", "casa", "casa", "casa", "campo", "mulino", "chiesa", "mercato"]:
				var b := g.place_building(t, g.find_build_spot(t, casa, 4, 22), g.me, true)
				if primo == null or (scena == "popolo_castello" and t == "castello"):
					primo = b
			var u1: String = Data.UNITS.keys().filter(func(t): return Data.UNITS[t].get("only", -1) == Data.popoli[g.me])[0]
			var us: Array = []
			for i in 24:
				us.append(g.spawn_unit([u1, u1, "milizia", "arciere", "lanciere", "cavaliere"][i % 6], g.me, c + Vector2((i % 8) * 30 - 60, 110 + (i / 8) * 30)))
			g.visuale.imposta_zoom(0.8)
			g.select_entities(us.filter(func(u): return u.type_id == u1).slice(0, 1) if scena == "popolo" else [primo])
		"peste", "rivolta", "streghe":
			g.factions[g.me]["age"] = 3
			var base := Data.cell_center(g.base_cells[g.me])
			for t in ["casa", "casa", "casa", "casa", "casa", "lazzaretto", "chiesa", "granaio", "mercato", "caserma"]:
				g.place_building(t, g.find_build_spot(t, Data.cell_of(base), 4, 22), g.me, true)
			for i in 14:
				g.spawn_unit("villico", g.me, base + Vector2((i % 7) * 34 - 100, 90 + (i / 7) * 34))
			g.visuale.imposta_zoom(1.0)
			g.eventi.stato[g.me]["paura"] = 40.0
			if scena == "peste":
				g.eventi.scoppia_peste(g.me)
				g.eventi._infetta(g.eventi._case(g.me)[1])
				g.eventi.quarantena(g.eventi.infette(g.me)[0])
				for u in g.units.filter(func(u): return u.faction == g.me and u.is_worker()).slice(0, 6):
					g.eventi.ammala(u)
				var lz: Building = g.buildings.filter(func(b): return b.type_id == "lazzaretto")[0]
				var m := g.spawn_unit("villico", g.me, lz.position + Vector2(0, 60))
				m.inside = lz
				m.visible = false
				lz.garrison.append(m)
				for i in 2:
					g.effects.add_tumulo(base + Vector2(-190 + i * 70, 150))
				g.select_entities([lz])
			elif scena == "rivolta":
				g.eventi.stato[g.me]["malcontento"] = 82.0
				g.eventi.stato[g.me]["tasse"] = 2
				g.eventi.ribellati(g.me)
				for b in g.buildings.filter(func(b): return b.type_id == "granaio"):
					b.incendio = 6.0
					b.hp *= 0.5
				g.select_entities(g.buildings.filter(func(b): return b.faction == g.me and b.type_id == "municipio"))
			else:
				g.eventi.accusa(g.me)
				g.select_entities(g.buildings.filter(func(b): return b.faction == g.me and b.type_id == "chiesa"))
		"morti":
			var base := Data.cell_center(g.base_cells[g.me])
			var us: Array = []
			for i in 24:
				us.append(g.spawn_unit(["villico", "milizia", "lanciere", "arciere", "cavaliere", "frate"][i % 6], g.me if i < 12 else 1 - g.me, base + Vector2(i % 6 * 46 - 120, 110 + i / 6 * 44)))
			await g.get_tree().create_timer(0.5).timeout
			for i in 24:
				us[i].guarda = Vector2(1, 0).rotated(i * 0.8)
				if i % 12 >= 6:
					us[i].die()
			for i in 24 if g.headless else 45:
				await g.get_tree().process_frame
			g.effects.add_rubble(Rect2(base + Vector2(200, -200), Vector2(96, 96)))
			for i in 20:
				await g.get_tree().process_frame
			g.visuale.imposta_zoom(1.6)
			g.select_entities([])
		"guida":
			g.hud.apri_guida()
			await g.get_tree().process_frame
			g.hud.get_node("Guida")._vai(3)
		"lavori":
			var base := Data.cell_center(g.base_cells[g.me])
			g.factions[g.me]["age"] = 3
			for r in g.factions[g.me]["res"]:
				g.factions[g.me]["res"][r] = 3000.0
			for t in ["casa", "casa", "casa", "casa", "campo", "campo", "magazzino", "mulino"]:
				g.place_building(t, g.find_build_spot(t, Data.cell_of(base), 3, 22), g.me, true)
			for r in ["legno", "pietra", "argento", "cibo", "campo", "cantiere"]:
				for i in 4:
					var u := g.spawn_unit("villico", g.me, base + Vector2(i * 30, 120))
					if r == "cantiere":
						var k: Building = g.place_building("caserma", g.find_build_spot("caserma", Data.cell_of(base), 4, 22), g.me, false) if i == 0 else g.buildings[-1]
						u.cmd_build(k)
					elif r == "campo":
						var ff := g.buildings.filter(func(b): return b.type_id == "campo" and b.faction == g.me)
						u.cmd_gather(ff[i % ff.size()])
					else:
						var n = g.find_resource_near(r, base, 30.0 * Data.TILE, [])
						if n != null:
							u.position = n.position + Vector2(20 + i * 6, 30)
							u.reset_physics_interpolation()
							u.cmd_gather(n)
			g.visuale.imposta_zoom(1.4)
			g.select_entities([])
		"opzioni":
			Game.inst.add_child(KeysPanel.new())
		"menu":
			g.add_child(load("res://scripts/menu.gd").new())
		"niente":
			g.select_entities([])
		"regno":
			for i in 14:
				g.spawn_unit(["milizia", "lanciere", "arciere", "cavaliere"][i % 4], g.me, c + Vector2(i * 20 - 100, 160))
			var ws: Array = g.units.filter(func(u): return u.faction == g.me and u.is_worker())
			for i in ws.size() - 1:
				ws[i].cmd_gather(g.find_resource_near(["cibo", "legno"][i % 2], ws[i].position, 1200.0, []))
			g.train_many(g.buildings.filter(func(q): return q.faction == g.me), "villico", 3)
			g.place_building("caserma", g.find_build_spot("caserma", casa, 4, 12), g.me, false).progress = 0.4
			g.select_entities([])
	g.hud._refresh_commands()
	for i in 40:  # lascia posare neve, foglie o fiori
		g.hud.bottom._process(0.2)


func _sopra(g: Game, i: int) -> void:
	g.hud.bottom.sopra_id = "cmd:build:caserma"
