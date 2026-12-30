class_name Sfx
extends Node
## Colonna sonora, effetti e ambiente. Ascolta la partita e non la cambia mai: la casualità è sua, fuori dalla simulazione.

const CARTELLA := "res://suoni/%s.ogg"
const CANALI := ["Musica", "Effetti", "Ambiente"]
const MUSICA_DB := -10.0  # in partita la musica sta sotto
const MENU_DB := -5.0
const DISSOLVENZA := 2.5
const DOPO_BATTAGLIA := 18.0  # secondi di calma prima che la battaglia sfumi
const RESPIRO := 1.5  # secondi fra un brano e l'altro: la musica non si ferma mai
const PARTITA := 20  # brani lunghi, "partita_1.ogg" e seguenti: quelli che ci sono entrano nel giro da soli
const DI_STAGIONE := {1: 0, 2: 0, 3: 1, 4: 1, 5: 2, 6: 2, 7: 3, 8: 3}  # per quale stagione è nato un brano lungo
const DI_POPOLO := {9: 0, 10: 1, 11: 2, 12: 3}
const VARIANTI := {"battaglia": ["battaglia", "battaglia_2", "battaglia_3"], "menu": ["menu", "menu_2"]}
const STAGIONI := ["primavera", "estate", "autunno", "inverno"]
const VOCI := 10  # effetti del mondo che possono suonare insieme

## Effetti con tre varianti: volume e pausa minima fra due uguali.
const MONDO := {
	"scure": [-9.0, 0.11], "piccone": [-11.0, 0.11], "martello": [-10.0, 0.11], "falce": [-13.0, 0.15],
	"spada": [-7.0, 0.09], "freccia": [-8.0, 0.08], "balestra": [-7.0, 0.09], "archibugio": [-4.0, 0.08],
	"bombarda": [-1.0, 0.12], "ariete": [-3.0, 0.15], "crollo": [-2.0, 0.2], "cade": [-7.0, 0.12],
	"passi_neve": [-17.0, 0.3], "valanga": [0.0, 1.0],
	"laser": [-9.0, 0.07], "fuoco": [-5.0, 0.15], "tuono": [-1.0, 0.4],
}
const SOLI := ["clic", "ordine", "costruito", "valanga", "era", "corno", "campana", "conquista", "ev_peste", "ev_rivolta",
	"ev_streghe", "stagione", "neve", "laser", "fuoco", "tuono"]

var brano := ""  # che cosa suona adesso; "" = solo ambiente
var _suoni := {}
var _ultimo := {}
var _voci: Array = []
var _segnali: Array = []
var _musica: Array = []  # due lettori, per la dissolvenza
var _attivo := 0
var _ambiente := {}
var _caso := RandomNumberGenerator.new()
var _colpi := 0.0
var _battaglia := 0.0
var _pausa := 0.0
var _giro: Array = []  # i brani ancora da suonare: "stagione", il tema del popolo e quelli in più
var _adesso := "stagione"
var _finito := false
var _variante := {}  # ultima versione sentita di "battaglia" e "menu"
var _t := 0.0


func _ready() -> void:
	if Game.inst.headless:
		set_process(false)
		return
	_caso.randomize()
	prepara_canali()
	for id in SOLI:
		_suoni[id] = [load(CARTELLA % id)]
	for id in MONDO:
		if not _suoni.has(id):
			_suoni[id] = [1, 2, 3].map(func(i): return load(CARTELLA % ("%s_%d" % [id, i])))
	for i in 4:
		_segnali.append(_lettore("Effetti"))
	for i in 2:
		_musica.append(_lettore("Musica"))
		_musica[i].finished.connect(_fine_brano.bind(i))
	for id in ["amb_estate", "amb_inverno", "amb_villaggio"]:
		var p := _lettore("Ambiente")
		p.stream = _ciclo(id)
		p.volume_db = -60.0
		_ambiente[id] = p
	for i in VOCI:
		var p := AudioStreamPlayer2D.new()
		p.bus = "Effetti"
		p.max_distance = 2600.0
		p.panning_strength = 0.7
		Game.inst.effects.add_child(p)
		_voci.append(p)


## I tre canali con il volume scelto nelle opzioni.
static func prepara_canali() -> void:
	Keys._load()
	for c in CANALI:
		var i := AudioServer.get_bus_index(c)
		if i < 0:
			i = AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, c)
			AudioServer.set_bus_send(i, "Master")
		var v: float = Keys.volumi[c]
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.0)


func _lettore(canale: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = canale
	add_child(p)
	return p


func _ciclo(id: String) -> AudioStreamOggVorbis:
	var s: AudioStreamOggVorbis = load(CARTELLA % id)
	s.loop = true
	return s


# ---------------------------------------------------------------- effetti

## Un segnale per chi gioca: si sente uguale ovunque guardi.
func play(id: String) -> void:
	if not _suoni.has(id):
		return
	for p in _segnali:
		if not p.playing:
			p.stream = _suoni[id][0]
			p.volume_db = -12.0 if id in ["clic", "ordine"] else -6.0
			p.play()
			return


## Un suono del mondo: si sente solo se il punto è sullo schermo e in vista.
func qui(id: String, p: Vector2) -> void:
	if _voci.is_empty() or Game.inst.autotest or not Game.cfg["started"]:
		return
	var ora := Time.get_ticks_msec() / 1000.0
	if ora - float(_ultimo.get(id, -9.0)) < MONDO[id][1]:
		return
	var q := Arte.iso(p)
	if not Game.inst.view_rect().grow(120.0).has_point(q) or not Game.inst.fog.is_visible_pos(p):
		return
	for v in _voci:
		if not v.playing:
			_ultimo[id] = ora
			v.position = q
			v.stream = _suoni[id][_caso.randi() % _suoni[id].size()]
			v.volume_db = MONDO[id][0]
			v.pitch_scale = _caso.randf_range(0.95, 1.05)
			v.play()
			return


## Un colpo dato in combattimento, con l'arma di chi lo dà.
func colpo(chi: Unit, contro) -> void:
	if _voci.is_empty():
		return
	var g := Game.inst
	if g.me in [chi.faction, contro.faction]:
		_colpi += 1.0
		if _colpi >= 4.0:
			_battaglia = DOPO_BATTAGLIA
	var id := "spada"
	if chi.type_id == "ariete":
		id = "ariete"
	elif chi.d.get("cannon", false):
		id = "bombarda"
	elif chi.d.get("gun", false) or chi.d.get("fire", false):
		id = "archibugio"
	elif chi.type_id in ["cacciatore", "bal_cavallo", "bal_galea"]:
		id = "balestra"
	elif chi.d.get("pierce", false):
		id = "freccia"
	qui(id, chi.position)


## Il rumore del lavoro, allo stesso ritmo del gesto disegnato (6 fotogrammi a 7 al secondo).
func lavoro(chi: Unit, prima: float) -> void:
	if _voci.is_empty() or int(chi.work_anim * 7.0 / 6.0) == int(prima * 7.0 / 6.0):
		return
	var id := "martello"
	if chi.state == Unit.S.GATHER:
		id = {"legno": "scure", "pietra": "piccone", "argento": "piccone"}.get(chi.carry_type, "falce")
	qui(id, chi.position)


# ---------------------------------------------------------------- musica

func _process(delta: float) -> void:
	_colpi = maxf(0.0, _colpi - delta * 0.7)
	_battaglia = maxf(0.0, _battaglia - delta)
	_pausa = maxf(0.0, _pausa - delta)
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		_passi()
		_scegli_ambiente()
		var b := _brano_giusto()
		if b != brano:
			_suona(b)
	for i in 2:
		var p: AudioStreamPlayer = _musica[i]
		var su := i == _attivo and brano != ""
		var livello := MENU_DB if brano == "menu" or _finito else MUSICA_DB
		_sfuma(p, livello if su else -60.0, delta)
	var estate := 0.0 if Game.cfg["started"] else -60.0
	var inverno := Game.inst.neve
	_sfuma(_ambiente["amb_estate"], -60.0 if inverno else estate, delta)
	_sfuma(_ambiente["amb_inverno"], estate if inverno else -60.0, delta)
	_sfuma(_ambiente["amb_villaggio"], 0.0 if _paese and Game.cfg["started"] else -60.0, delta)


## Porta il lettore verso il volume giusto, in modo uniforme per l'orecchio; quando è muto lo ferma.
func _sfuma(p: AudioStreamPlayer, verso: float, delta: float) -> void:
	if p.stream == null:
		return
	var ora := db_to_linear(p.volume_db)
	var meta := 0.0 if verso <= -60.0 else db_to_linear(verso)
	ora = move_toward(ora, meta, delta / DISSOLVENZA * maxf(meta, db_to_linear(MUSICA_DB)))
	p.volume_db = linear_to_db(maxf(ora, 0.001))
	if ora <= 0.0011 and meta == 0.0:
		if p.playing:
			p.stop()
	elif not p.playing and p in _ambiente.values():
		p.play()


func _brano_giusto() -> String:
	var g := Game.inst
	if not Game.cfg["started"]:
		return "menu"
	if g.game_over:
		_finito = true
		return brano if brano in ["vittoria", "sconfitta", ""] else ("sconfitta" if g.hud.end_label.text.begins_with("Sconfitta") else "vittoria")
	if g.trucchi.attivo("ballo"):
		return "ballo"
	if _battaglia > 0.0:
		return "battaglia"
	if g.eventi.stato[g.me]["peste"]:
		return "peste"
	if _pausa > 0.0:
		return ""
	return STAGIONI[g.season()] if _adesso == "stagione" else _adesso


func _suona(b: String) -> void:
	brano = b
	if b == "":
		return
	_attivo = 1 - _attivo
	var p: AudioStreamPlayer = _musica[_attivo]
	var s: AudioStreamOggVorbis = load(CARTELLA % _versione(b))
	s.loop = b in ["battaglia", "peste"]
	p.stream = s
	p.volume_db = MENU_DB if b in ["vittoria", "sconfitta", "ballo"] else -60.0
	p.play()


## Fra le versioni di uno stesso brano ne sceglie una diversa dall'ultima sentita.
func _versione(b: String) -> String:
	if not VARIANTI.has(b):
		return b
	var altre: Array = VARIANTI[b].filter(func(v): return v != _variante.get(b, ""))
	_variante[b] = altre[_caso.randi() % altre.size()] if _variante.has(b) else b
	return _variante[b]


## Il brano che viene dopo: prima quelli della stagione e del popolo, poi gli altri, mescolati, senza ripetere subito l'ultimo.
func _prossimo() -> void:
	while not _giro.is_empty() and _stona(_giro[0]):
		_giro.pop_front()
	if _giro.is_empty():
		var popolo: int = Data.popoli[Game.inst.me]
		var primi := ["stagione", "tema_%d" % popolo]
		var altri := []
		for i in range(1, PARTITA + 1):
			var id := "partita_%d" % i
			if ResourceLoader.exists(CARTELLA % id) and not _stona(id):
				var suo: bool = DI_STAGIONE.get(i, -1) == Game.inst.season() or DI_POPOLO.get(i, -1) == popolo
				(primi if suo else altri).append(id)
		_mescola(primi)
		_mescola(altri)
		_giro = primi + altri
		if _giro[0] == _adesso:
			_giro.append(_giro.pop_front())
	_adesso = _giro.pop_front()


## Un brano d'inverno d'estate, o il contrario.
func _stona(id: String) -> bool:
	var s: int = DI_STAGIONE.get(id.trim_prefix("partita_").to_int(), -1) if id.begins_with("partita_") else -1
	return s >= 0 and absi(s - Game.inst.season()) == 2 and s in [1, 3]


func _mescola(v: Array) -> void:
	for i in range(v.size() - 1, 0, -1):
		var j := _caso.randi() % (i + 1)
		var t = v[i]
		v[i] = v[j]
		v[j] = t


func _fine_brano(i: int) -> void:
	if i != _attivo or brano == "":
		return
	if not _finito and Game.cfg["started"]:
		_prossimo()
		_pausa = RESPIRO
	brano = ""


var _paese := false


func _scegli_ambiente() -> void:
	var g := Game.inst
	var r := g.view_rect().grow(-60.0)
	var n := 0
	for b in g.buildings:
		if b.faction == g.me and b.built and not b.is_wall() and r.has_point(Arte.iso(b.position)):
			n += 1
	_paese = n >= 4


## D'inverno si sente la neve sotto i piedi di chi cammina sullo schermo.
func _passi() -> void:
	var g := Game.inst
	if not g.neve or g.paused:
		return
	for u in g.units:
		if u.moving and g.view_rect().has_point(Arte.iso(u.position)):
			qui("passi_neve", u.position)
			return


func _exit_tree() -> void:
	for p in _musica + _segnali + _ambiente.values():
		p.stop()
