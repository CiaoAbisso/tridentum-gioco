class_name Mqtt
extends RefCounted
## Il minimo di MQTT 3.1.1 su WebSocket: ci si collega a un ripetitore pubblico, si ascolta un canale e ci si scrive.
## Nessuno deve aprire porte nel router: tutti chiamano il ripetitore, che passa i messaggi agli altri.

signal arrivato(dati: PackedByteArray)

const RIPROVA := 3.0
const BATTITO := 20.0

var url := ""
var canale := ""
var pronto := false
var _ws: WebSocketPeer
var _in := PackedByteArray()
var _salutato := false
var _dopo := 0.0
var _battito := 0.0
var _da_quando := 0.0


func _init(indirizzo: String, c: String) -> void:
	url = indirizzo
	canale = c


func passo(delta: float) -> void:
	if _ws == null:
		_dopo -= delta
		if _dopo <= 0.0:
			_apri()
		return
	_ws.poll()
	_da_quando += delta
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _salutato:
				_salutato = true
				_saluta()
			while _ws != null and _ws.get_available_packet_count() > 0:
				_in.append_array(_ws.get_packet())
			_leggi()
			_battito -= delta
			if pronto and _battito <= 0.0:
				_battito = BATTITO
				_ws.send(PackedByteArray([0xC0, 0]))
			if not pronto and _da_quando > 12.0:
				_cade()
		WebSocketPeer.STATE_CLOSED:
			_cade()
		_:
			if _da_quando > 12.0:
				_cade()


func scrivi(dati: PackedByteArray) -> void:
	if not pronto:
		return
	var corpo := _testo(canale)
	corpo.append_array(dati)
	_manda(0x30, corpo)


func chiudi() -> void:
	if _ws != null:
		if pronto:
			_ws.send(PackedByteArray([0xE0, 0]))
		_ws.close()
	pronto = false


func _apri() -> void:
	_ws = WebSocketPeer.new()
	_ws.supported_protocols = PackedStringArray(["mqtt"])
	_ws.inbound_buffer_size = 1 << 21
	_ws.outbound_buffer_size = 1 << 21
	_ws.max_queued_packets = 4096
	_in.clear()
	_salutato = false
	pronto = false
	_da_quando = 0.0
	if _ws.connect_to_url(url) != OK:
		_cade()


func _cade() -> void:
	_ws = null
	pronto = false
	_dopo = RIPROVA


func _saluta() -> void:
	var corpo := _testo("MQTT")
	corpo.append_array([4, 2, 0, 60])  # versione 3.1.1, sessione pulita, silenzio massimo di 60 secondi
	corpo.append_array(_testo("t" + Crypto.new().generate_random_bytes(10).hex_encode()))
	_manda(0x10, corpo)


static func _testo(t: String) -> PackedByteArray:
	var b := t.to_utf8_buffer()
	var out := PackedByteArray([b.size() >> 8, b.size() & 255])
	out.append_array(b)
	return out


func _manda(tipo: int, corpo: PackedByteArray) -> void:
	var out := PackedByteArray([tipo])
	var n := corpo.size()
	while true:
		var x := n & 127
		n >>= 7
		out.append(x | 128 if n > 0 else x)
		if n == 0:
			break
	out.append_array(corpo)
	_ws.send(out)


## I messaggi possono arrivare a pezzi o attaccati fra loro.
func _leggi() -> void:
	var p := 0
	while _in.size() - p >= 2:
		var n := 0
		var k := 0
		var i := p + 1
		var intero := false
		while i < _in.size() and k < 4:
			n |= (_in[i] & 127) << (7 * k)
			k += 1
			i += 1
			if _in[i - 1] < 128:
				intero = true
				break
		if not intero and k >= 4:
			_cade()
			return
		if not intero or _in.size() < i + n:
			break
		_messaggio(_in[p], _in.slice(i, i + n))
		if _ws == null:
			return
		p = i + n
	if p > 0:
		_in = _in.slice(p)


func _messaggio(testa: int, b: PackedByteArray) -> void:
	match testa >> 4:
		2:  # accolti: si chiede di ascoltare il canale
			if b.size() < 2 or b[1] != 0:
				_cade()
				return
			var corpo := PackedByteArray([0, 1])
			corpo.append_array(_testo(canale))
			corpo.append(0)
			_manda(0x82, corpo)
		9:
			pronto = b.size() >= 3 and b[2] < 128
			_battito = BATTITO
			if not pronto:
				_cade()
		3:
			if b.size() < 2:
				return
			var n := (b[0] << 8) | b[1]
			if b.size() >= 2 + n + (2 if testa & 6 else 0):
				arrivato.emit(b.slice(2 + n + (2 if testa & 6 else 0)))
