class_name Trucchi
extends RefCounted
## I codici segreti. Uno scherzo fuori dal tono storico: finché nessuno ne scrive uno, `stato` è vuoto e la partita
## è identica a prima. Un codice è un ordine come gli altri ({"k": "trucco"}): entra nella registrazione e nei salvataggi.

const DURATA := 300.0  # secondi: poi il codice va riscritto
const INFINITO := 9999.0
const PERSONE := 50  # i cavalieri d'oro di Nomi
const STALLE := 10

## codice -> [che cosa fa, spiegazione]
const CODICI := {
	"Cipollotti666": ["scorte", "Tutte le risorse infinite per 5 minuti"],
	"Gretacucinaaltop": ["cibo", "Cibo infinito per 5 minuti"],
	"Chiaravivaiogrosso": ["legno", "Legno infinito per 5 minuti"],
	"Zambocapodanno": ["argento", "Argento infinito per 5 minuti"],
	"Patroclotech": ["ultima_era", "Tutto all'ultima era: edifici e ricerche"],
	"Anitababywhite": ["inverno", "Inverno per 5 minuti"],
	"grOSS": ["scala", "Nessun ostacolo per 5 minuti: tutte le unità scalano monti e case"],
	"Liquidpioneer93": ["cavalieri", "I tuoi villici diventano cavalieri"],
	"Musacatwoman": ["gatti", "I cervi diventano gatti che difendono le tue unità per 5 minuti"],
	"Rechdance": ["ballo", "I tuoi villici ballano"],
	"LaserLoris": ["laser", "I tuoi miliziani sparano laser per 5 minuti. Colpiscono anche i tuoi!"],
	"MartinGodOfWar": ["martin", "Arriva Martin, dio della guerra. La seconda volta sta col nemico"],
	"Anastasiaslavaukraini": ["fiori", "I colpi del Martin nemico sono innocui per 60 secondi"],
	"Leopoldox": ["lite", "I nemici si combattono fra loro per 30 secondi"],
	"Isabellaswing": ["case", "Le case degli avversari diventano tue"],
	"Sosipower": ["pegaso", "Pegaso e i fulmini sul municipio avversario"],
	"ValentinaAI": ["sacrificio", "I tuoi villici muoiono e cadono tutti gli edifici avversari"],
	"BonaMILANESE": ["milano", "Il municipio diventa il Duomo di Milano e addestra tutte le unità"],
	"Olloseiunmito": ["rovereto", "Il castello di Rovereto è tuo"],
	"Perghemjack": ["nomi", "Nomi è tuo, con 10 stalle e 50 cavalieri d'oro. Solo dove c'è Nomi"],
	"Alviseviateatro": ["mori", "Mori è tuo e passi all'era successiva. Solo dove c'è Mori"],
}

const FINE := {"inverno": "Il gelo se ne va: torna la stagione giusta.", "scala": "Monti e case tornano a essere ostacoli.",
	"laser": "I miliziani hanno finito i laser.", "ballo": "La musica finisce: si torna al lavoro.",
	"lite": "I nemici hanno fatto pace.", "fiori": "Martin è di nuovo pericoloso!", "gatti": "I gatti tornano nel bosco e ridiventano cervi.",
	"scorte": "Le scorte infinite sono finite."}
const NOMI_ATTIVI := {"inverno": "Inverno perenne", "scala": "Nessun ostacolo", "laser": "Laser dei miliziani", "ballo": "Si balla",
	"lite": "Nemici in lite", "fiori": "Martin innocuo", "gatti": "Gatti di guardia"}

var g: Game
## nome del trucco -> secondo di gioco in cui finisce. In più: "scorte" {risorsa: [fine, quanto c'era prima]},
## "martin" quanti ne sono arrivati, "cervi" {sid del gatto: [casella, cibo, chi segue]}, "fulmini" [{p, fine, chi}].
var stato := {}


func _init(gioco: Game) -> void:
	g = gioco


## Il codice così com'è scritto nell'elenco, senza badare a maiuscole e spazi; "" se non esiste.
static func riconosci(testo: String) -> String:
	var t := testo.strip_edges().replace(" ", "").to_lower()
	for c in CODICI:
		if c.to_lower() == t:
			return c
	return ""


func attivo(nome: String) -> bool:
	return not stato.is_empty() and float(stato.get(nome, 0.0)) > g.game_time


func manca(nome: String) -> float:
	return float(stato.get(nome, 0.0)) - g.game_time


func infinita(f: int, r: String) -> bool:
	return f == 0 and stato.has("scorte") and stato["scorte"].has(r)


## Righe per il riquadro in alto a destra.
func righe() -> Array:
	var out: Array = []
	for r in stato.get("scorte", {}):
		out.append([Data.RES_LABEL[r] + " infinito" if r in ["cibo", "legno", "argento"] else Data.RES_LABEL[r] + " infinita" if r in ["pietra", "fede"] else "", stato["scorte"][r][0] - g.game_time])
	if out.size() > 4:
		out = [["Tutte le risorse infinite", out[0][1]]]
	for n in NOMI_ATTIVI:
		if attivo(n):
			out.append([NOMI_ATTIVI[n], manca(n)])
	return out.filter(func(q): return q[0] != "").map(func(q): return "%s %d:%02d" % [q[0], int(q[1]) / 60, int(q[1]) % 60])


# ---------------------------------------------------------------- scrivere un codice

func esegui(f: int, codice: String) -> void:
	if not CODICI.has(codice):
		return
	var cosa: String = CODICI[codice][0]
	var testo := ""
	match cosa:
		"scorte":
			testo = _scorte(f, Data.RES_ORDER, "Risorse infinite per 5 minuti.")
		"cibo", "legno", "argento":
			testo = _scorte(f, [cosa], "%s infinito per 5 minuti." % Data.RES_LABEL[cosa])
		"ultima_era":
			testo = _ultima_era(f)
		"inverno":
			stato["inverno"] = g.game_time + DURATA
			testo = "Cala un inverno che non passa: dura 5 minuti."
		"scala":
			stato["scala"] = g.game_time + DURATA
			testo = "Nessun ostacolo per 5 minuti: si scala tutto, monti e case."
		"laser":
			stato["laser"] = g.game_time + DURATA
			testo = "I miliziani sparano laser per 5 minuti. Attento: colpiscono anche i tuoi!"
		"ballo":
			stato["ballo"] = g.game_time + 32.0
			testo = "Musica! I villici ballano."
		"lite":
			stato["lite"] = g.game_time + 30.0
			testo = "I nemici litigano: per 30 secondi si combattono fra loro."
		"fiori":
			if _martin_nemici(f).is_empty():
				testo = "Nessun Martin nemico in giro."
			else:
				stato["fiori"] = g.game_time + 60.0
				testo = "Per 60 secondi Martin lancia solo fiori: attaccalo adesso!"
		"cavalieri":
			testo = _cavalieri(f)
		"gatti":
			testo = _gatti(f)
		"martin":
			testo = _martin(f)
		"case":
			testo = _case(f)
		"pegaso":
			testo = _pegaso(f)
		"sacrificio":
			testo = _sacrificio(f)
		"milano":
			testo = _milano(f)
		"rovereto":
			testo = _rovereto(f)
		"nomi":
			testo = _nomi(f)
		"mori":
			testo = _mori(f)
	if f == g.me:
		g.hud.annuncia(testo)
		g.hud.sfx.play("era")


func _avversari(f: int) -> Array:
	return range(Data.NEUTRALI).filter(func(q): return q != f and not g.factions[q]["fuori"])


func _municipio(f: int):
	var mio: Array = g.buildings.filter(func(b): return b.faction == f and b.type_id == "municipio" and b.built and not b.dead)
	return mio[0] if not mio.is_empty() else null


func _scorte(f: int, quali: Array, testo: String) -> String:
	if not stato.has("scorte"):
		stato["scorte"] = {}
	for r in quali:
		var prima: float = stato["scorte"][r][1] if stato["scorte"].has(r) else g.factions[f]["res"][r]
		stato["scorte"][r] = [g.game_time + DURATA, prima]
		g.factions[f]["res"][r] = INFINITO
	return testo


func _svuota_ricerche(f: int) -> void:
	for b in g.buildings + g.luoghi:
		if b.faction == f:
			for i in range(b.queue.size() - 1, -1, -1):
				if b.queue[i] == "@eta" or b.queue[i].begins_with("#"):
					g.cancel_train(b, i, b.queue[i])


func _ultima_era(f: int) -> String:
	_svuota_ricerche(f)
	g.factions[f]["age"] = 4
	for id in Data.TECHS:
		if Data.allowed_for(Data.TECHS[id], f):
			g.factions[f]["techs"][id] = 2
	g.somma_ricerche(f)
	_rinnova(f)
	return "%s: edifici, unità e ricerche al massimo." % Data.AGES[3]


func _rinnova(f: int) -> void:
	for b in g.buildings:
		if b.faction == f and not b.dead:
			b.rinnova()


## Toglie un'unità dal gioco senza farla cadere.
func _via(u: Unit) -> void:
	if u.inside != null:
		u.inside.garrison.erase(u)
		u.inside = null
	u.sparisce = true
	u.die()


func _cavalieri(f: int) -> String:
	for b in g.buildings.filter(func(q): return q.faction == f):
		b.eject_all(false)
	var vv: Array = g.units.filter(func(u): return u.faction == f and u.type_id == "villico")
	for v in vv:
		var p: Vector2 = v.position
		_via(v)
		g.spawn_unit("cavaliere", f, p)
	return "%d villici sono diventati cavalieri." % vv.size() if not vv.is_empty() else "Non hai villici."


func _case(f: int) -> String:
	var n := 0
	for b in g.buildings:
		if b.type_id == "casa" and b.faction != f and b.faction < Data.NEUTRALI and not b.dead:
			b.faction = f
			b.visible = true
			b.rinnova()
			n += 1
	return "%d case degli avversari ora sono tue." % n if n > 0 else "Gli avversari non hanno case."


## Un luogo o un borgo passa di mano come se fosse stato conquistato.
func _conquista(l: Luogo, f: int) -> void:
	for u in l.difensori:
		if Game.alive(u):
			u.die()
	l.presa = 0.0
	l.hp = maxf(l.hp, l.max_hp * Data.PORTA_PRESA) if not l is Borgo else l.hp
	if l.faction != f:
		g.on_luogo_preso(l, f)
	for q in l.cells():
		g.fog.esplora(f, q, 3)


func _borgo(nome: String):
	for b in g.borghi:
		if b.d["name"] == nome:
			return b
	return null


func _rovereto(f: int) -> String:
	if not Mappa.ha_luogo("rovereto"):
		return "Rovereto non è su questa mappa: prova la Val d'Adige media o grande, o il Trentino intero."
	var l = g.evoca_luogo("rovereto", f)
	if l == null:
		return "Il castello non può comparire: dove sta Rovereto c'è già un edificio."
	for q in l.cells():
		g.fog.esplora(f, q, 3)
	return "Il castello di Rovereto è tuo."


## Le caselle libere e raggiungibili più vicine a un punto, a cerchi.
func _libere(c: Vector2i, n: int, raggio := 30) -> Array:
	var out: Array = []
	for r in range(0, raggio):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and g.raggiunte.has(q) and not g.grids[0].is_point_solid(q):
					out.append(q)
					if out.size() >= n:
						return out
	return out


func _nomi(f: int) -> String:
	var l = _borgo("Nomi")
	if l == null:
		return "Nomi non c'è su questa mappa: prova la Val d'Adige."
	_conquista(l, f)
	var centro := Data.cell_of(l.position)
	var stalle := g.buildings.filter(func(b): return b.faction == f and b.type_id == "stalla" and b.position.distance_to(l.position) < 34.0 * Data.TILE).size()
	while stalle < STALLE:
		var c := g.find_build_spot("stalla", centro, 4, 32)
		if c.x < 0:
			break
		g.place_building("stalla", c, f, true)
		stalle += 1
	var vivi := g.units.filter(func(u): return u.faction == f and u.type_id == "cav_oro").size()
	for q in _libere(centro, PERSONE - vivi):
		g.spawn_unit("cav_oro", f, Data.cell_center(q))
	return "Nomi è tuo, con %d stalle e %d cavalieri dalla corazza d'oro." % [stalle, PERSONE]


func _mori(f: int) -> String:
	var l = _borgo("Mori")
	if l == null:
		return "Mori non c'è su questa mappa: prova la Val d'Adige grande."
	_conquista(l, f)
	if g.age(f) >= 4:
		return "Mori è tuo."
	for b in g.buildings:
		if b.faction == f and "@eta" in b.queue:
			g.cancel_train(b, b.queue.find("@eta"), "@eta")
	g.factions[f]["age"] = g.age(f) + 1
	_rinnova(f)
	return "Mori è tuo ed entri nell'%s." % Data.AGES[g.age(f) - 1]


func _milano(f: int) -> String:
	var b = _municipio(f)
	if b == null:
		return "Non hai un municipio."
	if b.milano:
		return "Il Duomo di Milano c'è già."
	b.milano = true
	b.diventa_milano()
	b.hp = b.max_hp
	g.hud.on_selection_changed()
	return "O mia bela Madunina! Il municipio è il Duomo di Milano: addestra tutte le unità."


## Cadono gli edifici degli avversari; castelli e borghi non si distruggono, quindi tornano liberi.
func _sacrificio(f: int) -> String:
	var vv: Array = g.units.filter(func(u): return u.faction == f and u.is_worker())
	if vv.is_empty():
		return "Non hai villici da sacrificare."
	for b in g.buildings.filter(func(q): return q.faction == f):
		b.eject_all(false)
	for v in vv:
		v.die()
	var nemici: Array = g.buildings.filter(func(b): return b.faction != f and b.faction < Data.NEUTRALI)
	for b in nemici:
		b.die()
	for l in g.luoghi + g.borghi:
		if l.faction != f and l.faction != Data.NEUTRALI:
			while not l.queue.is_empty():
				g.cancel_train(l)
			l.faction = Data.NEUTRALI
			l.presa = 0.0
			l.queue_redraw()
	return "%d villici si sono sacrificati: %d edifici avversari sono caduti." % [vv.size(), nemici.size()]


# ---------------------------------------------------------------- Martin

func _martin_nemici(f: int) -> Array:
	return g.units.filter(func(u): return u.type_id == "martin" and u.faction != f)


## Il primo sta con chi scrive, il secondo con un avversario, e così via.
func _martin(f: int) -> String:
	stato["martin"] = int(stato.get("martin", 0)) + 1
	var mio: bool = stato["martin"] % 2 == 1
	var chi := f
	if not mio:
		var altri := _avversari(f)
		if altri.is_empty():
			return "Non ci sono avversari."
		chi = altri[0]
	var casa = _municipio(chi)
	var c: Vector2i = Data.cell_of(casa.position) + Vector2i(0, 4) if casa != null else g.base_cells[chi]
	var posti := _libere(c, 1)
	var u := g.spawn_unit("martin", chi, Data.cell_center(posti[0] if not posti.is_empty() else c))
	u.guarda = Vector2(1, 1)
	if mio:
		return "MARTIN, DIO DELLA GUERRA, combatte per te."
	u.cmd_move(Data.cell_center(g.base_cells[f]), true)
	return "Un altro MARTIN sta con %s e viene verso di te! Serve un codice per renderlo innocuo." % Data.fazione(chi)["il"]


## Un colpo di Martin: una palla di fuoco che scoppia, poi un laser dagli occhi, a turno.
func colpo_martin(u: Unit, t) -> void:
	u.colpi += 1
	var innocuo: bool = attivo("fiori") and u.faction != 0
	var fuoco: bool = u.colpi % 2 == 1
	if fuoco:
		g.effects.add_palla(u.position, t.position, innocuo)
		g.hud.sfx.qui("fuoco", u.position)
	else:
		g.effects.add_laser(u.position, t.position, 268.0, innocuo)
		g.hud.sfx.qui("laser", u.position)
	if innocuo:
		return
	var danno := float(u.d["atk"])
	var p: Vector2 = t.position
	t.take_damage(danno, u)
	if fuoco:
		for v in g.units_near(p, 1.5 * Data.TILE, -1, u.faction):
			if v != t:
				v.take_damage(danno * 0.5, u)


# ---------------------------------------------------------------- gatti

func _gatti(f: int) -> String:
	if not stato.has("cervi"):
		stato["cervi"] = {}
	var n := 0
	for r in g.resources.filter(func(q): return q.kind == "cervi" and not q.dead):
		var c: Vector2i = r.cell
		var cibo: float = r.amount
		r.deplete()
		var u := g.spawn_unit("gatto", f, Data.cell_center(c))
		stato["cervi"][u.sid] = [c, cibo, -1]
		n += 1
	if n == 0 and stato["cervi"].is_empty():
		stato.erase("cervi")
		return "Non ci sono cervi su questa mappa."
	stato["gatti"] = g.game_time + DURATA
	return "Miao! %d cervi sono diventati gatti: per 5 minuti seguono le tue unità e le difendono." % stato["cervi"].size()


func _guida_gatti() -> void:
	var amici: Array = []
	for sid in stato["cervi"].keys():
		var u = g.by_id.get(sid)
		if not Game.alive(u):
			stato["cervi"].erase(sid)
			continue
		if u.state == Unit.S.ATTACK:
			continue
		var chi = g.by_id.get(stato["cervi"][sid][2])
		if not Game.alive(chi) or chi.faction != u.faction:
			if amici.is_empty():
				amici = g.units.filter(func(q): return q.faction == u.faction and q.type_id != "gatto" and q.inside == null)
				if amici.is_empty():
					return
			chi = amici[int(sid) % amici.size()]
			stato["cervi"][sid][2] = chi.sid
		var posto: Vector2 = chi.position + Vector2(34, 0).rotated(float(int(sid) * 97 % 628) / 100.0)
		if u.position.distance_to(posto) > 70.0:
			u.cmd_move(posto, true)


func _fine_gatti() -> void:
	for sid in stato.get("cervi", {}):
		var u = g.by_id.get(sid)
		if not Game.alive(u):
			continue
		var c: Vector2i = stato["cervi"][sid][0]
		_via(u)
		var posti := _libere(c, 1, 12)
		if not posti.is_empty():
			g.add_resource("cibo", posti[0], stato["cervi"][sid][1], "cervi")
	stato.erase("cervi")


# ---------------------------------------------------------------- Pegaso

func _pegaso(f: int) -> String:
	var mira = null
	var casa := Data.cell_center(g.base_cells[f])
	for b in g.buildings:
		if b.type_id == "municipio" and b.faction != f and b.faction < Data.NEUTRALI and b.built and not b.dead and b.hp > 1.0 \
				and (mira == null or b.position.distance_to(casa) < mira.position.distance_to(casa)):
			mira = b
	if mira == null:
		return "Nessun municipio avversario da colpire."
	if not stato.has("fulmini"):
		stato["fulmini"] = []
	stato["fulmini"].append({"p": mira.position, "fine": g.game_time + 10.0, "poi": g.game_time + 1.0, "chi": mira.sid})
	g.fog.esplora(f, Data.cell_of(mira.position), 7)
	if not g.headless:
		g.effects.add_child(Pegaso.crea(mira.position))
	g.center_on(mira.position) if f == g.me and not g.autotest else null
	return "Dal cielo scende Pegaso!"


func _colpi_di_pegaso() -> void:
	for q in stato["fulmini"]:
		if g.game_time < q["poi"]:
			continue
		q["poi"] += 1.0
		var b = g.by_id.get(q["chi"])
		if Game.alive(b) and b is Building:
			b.eject_all(false)
			b.hp = minf(b.hp, 1.0)
			b.queue_redraw()
		g.effects.add_fulmine(q["p"])
		g.hud.sfx.qui("tuono", q["p"])
		for u in g.units_near(q["p"], 6.0 * Data.TILE):
			g.effects.add_fulmine(u.position, 0.5)
			u.take_damage(150.0, null)
	stato["fulmini"] = stato["fulmini"].filter(func(q): return q["fine"] >= g.game_time)
	if stato["fulmini"].is_empty():
		stato.erase("fulmini")


# ---------------------------------------------------------------- lite e laser

## Vero se a può colpire b anche se sono dalla stessa parte.
func in_lite(a: Unit, b) -> bool:
	return attivo("lite") and a.faction != 0 and a.faction < Data.NEUTRALI and b is Unit and b.faction != 0 and b.faction < Data.NEUTRALI and a != b


func _litiga() -> void:
	var loro: Array = g.units.filter(func(u): return u.faction != 0 and u.faction < Data.NEUTRALI and u.inside == null and not u.dead)
	for u in loro:
		if float(u.d["atk"]) <= 0.0 or (Game.alive(u.target) and in_lite(u, u.target) and u.state == Unit.S.ATTACK):
			continue
		var meglio = null
		var bd := INF
		for v in loro:
			if v != u and not v.dead:
				var dd: float = u.position.distance_squared_to(v.position)
				if dd < bd:
					bd = dd
					meglio = v
		if meglio != null:
			u.clear_orders()
			u.cmd_attack(meglio)
			if u.type_id == "ariete":  # l'ariete sa colpire solo gli edifici: qui fa un'eccezione
				u.target = meglio
				u.state = Unit.S.ATTACK


const LASER_LUNGO := 7.0 * Data.TILE

func _spara_laser() -> void:
	for u in g.units.filter(func(q): return q.faction == 0 and q.type_id == "milizia" and q.inside == null):
		if u.dead or (g.tick + u.sid) % 30 != 0:
			continue
		var e = g.nearest_enemy(0, u.position, LASER_LUNGO)
		if e == null and (g.tick + u.sid) % 90 != 0:
			continue
		var verso: Vector2 = (e.position - u.position) if e != null else u.guarda.rotated(float((g.tick * 7 + u.sid * 131) % 628) / 100.0)
		if verso.length() < 1.0:
			verso = Vector2(1, 1)
		u.guarda = verso
		var fine: Vector2 = u.position + verso.normalized() * LASER_LUNGO
		u.cd = maxf(u.cd, 0.5)
		g.effects.add_laser(u.position, fine, 34.0, false)
		g.hud.sfx.qui("laser", u.position)
		_brucia(u, u.position, fine)


## Tutto quello che sta sulla linea si fa male: nemici, amici, edifici, alberi.
func _brucia(chi: Unit, a: Vector2, b: Vector2) -> void:
	var visti := {}
	var passi := int(a.distance_to(b) / 16.0)
	for v in g.units_near((a + b) * 0.5, a.distance_to(b) * 0.5 + 20.0):
		if v != chi and Geometry2D.get_closest_point_to_segment(v.position, a, b).distance_to(v.position) <= v.radius + 4.0:
			v.take_damage(60.0, chi)
	for i in range(1, passi + 1):
		var c := Data.cell_of(a.lerp(b, float(i) / passi))
		if not g.in_bounds(c):
			break
		var o = g.occ[c.y * Game.W + c.x]
		if o == null or visti.has(o) or not Game.alive(o):
			continue
		visti[o] = true
		if o is ResourceNode:
			if o.res_type == "legno":
				o.deplete()
		elif o is Luogo:
			o.take_damage(120.0, chi)
		else:
			o.take_damage(120.0, chi)


# ---------------------------------------------------------------- a ogni passo

func passo() -> void:
	if stato.has("scorte"):
		for r in stato["scorte"].keys():
			var v: Array = stato["scorte"][r]
			if v[0] > g.game_time:
				g.factions[0]["res"][r] = INFINITO
			else:
				g.factions[0]["res"][r] = v[1]
				stato["scorte"].erase(r)
		if stato["scorte"].is_empty():
			stato.erase("scorte")
			_fine("scorte")
	if stato.has("fulmini"):
		_colpi_di_pegaso()
	if attivo("laser"):
		_spara_laser()
	if g.tick % 15 == 0:
		if attivo("lite"):
			_litiga()
		if stato.has("cervi") and attivo("gatti"):
			_guida_gatti()
	for n in NOMI_ATTIVI:
		if stato.has(n) and stato[n] <= g.game_time:
			stato.erase(n)
			if n == "gatti":
				_fine_gatti()
			elif n == "scala":
				_fine_scala()
			_fine(n)


func _fine(n: String) -> void:
	g.hud.show_message(FINE[n])


## Chi era salito dove non si passa scende sulla casella buona più vicina.
func _fine_scala() -> void:
	for u in g.units:
		if u.inside != null:
			continue
		var c := Data.cell_of(u.position)
		if not g.raggiunte.has(c) or g.grids[u.faction].is_point_solid(c):
			var posti := _libere(c, 1, 60)
			if not posti.is_empty():
				u.position = Data.cell_center(posti[0])
				u.reset_physics_interpolation()
		u.guard_pos = u.position
		if u.state == Unit.S.MOVE:
			u._path_to(u.move_goal)
		else:
			u.path = PackedVector2Array()
			u.path_i = 0


## Pegaso vola sopra il municipio e se ne va. Solo da vedere.
class Pegaso extends Node2D:
	const VOLO := 10.0
	var t := 0.0
	var qui := Vector2.ZERO

	static func crea(p: Vector2) -> Pegaso:
		var n := Pegaso.new()
		n.qui = Arte.iso(p)
		n.material = Unit.chiaro()
		return n

	func _process(delta: float) -> void:
		if Game.inst.paused:
			return
		t += delta
		if t > VOLO + 1.5:
			queue_free()
			return
		# scende da sinistra in alto, volteggia, riparte a destra
		var su := Vector2(0, -190)
		if t < 1.5:
			position = qui + su + Vector2(-900, -620) * pow(1.0 - t / 1.5, 1.6)
		elif t < VOLO:
			position = qui + su + Vector2(sin(t * 1.3 - 1.95) * 34.0, sin(t * 2.6) * 14.0)
		else:
			position = qui + su + Vector2(900, -620) * pow((t - VOLO) / 1.5, 1.6)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 190), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 52.0, Color(0.05, 0.06, 0.1, 0.25))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var a := Arte.punti("pegaso")
		var q: Array = a[5][int(t * 11.0) % 8]
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		draw_texture_rect_region(Arte.tex("pegaso"), Rect2(Vector2(q[4], q[5]) - Vector2(a[2], a[3]) + Vector2(0, 110), Vector2(q[2], q[3])), Rect2(q[0], q[1], q[2], q[3]))
