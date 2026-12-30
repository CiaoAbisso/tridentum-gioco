class_name Rete
extends Node
## Le partite online. Ogni computer fa girare la partita intera e ci si scambia solo gli ordini, divisi in turni:
## un turno si gioca quando sono arrivati gli ordini di tutti, quindi tutti vedono la stessa cosa.
## I messaggi passano da ripetitori pubblici gratuiti (vedi Mqtt), cifrati con una chiave ricavata dal codice della stanza.
## Un messaggio perso non fa danni: ogni invio ripete gli ordini che gli altri non hanno ancora confermato.
## Questo nodo sta fuori dalla scena, così sopravvive quando la partita si carica.

signal cambiata  # la stanza va ridisegnata

const VERSIONE := "21"  # chi ha una versione diversa non può entrare: le partite non resterebbero uguali
const RIPETITORI := ["wss://broker.hivemq.com:8884/mqtt", "wss://broker.emqx.io:8084/mqtt", "wss://test.mosquitto.org:8081/mqtt"]
const LETTERE := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # senza le lettere che si confondono con le cifre
const LUNGO := 6
const PASSI := 5  # passi di gioco in un turno: sei turni al secondo
const ANTICIPO_MIN := 2
const ANTICIPO_MAX := 9
const MEMORIA := 80  # turni tenuti da parte per chi li avesse persi
const CONTROLLO := 12  # ogni quanti turni si confrontano le partite
const PEZZO := 24000
const SILENZIO := 12.0  # secondi senza notizie prima di poter andare avanti senza qualcuno
const MODI := {"tutti": "Tutti contro tutti", "insieme": "Insieme contro il computer", "squadre": "Due contro due"}

enum F { STANZA, PARTITA, SALUTI }

static var inst: Rete
static var server: Array = RIPETITORI

var fase := F.STANZA
var ospite := false  # vero per chi entra, falso per chi ha creato la stanza
var codice := ""
var io := ""  # il mio numero, a caso
var nome := ""
var linee: Array = []
var errore := ""
var _k_cifra := PackedByteArray()
var _k_firma := PackedByteArray()
var _visti := {}  # i messaggi arrivano una volta per ogni ripetitore: conta il primo
var _n := 0
var _ora := 0.0
var _dopo := 0.0
var _dopo_ping := 0.0

# la stanza
var persone: Array = []  # {"id", "nome", "popolo", "visto"}: la prima è chi ha creato la stanza
var scelte := {"modo": "tutti", "computer": 0, "mappa": "adige", "misura": "media", "diff": "normale", "eventi": true}
var vuole := -1
var _capo_visto := 0.0

# la partita
var posto := 0
var posti: Array = []  # chi siede a ogni posto
var nomi: Array = []
var via: Dictionary = {}  # l'annuncio di partenza, da ripetere a chi non l'ha sentito
var turno := 0
var sotto := 0
var pausa := false
var trattenuti: Array = []  # ordini dati durante la pausa
var ultimo := -1  # l'ultimo turno che ho già spedito
var coda: Array = []
var ordini: Array = []  # per ogni posto: turno -> ordini
var fino: Array = []  # per ogni posto: fin dove ho ricevuto senza buchi
var presi: Array = []  # per ogni posto: fin dove quello ha ricevuto i miei
var fuori := {}  # posto -> ultimo turno valido di chi non c'è più
var sanno := {}  # posto -> chi quel giocatore sa già fuori
var sentito: Array = []
var andata: Array = []  # millisecondi di andata e ritorno
var impronte := {}
var loro := {}  # impronte arrivate prima di avere la mia
var fermo_da := 0.0
var togliendo := {}  # posto -> {chi ha risposto: fin dove}
var tolto := false  # gli altri sono andati avanti senza di me
var riallinea := false
var riallinei := 0
var stato_mio := {}  # la fotografia della partita, per chi si deve riallineare
var _stato_chiesto := false
var _arrivo := {}
var _dopo_stato := 0.0


static func in_gioco() -> bool:
	return inst != null and inst.fase == F.PARTITA


static func _nuova() -> Rete:
	if inst != null:
		inst._smonta()
	var r := Rete.new()
	inst = r
	r.io = Crypto.new().generate_random_bytes(8).hex_encode()
	r.process_mode = Node.PROCESS_MODE_ALWAYS
	Game.inst.get_tree().root.add_child.call_deferred(r)
	return r


static func crea(chi: String, popolo: int, fisso := "") -> void:
	var r := _nuova()
	r.nome = pulito(chi)
	for i in LUNGO:
		r.codice += LETTERE[Crypto.new().generate_random_bytes(1)[0] % LETTERE.length()]
	if fisso != "":
		r.codice = fisso
	for k in ["mappa", "misura", "diff", "eventi"]:
		r.scelte[k] = Game.cfg[k]
	r.persone = [{"id": r.io, "nome": r.nome, "popolo": popolo, "visto": 0.0}]
	r._collega()


static func entra(chi: String, popolo: int, cod: String) -> void:
	var r := _nuova()
	r.ospite = true
	r.nome = pulito(chi)
	r.vuole = popolo
	r.codice = codice_pulito(cod)
	r._collega()


static func codice_pulito(t: String) -> String:
	var out := ""
	for c in t.to_upper():
		if c in LETTERE:
			out += c
	return out


static func pulito(t: String) -> String:
	t = t.strip_edges().replace("[", "").replace("]", "").replace("%", "").replace("\n", " ").left(14)
	return t if t != "" else "Senza nome"


func _collega() -> void:
	var k := ("tridentum/" + codice).sha256_buffer()
	for i in 5000:
		k = _sha(k)
	_k_cifra = _sha(k + "cifra".to_utf8_buffer())
	_k_firma = _sha(k + "firma".to_utf8_buffer())
	var canale := "tridentum/" + _sha(k + "canale".to_utf8_buffer()).hex_encode().left(24)
	for u in server:
		var l := Mqtt.new(u, canale)
		l.arrivato.connect(_arriva)
		linee.append(l)


static func _sha(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish()


func collegata() -> bool:
	return linee.any(func(l): return l.pronto)


func _smonta() -> void:
	for l in linee:
		l.chiudi()
		l.passo(0.0)
	linee.clear()
	if inst == self:
		inst = null
	queue_free()


## Si torna al menu o si chiude il gioco. In partita gli altri lo sanno subito, senza aspettare.
func lascia() -> void:
	if fase == F.PARTITA and not tolto:
		_prepara_saluti()
	elif fase == F.STANZA:
		_manda({"k": "ciao"})
		_smonta()
	else:
		_smonta()


func saluta() -> void:
	if fase != F.SALUTI:
		lascia()
	for i in 20:
		if inst == null:
			return
		await get_tree().process_frame


func _prepara_saluti() -> void:
	ultimo += 1
	ordini[posto][ultimo] = coda + [{"k": "resign"}]
	fase = F.SALUTI
	_dopo = 0.0
	for i in 5:
		get_tree().create_timer(0.4 * i, true, false, true).timeout.connect(_manda_saluti)
	_manda_saluti()
	for l in linee:
		l.passo(0.0)
	get_tree().create_timer(2.5, true, false, true).timeout.connect(_smonta)


func _manda_saluti() -> void:
	var m := _pacco()
	m["k"] = "addio"
	m["l"] = ultimo
	_manda(m)


# ================================================================ messaggi

func _process(_d: float) -> void:
	var adesso := Time.get_ticks_msec() / 1000.0
	var delta := adesso - _ora if _ora > 0.0 else 0.0  # secondi veri, anche se il gioco rallenta o corre
	_ora = adesso
	for l in linee.duplicate():
		l.passo(delta)
	if fase == F.STANZA:
		_passo_stanza(delta)
	elif fase == F.PARTITA:
		_passo_partita(delta)


func _manda(m: Dictionary) -> void:
	_n += 1
	m["da"] = io
	m["n"] = _n
	var b := var_to_bytes(m)
	while b.size() % 16 != 0:
		b.append(0)
	var iv := Crypto.new().generate_random_bytes(16)
	var a := AESContext.new()
	a.start(AESContext.MODE_CBC_ENCRYPT, _k_cifra, iv)
	var c := iv + a.update(b)
	a.finish()
	c = _firma(c) + c
	for l in linee:
		l.scrivi(c)


func _firma(c: PackedByteArray) -> PackedByteArray:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA256, _k_firma)
	h.update(c)
	return h.finish().slice(0, 16)


func _arriva(b: PackedByteArray) -> void:
	if b.size() < 48 or b.size() % 16 != 0 or _firma(b.slice(16)) != b.slice(0, 16):
		return
	var a := AESContext.new()
	a.start(AESContext.MODE_CBC_DECRYPT, _k_cifra, b.slice(16, 32))
	var v = bytes_to_var(a.update(b.slice(32)))
	a.finish()
	if typeof(v) != TYPE_DICTIONARY or typeof(v.get("da")) != TYPE_STRING or typeof(v.get("k")) != TYPE_STRING or v["da"] == io:
		return
	var segno := "%s/%s" % [v["da"], v.get("n", 0)]
	if _visti.has(segno):
		return
	_visti[segno] = true
	if _visti.size() > 4000:
		for k in _visti.keys().slice(0, 2000):
			_visti.erase(k)
	if v["k"] == "ping":
		_manda({"k": "pong", "a": v["da"], "t": v["t"]})
	elif fase == F.STANZA:
		_in_stanza(v)
	elif fase == F.PARTITA:
		_in_partita(v)


# ================================================================ la stanza

func _passo_stanza(delta: float) -> void:
	_dopo -= delta
	if _dopo > 0.0:
		return
	_dopo = 1.0
	if not collegata():
		return
	if ospite:
		if persone.is_empty():
			_capo_visto = maxf(_capo_visto, 0.0)
		elif _ora - _capo_visto > 12.0 and errore == "":
			persone.clear()
			errore = "Chi ha creato la stanza non risponde più."
			cambiata.emit()
		_manda({"k": "ospite", "nome": nome, "vuole": vuole, "ver": VERSIONE})
		return
	var prima := persone.size()
	persone = persone.filter(func(p): return p["id"] == io or _ora - p["visto"] < 8.0)
	if persone.size() != prima:
		_sistema()
	annuncia()


func annuncia() -> void:
	if not ospite:
		_manda({"k": "stanza", "ver": VERSIONE, "persone": persone.map(func(p): return {"id": p["id"], "nome": p["nome"], "popolo": p["popolo"]}), "scelte": scelte})


func _in_stanza(v: Dictionary) -> void:
	match v["k"]:
		"ospite":
			if ospite or v.get("ver") != VERSIONE:
				return
			var chi: Array = persone.filter(func(p): return p["id"] == v["da"])
			var p: Dictionary
			if chi.is_empty():
				if persone.size() >= 4:
					return
				p = {"id": v["da"], "nome": pulito(str(v.get("nome", ""))), "popolo": _libero(int(v.get("vuole", 0))), "visto": _ora}
				persone.append(p)
				_sistema()
			else:
				p = chi[0]
				p["visto"] = _ora
				var q := int(v.get("vuole", -1))
				if q == p["popolo"] or q < 0 or q > 3 or persone.any(func(x): return x["popolo"] == q):
					return
				p["popolo"] = q
			cambiata.emit()
			annuncia()
		"ciao":
			if ospite:
				if not persone.is_empty() and persone[0]["id"] == v["da"]:
					persone.clear()
					errore = "La stanza è stata chiusa."
					cambiata.emit()
			else:
				persone = persone.filter(func(p): return p["id"] != v["da"])
				_sistema()
				annuncia()
		"stanza":
			if not ospite:
				return
			_capo_visto = _ora
			if v.get("ver") != VERSIONE:
				errore = "Avete due versioni diverse del gioco: scaricate tutti la stessa."
				cambiata.emit()
				return
			var nuove: Array = v["persone"]
			var chi: Array = nuove.filter(func(p): return p["id"] == io)
			var e := "" if not chi.is_empty() or nuove.size() < 4 else "La stanza è piena."
			if not chi.is_empty() and (vuole < 0 or nuove.any(func(p): return p["id"] != io and p["popolo"] == vuole)):
				vuole = chi[0]["popolo"]
			if nuove != persone or v["scelte"] != scelte or e != errore:
				persone = nuove
				scelte = v["scelte"]
				errore = e
				cambiata.emit()
		"via":
			if ospite and io in v["posti"] and v["cfg"].get("mappa") in Mappa.ELENCO:
				_comincia(v)


func _libero(q: int) -> int:
	for p in [q, 0, 1, 2, 3]:
		if p >= 0 and p <= 3 and not persone.any(func(x): return x["popolo"] == p):
			return p
	return 0


## Scelte possibili col numero di persone che c'è adesso.
func _sistema() -> void:
	var n := persone.size()
	scelte["computer"] = clampi(scelte["computer"], 0, 4 - n)
	if scelte["modo"] == "insieme":
		if n == 4:
			scelte["modo"] = "tutti"
		else:
			scelte["computer"] = maxi(1, scelte["computer"])
	if scelte["modo"] == "squadre":
		scelte["computer"] = 4 - n
	cambiata.emit()


func scegli(k: String, v: Variant) -> void:
	scelte[k] = v
	_sistema()
	annuncia()


func scegli_popolo(q: int) -> void:
	if ospite:
		vuole = q
		_dopo = 0.0
	elif not persone.any(func(x): return x["popolo"] == q):
		persone[0]["popolo"] = q
		annuncia()
	cambiata.emit()


func problema() -> String:
	if persone.size() < 2:
		return "Aspetta che entri almeno un'altra persona."
	return ""


## Chi ha creato la stanza fa partire tutti.
func parti() -> void:
	if ospite or problema() != "":
		return
	var popoli: Array = persone.map(func(p): return p["popolo"])
	var liberi: Array = range(4).filter(func(p): return not p in popoli)
	liberi.shuffle()
	popoli.append_array(liberi.slice(0, scelte["computer"]))
	var n := popoli.size()
	var squadre: Array = range(n)
	if scelte["modo"] == "insieme":
		squadre = range(n).map(func(i): return 0 if i < persone.size() else 1)
	elif scelte["modo"] == "squadre":
		squadre = range(n).map(func(i): return i / 2)
	var c := {"started": true, "faction": 0, "rivale": -1, "diff": scelte["diff"], "season": Game.cfg["season"], "seed": randi() % 1000000, "win": Game.cfg["win"],
		"luogo": "caso", "partita": randi() % 1000000, "eventi": scelte["eventi"], "mappa": scelte["mappa"], "misura": scelte["misura"], "avversari": n - 1,
		"umani": persone.size(), "nomi": persone.map(func(p): return p["nome"]), "popoli": popoli, "squadre": squadre}
	via = {"k": "via", "cfg": c, "posti": persone.map(func(p): return p["id"])}
	for i in 3:
		_manda(via.duplicate(true))
	_comincia(via)


func _comincia(v: Dictionary) -> void:
	via = {"k": "via", "cfg": v["cfg"], "posti": v["posti"]}
	posti = v["posti"]
	posto = posti.find(io)
	nomi = v["cfg"]["nomi"]
	fase = F.PARTITA
	for i in posti.size():
		ordini.append({})
		fino.append(-1)
		presi.append(-1)
		sentito.append(_ora)
		andata.append(150.0)
	_produci()
	Game.replay = {}
	Game.ripresa = {}
	Game.cfg = v["cfg"].duplicate(true)
	get_tree().reload_current_scene()


# ================================================================ la partita

func ordine(c: Dictionary) -> void:
	coda.append(c)


func vivi() -> Array:
	return range(posti.size()).filter(func(s): return not fuori.has(s))


func altri() -> Array:
	return vivi().filter(func(s): return s != posto)


## Fa da riferimento: il primo di quelli che ci sono ancora.
func capo() -> int:
	var v := vivi().filter(func(s): return not togliendo.has(s) and (s == posto or _ora - sentito[s] < SILENZIO))
	return v[0] if not v.is_empty() else posto


func _ha(s: int, t: int) -> bool:
	return ordini[s].has(t) or (fuori.has(s) and t > fuori[s])


## Chiamata dal gioco prima di ogni passo. Falso: si sta fermi, per una pausa o perché mancano gli ordini di qualcuno.
func passo(g: Game) -> bool:
	if tolto or riallinea:
		return false
	if sotto == 0:
		if _stato_chiesto:
			_fotografa(g)
		if not range(posti.size()).all(func(s): return _ha(s, turno)):
			return false
		fermo_da = _ora
		if turno % CONTROLLO == 0:
			_controlla(turno, hash([g.state_hash(), g.rng.state, Game.next_sid, g.tick]))
		for s in posti.size():
			if fuori.has(s) and turno == fuori[s] + 1:
				_accetta(s, {"k": "computer"}, g)
			for c in ordini[s].get(turno, []):
				if typeof(c) == TYPE_DICTIONARY and c.has("k"):
					_accetta(s, c.duplicate(), g)
			ordini[s].erase(turno - MEMORIA)
		turno += 1
		_produci()
		_manda(_pacco())
	sotto = (sotto + 1) % PASSI
	if pausa:
		return false
	for c in trattenuti:
		g.pending.append([g.tick + 1, c])
	trattenuti.clear()
	return true


func _accetta(s: int, c: Dictionary, g: Game) -> void:
	c["f"] = s
	if c["k"] == "pausa":
		pausa = not pausa
		g.hud.show_message("%s ha %s." % [nomi[s], "messo in pausa" if pausa else "tolto la pausa"])
	else:
		trattenuti.append(c)


## Prepara i miei turni un po' in anticipo, quanto basta perché arrivino in tempo agli altri.
func _produci() -> void:
	var lento := 0.0
	for s in altri():
		lento = maxf(lento, andata[s])
	var anticipo := clampi(ceili((lento * 0.5 + 60.0) / (1000.0 * PASSI / Engine.physics_ticks_per_second)) + 1, ANTICIPO_MIN, ANTICIPO_MAX)
	while ultimo < turno - 1 + anticipo:
		ultimo += 1
		ordini[posto][ultimo] = coda
		coda = []
	fino[posto] = ultimo


func _pacco() -> Dictionary:
	var da := ultimo
	for s in altri():
		da = mini(da, presi[s])
	da = maxi(da + 1, ultimo - 40)
	var c := []
	for t in range(da, ultimo + 1):
		c.append(ordini[posto].get(t, []))
	var ultima := -1
	for t in impronte:
		ultima = maxi(ultima, t)
	return {"k": "t", "s": posto, "da_t": da, "c": c, "ho": fino.duplicate(), "h": [ultima, impronte.get(ultima, 0)], "fuori": fuori.duplicate(), "att": riallinea}


func _passo_partita(delta: float) -> void:
	if tolto:
		return
	_dopo -= delta
	_dopo_ping -= delta
	if _dopo_ping <= 0.0:
		_dopo_ping = 2.0
		_manda({"k": "ping", "t": Time.get_ticks_msec()})
	if _dopo <= 0.0:
		_dopo = 0.3
		if _ora - fermo_da > 0.3:
			_manda(_pacco())
		if not togliendo.is_empty():
			_porta_avanti_uscita()
	if riallinea:
		_dopo_stato -= delta
		if _dopo_stato <= 0.0:
			_dopo_stato = 0.7
			_chiedi_stato()


func _in_partita(v: Dictionary) -> void:
	var s := posti.find(v["da"])
	if s < 0 or s == posto or fuori.has(s):
		return
	sentito[s] = _ora
	match v["k"]:
		"pong":
			if v.get("a") == io:
				var q := float(Time.get_ticks_msec() - int(v["t"]))
				andata[s] = clampf(maxf(q, lerpf(andata[s], q, 0.2)), 10.0, 3000.0)
		"ospite", "stanza":
			if v["k"] == "ospite":  # non ha sentito il via
				_manda(via.duplicate(true))
		"t", "addio":
			if not togliendo.has(s):
				_prendi(s, int(v["da_t"]), v["c"])
			presi[s] = maxi(presi[s], int(v["ho"][posto]))
			sanno[s] = v["fuori"]
			for f in v["fuori"]:
				if f == posto:
					_sono_tolto()
					return
				if not fuori.has(f):  # qualcuno è uscito e io non lo sapevo ancora
					if fino[f] >= int(v["fuori"][f]):
						_escluso(f, int(v["fuori"][f]))
					else:
						if not togliendo.has(f):
							togliendo[f] = {}
						_manda({"k": "togli?", "x": f})
			if v["k"] == "addio" and fino[s] >= int(v["l"]):
				fuori[s] = int(v["l"])
				togliendo.erase(s)
				Game.inst.hud.annuncia("%s ha lasciato la partita." % nomi[s])
			else:
				_confronta(s, v["h"])
		"togli?":
			var x := int(v["x"])
			if x != posto and x >= 0 and x < posti.size():
				if not togliendo.has(x) and not fuori.has(x):
					togliendo[x] = {}
				_manda({"k": "togli!", "x": x, "l": fuori.get(x, fino[x]), "c": _recenti(x)})
		"togli!":
			var x := int(v["x"])
			if togliendo.has(x):
				for t in v["c"]:
					if not ordini[x].has(t):
						ordini[x][t] = v["c"][t]
				_avanza(x)
				togliendo[x][s] = int(v["l"])
		"togli":
			var x := int(v["x"])
			if x == posto:
				_sono_tolto()
			elif not fuori.has(x) and s <= posto:
				for t in v["c"]:
					if not ordini[x].has(t):
						ordini[x][t] = v["c"][t]
				_escluso(x, int(v["l"]))
		"stato?":
			if v.get("a") == posto:
				if not _stato_chiesto and (stato_mio.is_empty() or int(v["dopo"]) >= int(stato_mio["turno"])):
					_stato_chiesto = true
				if not stato_mio.is_empty() and int(v["dopo"]) < int(stato_mio["turno"]):
					var tot: int = ceili(float(stato_mio["b"].size()) / PEZZO)
					_manda({"k": "stato", "a": s, "turno": stato_mio["turno"], "tot": tot, "lungo": stato_mio["lungo"]})
					for i in (v["mancano"] if not v["mancano"].is_empty() else range(mini(6, tot))):
						_manda({"k": "pezzo", "a": s, "turno": stato_mio["turno"], "i": i, "b": stato_mio["b"].slice(i * PEZZO, (i + 1) * PEZZO)})
		"stato":
			if riallinea and v["a"] == posto and _arrivo.get("turno", -1) != v["turno"]:
				_arrivo["turno"] = v["turno"]
				_arrivo["tot"] = v["tot"]
				_arrivo["lungo"] = v["lungo"]
				_arrivo["pezzi"] = {}
		"pezzo":
			if riallinea and v["a"] == posto and _arrivo.get("turno", -1) == v["turno"]:
				_arrivo["pezzi"][v["i"]] = v["b"]
				if _arrivo["pezzi"].size() == _arrivo["tot"]:
					_riparti()
				elif _arrivo["pezzi"].size() % 6 == 0:
					_dopo_stato = 0.0


func _prendi(s: int, da: int, c: Array) -> void:
	for i in c.size():
		var t := da + i
		if t > fino[s] and t < turno + 200 and not ordini[s].has(t) and typeof(c[i]) == TYPE_ARRAY:
			ordini[s][t] = c[i]
	_avanza(s)


func _avanza(s: int) -> void:
	while ordini[s].has(fino[s] + 1):
		fino[s] += 1


# ---------------------------------------------------------------- chi cade

## Chi stiamo aspettando, e da quanti secondi. Vuoto se tutto scorre.
func attesa() -> Array:
	if tolto or fase != F.PARTITA:
		return []
	var t := _ora - fermo_da
	if t < 1.2:
		return []
	return [range(posti.size()).filter(func(s): return not _ha(s, turno)), t]


## Si può andare avanti senza chi non risponde? Lo decide il primo di quelli rimasti.
func si_puo_togliere() -> Array:
	return altri().filter(func(s): return _ora - sentito[s] >= SILENZIO and not togliendo.has(s))


func togli(quali: Array) -> void:
	for x in quali:
		if not togliendo.has(x):
			togliendo[x] = {}
	_porta_avanti_uscita()


## Prima si chiede a tutti fin dove hanno sentito chi è caduto, poi si decide per tutti lo stesso ultimo turno.
func _porta_avanti_uscita() -> void:
	if capo() != posto:
		return
	var chiedo := altri().filter(func(s): return not togliendo.has(s))
	for x in togliendo.keys():
		if fuori.has(x):
			if not chiedo.all(func(s): return sanno.get(s, {}).has(x)):
				_manda({"k": "togli", "x": x, "l": fuori[x], "c": _recenti(x)})
			else:
				togliendo.erase(x)
		elif chiedo.all(func(s): return togliendo[x].has(s)):
			_manda({"k": "togli", "x": x, "l": fino[x], "c": _recenti(x)})
			_escluso(x, fino[x])
		else:
			_manda({"k": "togli?", "x": x})


func _recenti(x: int) -> Dictionary:
	var c := {}
	for t in range(maxi(0, fino[x] - 40), fino[x] + 1):
		if ordini[x].has(t):
			c[t] = ordini[x][t]
	return c


func _escluso(x: int, ult: int) -> void:
	_avanza(x)
	for t in ordini[x].keys():
		if t > ult:
			ordini[x].erase(t)
	fuori[x] = ult
	if capo() != posto:
		togliendo.erase(x)
	Game.inst.hud.annuncia("%s non risponde più: al suo posto gioca il computer." % nomi[x])


func _sono_tolto() -> void:
	if not tolto:
		tolto = true
		for l in linee:
			l.chiudi()


# ---------------------------------------------------------------- le partite sono uguali?

func _controlla(t: int, h: int) -> void:
	impronte[t] = h
	impronte.erase(t - CONTROLLO * 20)
	for s in loro.keys():
		if loro[s][0] <= t:
			var v: Array = loro[s]
			loro.erase(s)
			_confronta(s, v)


## Se la mia partita è diversa da quella di riferimento, me la faccio mandare e riparto da lì.
func _confronta(s: int, v: Array) -> void:
	if int(v[0]) < 0 or riallinea:
		return
	if not impronte.has(v[0]):
		if v[0] > turno - 1:
			loro[s] = v
		return
	if impronte[v[0]] != v[1] and s == capo():
		riallinei += 1
		print("RETE partita diversa al turno ", v[0], ": mi riallineo")
		riallinea = true
		_arrivo = {"dopo": v[0]}
		_dopo_stato = 0.0


func _chiedi_stato() -> void:
	if capo() == posto:  # quello a cui chiedevo è caduto: tocca a me fare da riferimento
		riallinea = false
		return
	var m := []
	if _arrivo.has("tot"):
		m = range(_arrivo["tot"]).filter(func(i): return not _arrivo["pezzi"].has(i)).slice(0, 12)
	_manda({"k": "stato?", "a": capo(), "dopo": _arrivo["dopo"], "mancano": m})


func _fotografa(g: Game) -> void:
	_stato_chiesto = false
	var st := Salvataggio.stato(g)
	st["rete"] = {"pausa": pausa, "trattenuti": trattenuti.duplicate(true)}
	st["cfg"]["sostituiti"] = g.sostituiti.duplicate()
	st["partita"].erase("groups")
	st["partita"].erase("cmd_log")
	var b := var_to_bytes(st)
	stato_mio = {"turno": turno, "lungo": b.size(), "b": b.compress(FileAccess.COMPRESSION_ZSTD)}
	print("RETE fotografia al turno ", turno, ": ", stato_mio["b"].size(), " byte")


func _riparti() -> void:
	var b := PackedByteArray()
	for i in _arrivo["tot"]:
		b.append_array(_arrivo["pezzi"][i])
	var st = bytes_to_var(b.decompress(clampi(_arrivo["lungo"], 1, 1 << 27), FileAccess.COMPRESSION_ZSTD))
	if typeof(st) != TYPE_DICTIONARY or not st.has("rete"):
		_arrivo = {"dopo": _arrivo["dopo"]}
		return
	var g := Game.inst
	st["vista"] = [g.visuale.posto, g.visuale.zoom]
	var gruppi := {}
	for k in g.groups:
		gruppi[k] = g.groups[k].filter(func(e): return Game.alive(e)).map(func(e): return {"#": e.sid})
	st["partita"]["groups"] = gruppi
	st["partita"]["cmd_log"] = []
	turno = _arrivo["turno"]
	sotto = 0
	pausa = st["rete"]["pausa"]
	trattenuti = st["rete"]["trattenuti"]
	impronte.clear()
	loro.clear()
	riallinea = false
	fermo_da = _ora
	_produci()  # la fotografia può essere più avanti di dove ero: senza i miei ordini si fermerebbero tutti
	_manda(_pacco())
	Game.ripresa = st
	get_tree().reload_current_scene()
