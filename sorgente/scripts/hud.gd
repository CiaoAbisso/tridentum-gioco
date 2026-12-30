class_name Hud
extends CanvasLayer
## Interfaccia: risorse in alto, pannello comandi in basso, messaggi, aiuto.

const BOTTOM_H := Plancia.ALTA

const HELP_TEXT := """TRIDENTUM — tappa 21
Vince chi distrugge tutti gli edifici (mura e campi esclusi) e le unità di ogni avversario. Altre vittorie si attivano nel menu.

MOUSE
Clic sinistro: seleziona, anche alberi, bacche, pietra e argento · Trascina: rettangolo · Doppio clic: stesso tipo sullo schermo, anche per gli edifici
Maiusc+clic: aggiungi o togli · Clic destro: muovi, raccogli, costruisci, attacca (sul Mac: due dita o Ctrl+clic)
Maiusc+clic destro: più tappe in fila, anche sulla minimappa · Alt+clic destro su municipio, torre o castello: entra al riparo

MAPPA
Due dita sul trackpad, o puntatore al bordo dello schermo: scorri · Pizzico o rotella: zoom verso il puntatore
Barra spaziatrice + trascina, o tasto centrale: afferra la mappa · Le velocità si regolano in Opzioni e tasti

POPOLI
Principato: fede e argento, canopi, vino. Tirolo: dogane, Schützen, sale. Fiemme: legno, boscaioli già in caserma, La Regola, legname. Ladini: la neve non li rallenta, cacciatori di camosci, masi fortificati, formaggio.

EVENTI OSCURI (si spengono nel menu)
Tasse alte, fame e peste fanno crescere il malcontento, fino alla rivolta: dal municipio abbassa le tasse o ascolta le richieste. Case strette e mercati portano la peste: quarantena, lazzaretto, processione. Paura e fame portano le accuse di stregoneria.

LUOGO STORICO (uno per partita, segnato sulla minimappa)
Sfonda la porta, sconfiggi i difensori e resta lì accanto con 3 soldati: è tuo. Selezionalo per addestrare le sue unità speciali. Un avversario può riprenderselo.
BORGHI: batti i difensori e resta lì accanto con 2 soldati. Un borgo tuo dà cibo o argento.

SELEZIONE
Ctrl (o Cmd)+1…9: salva un gruppo · 1…9: richiama · due volte: centra · Maiusc+1…9: aggiungi
%s esercito · %s villici · %s villico inattivo · %s soldati inattivi · %s municipio · %s ultimo attacco subito
Più edifici insieme: l'addestramento si divide fra loro. %s passa al tipo di edificio successivo

ESERCITO
%s poi clic: attacco-movimento · %s poi clic: pattuglia · %s: l'esploratore esplora da solo · %s: fermati · %s: elimina
Un edificio danneggiato si ripara con il clic destro di un villico: a riparazione completa costa metà dei materiali
Un tuo edificio si distrugge con lo stesso tasto o con il pulsante Distruggi, due volte: recuperi il 10%% dei materiali

VILLICI ED EDIFICI
I tasti sono scritti sui pulsanti · Maiusc+clic quando piazzi: più cantieri in fila · Mura: tieni premuto e trascina
%s dal municipio: campana, tutti i villici al riparo · %s: escono e tornano al lavoro · Maiusc: 5 unità in coda

STAGIONI (10 minuti l'una)
D'inverno la neve rallenta, i passi alti si chiudono, campi e bacche non rendono e ogni unità mangia le scorte.
Prepara granai e cibo in autunno. Sotto la neve restano caccia, pesca, mercato ed elemosina (chiesa, con la fede).
La ricerca Sci di legno (caserma) rende veloci sulla neve milizia, lancieri, arcieri e Schützen.

%s: pausa · %s: schermo intero o finestra · %s: questo aiuto · 0: codici segreti"""

var top_bar: PanelContainer
var res_labels := {}
var lav_labels := {}  # villici al lavoro su ogni risorsa
var pop_label: Label
var time_label: Label
var age_label: Label
var season_label: Label
var bottom: Plancia
var minimap: Minimap
var msg_label: Label
var msg_t := 0.0
var help: PanelContainer
var help_scorri: ScrollContainer
var end_panel: PanelContainer
var end_label: Label
var guarda: Button
var pause_label: Label
var current_commands: Array = []
var refresh_t := 0.0
var minimap_dirty := false
var help_label: Label
var sfx: Sfx
var mete: PanelContainer
var mete_label: RichTextLabel
var pagina_milano := 0  # quale metà delle unità mostra il Duomo di Milano
var schede: SchedaEvento


func _ready() -> void:
	layer = 10
	sfx = Sfx.new()
	add_child(sfx)
	_build_top()
	_build_bottom()
	msg_label = Label.new()
	msg_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	msg_label.offset_top = 46
	msg_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_label.add_theme_font_size_override("font_size", 18)
	msg_label.add_theme_constant_override("outline_size", 6)
	msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(msg_label)
	pause_label = Label.new()
	pause_label.text = "PAUSA"
	pause_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_label.add_theme_font_size_override("font_size", 48)
	pause_label.add_theme_constant_override("outline_size", 10)
	pause_label.add_theme_color_override("font_outline_color", Color.BLACK)
	pause_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_label.visible = false
	add_child(pause_label)
	_build_mete()
	schede = SchedaEvento.new()
	add_child(schede)
	_build_help()
	_build_end()
	on_selection_changed()


func _panel_style(alpha := 0.93) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.09, 0.07, alpha)
	sb.border_color = Color(0.62, 0.5, 0.3)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(8)
	return sb


func _build_top() -> void:
	top_bar = PanelContainer.new()
	var legno := StyleBoxTexture.new()
	legno.texture = Plancia.icona("barra_%d" % Plancia.tema())
	legno.set_content_margin_all(4)
	legno.content_margin_left = 20
	legno.content_margin_right = 20
	legno.content_margin_bottom = 13
	top_bar.add_theme_stylebox_override("panel", legno)
	top_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	top_bar.custom_minimum_size = Vector2(0, 48)
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var carattere := Theme.new()
	carattere.default_font = load("res://arte/plancia/caratteri/Caladea-Bold.ttf")
	carattere.default_font_size = 18
	top_bar.theme = carattere
	add_child(top_bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	top_bar.add_child(hb)
	var stemma := TextureRect.new()
	stemma.texture = Plancia.icona("stemma_%d" % Plancia.tema())
	stemma.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stemma.custom_minimum_size = Vector2(27, 30)
	hb.add_child(stemma)
	var fname := Label.new()
	fname.text = Data.fazione(Game.inst.me)["short"]
	fname.add_theme_color_override("font_color", Data.fazione(Game.inst.me)["color"].lightened(0.35))
	hb.add_child(fname)
	var special: String = Data.fazione(Game.inst.me)["special"]
	for r in ["cibo", "legno", "pietra", "argento", "fede", special]:
		var l := Label.new()
		l.add_theme_color_override("font_color", Color(0.96, 0.9, 0.78))
		l.custom_minimum_size = Vector2(36, 0)
		var voce := HBoxContainer.new()
		voce.add_theme_constant_override("separation", 5)
		voce.tooltip_text = Data.RES_LABEL[r]
		var ic := TextureRect.new()
		ic.texture = Plancia.icona_di(r, Game.inst.me)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.custom_minimum_size = Vector2(26, 26)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		voce.add_child(ic)
		voce.add_child(l)
		var lav := Label.new()  # quanti villici ci lavorano
		lav.add_theme_font_size_override("font_size", 14)
		lav.add_theme_color_override("font_color", Color(0.72, 0.8, 0.55))
		lav.custom_minimum_size = Vector2(22, 0)
		voce.add_child(lav)
		lav_labels[r] = lav
		hb.add_child(voce)
		res_labels[r] = l
	pop_label = Label.new()
	hb.add_child(pop_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	age_label = Label.new()
	age_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	hb.add_child(age_label)
	season_label = Label.new()
	hb.add_child(season_label)
	time_label = Label.new()
	hb.add_child(time_label)
	var hint := Label.new()
	hint.text = "I = comandi"
	hint.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
	hb.add_child(hint)


func _build_bottom() -> void:
	bottom = Plancia.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -BOTTOM_H
	add_child(bottom)
	minimap = bottom.minimap


func _build_help() -> void:
	help = PanelContainer.new()
	help.add_theme_stylebox_override("panel", _panel_style(0.96))
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help.grow_vertical = Control.GROW_DIRECTION_BOTH
	var l := Label.new()
	help_label = l
	l.add_theme_font_size_override("font_size", 15)
	var vb := VBoxContainer.new()
	help.add_child(vb)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_scorri = ScrollContainer.new()
	help_scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	help_scorri.add_child(l)
	vb.add_child(help_scorri)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	for o in [["Salva la partita", func(): Game.inst.salva_partita()], ["Guida", func(): help.visible = false; apri_guida()], ["Opzioni e tasti", open_keys], ["Codici", func(): help.visible = false; CasellaCodici.apri()], ["Torna al menu", back_to_menu], ["Arrenditi", func(): Game.inst.issue({"k": "resign"})],
			["Schermo intero / finestra", Game.cambia_schermo], ["Esci dal gioco", func(): Game.inst.esci()]]:
		var bt := Button.new()
		bt.text = o[0]
		bt.focus_mode = Control.FOCUS_NONE
		bt.pressed.connect(o[1])
		hb.add_child(bt)
	add_child(help)
	help.visible = Game.cfg["started"] and not Game.cfg.has("umani") and Game.replay.is_empty() and not Game.inst.autotest and not _con_guida()
	_fill_help()


## La guida parte da sola la prima volta, oppure quando la si chiede dal menu. Mai su una partita ripresa.
func _con_guida() -> bool:
	return Game.cfg["started"] and not Game.cfg.has("umani") and Game.replay.is_empty() and Game.ripresa.is_empty() and not Game.inst.autotest \
		and not "--shot" in OS.get_cmdline_user_args() and (Game.vuole_guida or not Keys.guida_vista)


func apri_guida() -> void:
	if get_node_or_null("Guida") == null:
		add_child(Guida.new())


func _fill_help() -> void:
	var names: Array = []
	for a in ["esercito", "villici", "villico_inattivo", "soldati_inattivi", "municipio", "allarme", "tipo_successivo",
			"attackmove", "patrol", "explore", "stop", "elimina", "bell", "eject", "pausa", "schermo", "aiuto"]:
		names.append(Keys.label(a))
	help_label.text = HELP_TEXT % names
	# mai più grande della finestra: se il testo non ci sta, si scorre
	var v := get_viewport().get_visible_rect().size
	help_scorri.custom_minimum_size = Vector2(minf(1100.0, v.x - 80.0), minf(860.0, v.y - 130.0))
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


func open_keys() -> void:
	Game.inst.add_child(KeysPanel.new())


func back_to_menu() -> void:
	if not Game.inst.game_over:
		Game.inst.save_replay()
		Game.inst.salva_auto()
	if Rete.inst != null:
		Rete.inst.lascia()
	Game.scorda_online()
	Game.replay = {}
	Game.cfg["started"] = false
	get_tree().reload_current_scene()


func _build_end() -> void:
	end_panel = PanelContainer.new()
	end_panel.add_theme_stylebox_override("panel", _panel_style(0.97))
	end_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	end_panel.add_child(vb)
	end_label = Label.new()
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_label.add_theme_font_size_override("font_size", 30)
	vb.add_child(end_label)
	var btn := Button.new()
	btn.text = "Menu"
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(back_to_menu)
	vb.add_child(btn)
	guarda = Button.new()  # online: chi è stato sconfitto può restare a guardare gli altri
	guarda.text = "Resta a guardare"
	guarda.focus_mode = Control.FOCUS_NONE
	guarda.pressed.connect(func(): end_panel.visible = false)
	guarda.visible = false
	vb.add_child(guarda)
	end_panel.visible = false
	add_child(end_panel)


func help_visible() -> bool:
	return help.visible


func toggle_help() -> void:
	help.visible = not help.visible
	_fill_help()


func show_message(t: String) -> void:
	msg_label.text = t
	msg_t = 3.0


func show_end(loser: int, come: String) -> void:
	var g := Game.inst
	guarda.visible = false
	end_label.text = ("Sconfitta.\n" if loser == g.me or (g.vincitore >= 0 and Data.nemici(g.vincitore, g.me)) else "Vittoria!\n") + come
	end_panel.visible = true


## Online: sei stato sconfitto, ma gli altri continuano.
func sei_fuori(come: String) -> void:
	end_label.text = "Sconfitta.\n%s\nGli altri continuano la partita." % come
	guarda.visible = true
	end_panel.visible = true
	Game.inst.fog.disabled = true  # chi guarda vede tutta la mappa
	Game.inst.fog.visible = false


## Notizie importanti: restano più a lungo dei messaggi comuni.
func annuncia(t: String) -> void:
	msg_label.text = t
	msg_t = 7.0


## Riquadro in alto a destra: di chi è il luogo storico e quanto manca alla fine.
func _build_mete() -> void:
	mete = PanelContainer.new()
	mete.add_theme_stylebox_override("panel", _panel_style(0.82))
	mete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mete_label = RichTextLabel.new()
	mete_label.bbcode_enabled = true
	mete_label.fit_content = true
	mete_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	mete_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mete.add_child(mete_label)
	add_child(mete)


func _refresh_mete() -> void:
	var g := Game.inst
	var righe: Array = []
	for l in g.luoghi:
		var di: String = "da conquistare" if l.faction == Data.NEUTRALI else "è " + Data.fazione(l.faction)["del"]
		righe.append("[color=#%s]%s: %s[/color]" % [_tinta(l.faction), l.d["name"], di])
	var paesi := g.borghi.filter(func(b): return b.faction == g.me).size()
	if not g.borghi.is_empty():
		righe.append("[color=#%s]Borghi tuoi: %d su %d[/color]" % [_tinta(g.me if paesi > 0 else Data.NEUTRALI), paesi, g.borghi.size()])
	for f in [g.me] + range(Data.NEUTRALI).filter(func(q): return q != g.me):
		for v in [[g.tenuta[f], Data.TENUTA_LUOGO, "col luogo storico"], [g.gloria[f], Data.TENUTA_DUOMO, "col Duomo"]]:
			if v[0] > 0.0:
				var s := maxi(0, int(v[1] - v[0]))
				righe.append("[color=#%s]%s vince %s fra %d:%02d[/color]" % [_tinta(f), Data.chi(f), v[2], s / 60, s % 60])
	var s: Dictionary = g.eventi.stato[g.me]
	for v in [["malcontento", "Malcontento", Data.MUGUGNO, Data.SCIOPERO], ["paura", "Paura", Data.PAURA_STREGHE * 0.6, Data.PAURA_STREGHE]]:
		if s[v[0]] >= 1.0:
			var col := "b9d08a" if s[v[0]] < v[2] else ("f0c860" if s[v[0]] < v[3] else "ff8a70")
			righe.append("[color=#%s]%s %d[/color]" % [col, v[1], int(s[v[0]])])
	if s["peste"]:
		righe.append("[color=#ff8a70]Peste: malati %d, case infette %d[/color]" % [g.eventi.malati(g.me).size(), g.eventi.infette(g.me).size()])
	for t in g.trucchi.righe():
		righe.append("[color=#ffd76a]%s[/color]" % t)
	mete.visible = not righe.is_empty() and Game.cfg["started"]
	var t := "\n".join(righe)
	if mete_label.text != t:
		mete_label.text = t
		mete.reset_size()
	mete.position = Vector2(get_viewport().get_visible_rect().size.x - mete.size.x - 10.0, 52.0)


func _tinta(f: int) -> String:
	return Data.fazione(f)["color"].lightened(0.45).to_html(false)


func show_replay_end() -> void:
	if not end_panel.visible:
		end_label.text = "Fine della registrazione."
		end_panel.visible = true


func on_selection_changed() -> void:
	refresh_t = 0.0


func _process(delta: float) -> void:
	var g := Game.inst
	msg_t -= delta
	msg_label.visible = msg_t > 0.0
	pause_label.visible = g.paused if not Rete.in_gioco() else Rete.inst.pausa
	refresh_t -= delta
	if refresh_t > 0.0:
		return
	refresh_t = 0.2
	if minimap_dirty:
		minimap_dirty = false
		minimap.refresh_texture()
	var res: Dictionary = g.factions[g.me]["res"]
	for r in res_labels:
		res_labels[r].text = "∞" if g.trucchi.infinita(g.me, r) else str(int(res[r]))
		var addetti: int = bottom.lavoro.get(r, []).size()
		lav_labels[r].text = "×%d" % addetti if addetti > 0 else ""
	age_label.text = Data.AGES[g.age(g.me) - 1]
	var s := g.season()
	var left := int(g.season_time_left())
	season_label.text = "%s, anno %d (%d:%02d)" % [Data.SEASONS[s], g.year(), left / 60, left % 60]
	season_label.add_theme_color_override("font_color",
		[Color(0.6, 0.9, 0.5), Color(0.95, 0.85, 0.4), Color(0.9, 0.6, 0.3), Color(0.75, 0.88, 1.0)][s])
	var fs: Dictionary = g.factions[g.me]
	pop_label.text = "Popolazione %d/%d" % [fs["pop"], fs["cap"]]
	pop_label.add_theme_color_override("font_color",
		Color(1.0, 0.5, 0.4) if fs["pop"] >= fs["cap"] else Color(0.9, 0.9, 0.85))
	var secs := int(g.game_time)
	time_label.text = "%02d:%02d" % [secs / 60, secs % 60]
	_refresh_mete()
	_refresh_commands()


func _tasto(k: int) -> String:
	return Data.TRAIN_KEYS[k] if k < Data.TRAIN_KEYS.size() else ""


func compute_commands() -> Array:
	var g := Game.inst
	var cmds: Array = []
	var own: Array = g.sel_own_units()
	var workers: Array = g.sel_own_workers()
	var b = g.sel_own_building()
	if workers.any(func(u): return u.builds()):
		for entry in Data.BUILD_MENU:
			var bd: Dictionary = Data.BUILDINGS[entry[0]]
			if not Data.allowed_for(bd, g.me) or (entry[0] == "duomo" and not g.duomo_costruibile()):
				continue
			var locked := not g.can_build(g.me, entry[0])
			var tip: String = bd["desc"]
			if locked:
				tip = "Richiede l'%s.\n%s" % [Data.AGES[int(bd.get("age", 1)) - 1], tip]
			cmds.append({"id": "build:" + entry[0], "label": bd.get("btn", bd["name"]), "act": "build:" + entry[0], "cost": bd["cost"],
				"tip": tip, "locked": locked})
	if not own.is_empty():
		if own.size() > workers.size():
			cmds.append({"id": "attackmove", "label": "Attacco-mov.", "act": "attackmove", "cost": {},
				"tip": "Le unità marciano e combattono chi incontrano."})
			if workers.is_empty():
				if own.any(func(u): return u.type_id == "esploratore"):
					cmds.append({"id": "explore", "label": "Esplora", "act": "explore", "cost": {},
						"tip": "Esplora liberamente: va da solo verso le terre mai viste. Un altro ordine lo interrompe."})
				cmds.append({"id": "patrol", "label": "Pattuglia", "act": "patrol", "cost": {},
					"tip": "Vanno avanti e indietro fino al punto scelto e attaccano chi incontrano."})
		cmds.append({"id": "stop", "label": "Fermati", "act": "stop", "cost": {}, "tip": "Interrompe ogni ordine."})
	elif b != null and b.built:
		var tr: Array = b.d.get("trains", [])
		if b.milano:  # sono troppe per una pagina sola
			tr = tr.slice(0, 13) if pagina_milano == 0 else tr.slice(13)
			cmds.append({"id": "pagina", "label": "Altre unità", "key": "F", "cost": {}, "tip": "Mostra le altre unità che il Duomo di Milano sa addestrare."})
		var k := 0
		for ut in tr:
			if g.al_limite(g.me, ut):
				cmds.append({"id": "train:" + ut, "label": Data.UNITS[ut]["name"], "key": _tasto(k), "cost": Data.UNITS[ut]["cost"],
					"tip": "Ne hai già il massimo: %d." % int(Data.UNITS[ut]["limit"]), "locked": true})
				k += 1
				continue
			if not g.can_train(g.me, ut) and not b.milano:
				var ud0: Dictionary = Data.UNITS[ut]
				if Data.allowed_for(ud0, g.me):
					cmds.append({"id": "train:" + ut, "label": ud0["name"], "key": _tasto(k), "cost": ud0["cost"],
						"tip": "Richiede l'%s.\n%s" % [Data.AGES[int(ud0["age"]) - 1], ud0["desc"]], "locked": true})
					k += 1
				continue
			var ud: Dictionary = Data.UNITS[ut]
			cmds.append({"id": "train:" + ut, "label": ud["name"], "key": _tasto(k), "cost": ud["cost"],
				"tip": ud["desc"] + "\nMaiusc: 5 in coda."})
			k += 1
		if b.type_id == "municipio" and g.age(g.me) < 4:
			var nxt := g.age(g.me) + 1
			var problem := g.age_up_problem(g.me)
			cmds.append({"id": "age", "label": Data.AGES[nxt - 1], "act": "age",
				"cost": Data.AGE_UP[nxt]["cost"], "tip": "Avanza all'%s.\n%s" % [Data.AGES[nxt - 1],
				problem if problem != "" else "Pronto."], "locked": problem != "" and not g.factions[g.me]["aging"]})
		var ki := 0
		for id in Data.TECHS:
			var td: Dictionary = Data.TECHS[id]
			if td["at"] != b.type_id or g.factions[g.me]["techs"].has(id):
				continue
			if td.has("needs") and not g.factions[g.me]["techs"].has(td["needs"]):
				continue
			var why := g.tech_problem(g.me, id)
			cmds.append({"id": "tech:" + id, "label": td["name"], "key": Data.TECH_KEYS[ki], "cost": td["cost"],
				"tip": "Ricerca. " + td["desc"] + ("\n" + why if why != "" else ""),
				"locked": why != "" and g.can_afford(g.me, td["cost"])})
			ki += 1
		if b.type_id == "municipio":
			cmds.append({"id": "bell", "label": "Campana", "act": "bell", "cost": {},
				"tip": "Tutti i villici corrono al riparo in municipio, torri e castelli. Ogni tre al riparo, una freccia in più."})
			var st: Dictionary = g.eventi.stato[g.me]
			var ora: Dictionary = Data.TASSE[st["tasse"]]
			var poi: Dictionary = Data.TASSE[(int(st["tasse"]) + 1) % Data.TASSE.size()]
			cmds.append({"id": "tasse", "label": "Tasse: " + ora["nome"].to_lower(), "key": "T", "cost": {},
				"tip": "Adesso: %s. Clic: %s.\nOgni villico versa argento, ma il malcontento sale. Oltre %d i villici lavorano a metà, oltre %d si ribellano." % [
				ora["nome"].to_lower(), poi["nome"].to_lower(), int(Data.SCIOPERO), int(Data.RIVOLTA)]})
			if st["malcontento"] >= Data.MUGUGNO or st["rivolta"]:
				cmds.append({"id": "concedi", "label": "Ascolta le richieste", "key": "S", "cost": Data.CONCESSIONE,
					"tip": "Toglie le tasse e calma gli animi. Se c'è una rivolta, i contadini tornano ai campi."})
		var malate: Array = g.active_buildings().filter(func(q): return q.infetta > 0.0)
		if not malate.is_empty():
			cmds.append({"id": "quarantena", "label": "Riapri" if malate[0].chiusa else "Quarantena", "key": "Q", "cost": {},
				"tip": "Una casa chiusa non contagia nessuno, ma non dà popolazione finché il morbo non passa."})
		if not b.garrison.is_empty():
			cmds.append({"id": "eject", "label": "Tutti fuori", "act": "eject", "cost": {},
				"tip": "Chi è al riparo esce e riprende il lavoro."})
		if b.type_id == "chiesa":
			cmds.append({"id": "alms", "label": "Elemosina", "key": "E", "cost": {"fede": int(Data.ALMS_FAITH)},
				"gain": "+%d C" % int(Data.ALMS_FOOD), "tip": "La chiesa distribuisce cibo: %d di fede per %d di cibo." % [
				int(Data.ALMS_FAITH), int(Data.ALMS_FOOD)]})
			cmds.append({"id": "processione", "label": "Processione", "key": "R", "cost": Data.PROCESSIONE,
				"locked": g.eventi.stato[g.me]["processione"] > 0.0,
				"tip": "Le reliquie attraversano il paese: i malati trovano sollievo, paura e malcontento calano. Una ogni due minuti."})
		if b.d.get("market", false):
			for pair in [["cibo", "Q", "A"], ["legno", "W", "S"], ["pietra", "E", "D"]]:
				var rt: String = pair[0]
				cmds.append({"id": "sell:" + rt, "label": "Vendi " + Data.RES_LABEL[rt].to_lower(), "key": pair[1],
					"cost": {rt: 100}, "gain": "+%d Ag" % g.market_price(g.me, rt),
					"tip": "Vendi 100 di %s per %d d'argento." % [Data.RES_LABEL[rt].to_lower(), g.market_price(g.me, rt)]})
			for pair in [["cibo", "Q", "A"], ["legno", "W", "S"], ["pietra", "E", "D"]]:
				var rt: String = pair[0]
				cmds.append({"id": "buy:" + rt, "label": "Compra " + Data.RES_LABEL[rt].to_lower(), "key": pair[2],
					"cost": {"argento": g.market_buy_price(g.me, rt)},
					"tip": "Compra 100 di %s per %d d'argento." % [Data.RES_LABEL[rt].to_lower(), g.market_buy_price(g.me, rt)]})
			var sp: String = Data.fazione(Game.inst.me)["special"]
			cmds.append({"id": "sellspecial", "label": "Vendi " + Data.RES_LABEL[sp].to_lower(), "key": "F",
				"cost": {sp: 1}, "gain": "+%d Ag" % int(Data.SPECIAL_PRICE[sp] * 20),
				"tip": "Vendi fino a 20 di %s a %.1f d'argento l'uno." % [Data.RES_LABEL[sp].to_lower(), Data.SPECIAL_PRICE[sp]]})
		if not b.queue.is_empty():
			cmds.append({"id": "cancel", "label": "Annulla", "act": "cancel", "cost": {},
				"tip": "Toglie l'ultima voce dalla coda e restituisce le risorse."})
	if b != null and b.milano:
		for c in cmds:  # solo le prime quattro hanno un tasto
			c["key"] = c.get("key", "")
	if own.is_empty() and b != null and not b is Luogo:  # anche un cantiere
		cmds.append({"id": "delete", "label": "Distruggi", "act": "elimina", "cost": {},
			"tip": "Abbatte ciò che hai selezionato. Serve un secondo clic per confermare.\nRecuperi il %d%% dei materiali: %s." % [
			roundi(Data.RICICLO * 100), g.riciclo_testo(g.sel_own_buildings().filter(func(q): return not q is Luogo))]})
	for c in cmds:
		if c.has("act"):
			c["key"] = Keys.label(c["act"])
			c["code"] = Keys.code(c["act"])
		else:
			c["code"] = OS.find_keycode_from_string(c["key"])
	return cmds


func refresh_commands_now() -> void:
	current_commands = compute_commands()


func _refresh_commands() -> void:
	current_commands = compute_commands()
	bottom.queue_redraw()
