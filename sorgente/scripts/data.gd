class_name Data
extends RefCounted
## Tutti i numeri del gioco stanno qui: costi, punti vita, tempi, ere, stagioni.
## Per bilanciare il gioco basta cambiare questi valori.

const TILE := 32
## Quanto è grande la mappa scelta, in caselle. Lo decide Mappa.scegli.
static var MAP_W := 168
static var MAP_H := 168
const POP_LIMIT := 100
const GARRISON_ARROWS := 5
const CARRY_CAP := 10.0

enum T { GRASS, WATER, ROCK, FORD, PASS, SCREE }

# ---------------------------------------------------------------- stagioni

## Durata di ogni stagione, in secondi di gioco (10 minuti).
const SEASON_LEN := 600.0
const SEASONS := ["Primavera", "Estate", "Autunno", "Inverno"]
const WINTER := 3
const SCREE_SPEED := 0.5  # sulle marocche, i massi di frana sopra Dro
const SKI_SPEED := 1.2  # sulla neve, per chi ha gli sci (tecnologia della caserma)
const SNOW_SPEED := 0.7  # in inverno le unità vanno al 70%
const AVALANCHE_EVERY := 35.0
const AVALANCHE_DAMAGE := 45.0
## D'inverno ogni unità mangia: cibo al secondo a testa. Ogni granaio riduce il consumo del 20%, fino a tre.
const WINTER_EAT := 0.015
const GRANARY_SAVE := 0.2
const GRANARY_MAX := 3
## Carestia: senza cibo i villici lavorano al 60% e dopo un minuto le unità perdono vita.
## Eventi oscuri: vedi eventi.gd. Argento al secondo per villico, e malcontento che le tasse portano da sole.
const AUTOSALVA := 180.0  # secondi fra un salvataggio automatico e l'altro
const TASSE := [{"nome": "Nessuna", "argento": 0.0, "malcontento": 0.0}, {"nome": "Moderate", "argento": 0.012, "malcontento": 25.0},
	{"nome": "Pesanti", "argento": 0.03, "malcontento": 65.0}]
const MUGUGNO := 45.0
const SCIOPERO := 65.0
const RIVOLTA := 80.0
const CONCESSIONE := {"argento": 150}
const PESTE_DA := 540.0  # secondi prima che possa arrivare
const PESTE_PAUSA := 600.0
const CASA_INFETTA := 120.0
const MALATTIA := 75.0
const MORTALITA := 0.35
const PROCESSIONE := {"fede": 100}
const PAURA_STREGHE := 45.0
const TEMPO_SCELTA := 45.0
const GRAZIA_FEDE := 80.0
const FAMINE_WORK := 0.6
const FAMINE_GRACE := 60.0
## Elemosina: la chiesa trasforma la fede in cibo.
const ALMS_FAITH := 100.0
const ALMS_FOOD := 150.0

# ---------------------------------------------------------------- risorse

const RES_ORDER := ["cibo", "legno", "pietra", "argento", "fede", "vino", "sale", "legname", "formaggio"]
const RES_LABEL := {"cibo": "Cibo", "legno": "Legno", "pietra": "Pietra", "argento": "Argento", "fede": "Fede",
	"vino": "Vino", "sale": "Sale", "legname": "Legname", "formaggio": "Formaggio"}
const RES_SHORT := {"cibo": "C", "legno": "L", "pietra": "P", "argento": "Ag", "fede": "F", "vino": "V", "sale": "S", "legname": "Lg", "formaggio": "Fo"}
const RES_COLOR := {
	"cibo": Color(0.86, 0.33, 0.31),
	"legno": Color(0.62, 0.42, 0.22),
	"pietra": Color(0.66, 0.66, 0.66),
	"argento": Color(0.62, 0.84, 1.0),
	"fede": Color(0.95, 0.82, 0.42),
	"vino": Color(0.62, 0.2, 0.42),
	"sale": Color(0.93, 0.93, 0.88),
	"legname": Color(0.72, 0.5, 0.28),
	"formaggio": Color(0.94, 0.78, 0.4),
}

const FACTIONS := [
	{"name": "Principato Vescovile di Trento", "short": "Principato", "il": "il Principato", "del": "del Principato", "color": Color(0.58, 0.3, 0.72),
		"special": "vino", "unique": "zecca", "crop": "vigneto", "faith_mult": 1.5, "gather": {"argento": 1.15},
		"bonus": "Fede +50%, argento raccolto +15%. Vigneti e vino, zecca vescovile, canopi."},
	{"name": "Conti del Tirolo", "short": "Tirolo", "il": "il Tirolo", "del": "del Tirolo", "color": Color(0.84, 0.2, 0.2),
		"special": "sale", "unique": "dogana", "crop": "salina", "faith_mult": 1.0, "gather": {}, "leva": 1.25,
		"bonus": "Fanti e arcieri pronti il 20% prima. Pedaggi della dogana, saline e sale, Schützen tirolesi."},
	{"name": "Magnifica Comunità di Fiemme", "short": "Fiemme", "il": "la Comunità di Fiemme", "del": "della Comunità di Fiemme", "color": Color(0.17, 0.56, 0.3),
		"special": "legname", "unique": "regola", "crop": "segheria", "faith_mult": 1.0, "gather": {"legno": 1.2}, "concordia": 10.0,
		"bonus": "Legno raccolto +20%. Boscaioli già in caserma, pagati in legno. La Regola fa lavorare meglio tutti i villici. Segherie e legname. L'autogoverno tiene basso il malcontento."},
	{"name": "Ladini delle Dolomiti", "short": "Ladini", "il": "il popolo ladino", "del": "del popolo ladino", "color": Color(0.24, 0.5, 0.84),
		"special": "formaggio", "unique": "maso", "crop": "malga", "faith_mult": 1.0, "gather": {"cibo": 1.15}, "neve": true,
		"bonus": "Cibo raccolto +15%. La neve non li rallenta e conoscono già i passi alti. Masi fortificati, malghe e formaggio, cacciatori di camosci."},
	# i difensori del luogo storico: guidati dal computer, nemici di tutti
	{"name": "Difensori del luogo", "short": "Difensori", "color": Color(0.8, 0.74, 0.58),
		"special": "", "faith_mult": 1.0, "gather": {}, "bonus": ""},
]
## In partita le fazioni sono 0 (chi gioca), poi da uno a tre avversari, e per ultimi i difensori di luoghi storici e borghi.
## Quindi NEUTRALI è anche il numero di giocatori: "for f in Data.NEUTRALI" li passa tutti.
static var NEUTRALI := 2
## Quale popolo di FACTIONS guida ogni fazione. Lo decide Game all'inizio; vale anche per i numeri nei nomi delle immagini.
static var popoli := [0, 1, 4]


## La squadra di ogni fazione, difensori compresi: stesso numero, alleati. Fuori dalle partite online ognuno fa per sé.
static var squadre: Array = []
## Partite online: chi guida ogni fazione. Vuoto quando si gioca da soli.
static var nomi: Array = []


## Due fazioni che si combattono. Nessuno è nemico di sé stesso.
static func nemici(a: int, b: int) -> bool:
	return a != b and (squadre.is_empty() or squadre[a] != squadre[b])


static func fazione(f: int) -> Dictionary:
	return FACTIONS[popoli[f]]


## Il nome con l'articolo, a inizio frase: "Il Tirolo", "La Comunità di Fiemme".
static func chi(f: int) -> String:
	if f < nomi.size():
		return "%s (%s)" % [nomi[f], fazione(f)["short"]]
	var s: String = fazione(f)["il"]
	return s.left(1).to_upper() + s.substr(1)


const START_RES := {"cibo": 200.0, "legno": 200.0, "pietra": 100.0, "argento": 100.0, "fede": 0.0,
	"vino": 0.0, "sale": 0.0, "legname": 0.0, "formaggio": 0.0}

## Quantità raccolta al secondo da un villico.
const GATHER_RATE := {"cibo": 0.5, "legno": 0.55, "pietra": 0.4, "argento": 0.4, "vino": 0.3, "sale": 0.3, "legname": 0.32, "formaggio": 0.3}

# ---------------------------------------------------------------- ere

const AGES := ["Età dei Masi", "Età dei Castelli", "Età dei Principi", "Età delle Bombarde"]
## Per passare all'era indicata: costo, tempo e due edifici fra quelli richiesti.
const AGE_UP := {
	2: {"cost": {"cibo": 500}, "time": 60.0, "needs": ["magazzino", "mulino", "caserma"]},
	3: {"cost": {"cibo": 800, "argento": 200}, "time": 90.0, "needs": ["arcieria", "stalla", "chiesa", "mercato"]},
	4: {"cost": {"cibo": 1000, "argento": 800}, "time": 110.0,
		"needs": ["castello", "officina", "zecca", "dogana", "regola", "maso", "vigneto", "salina", "segheria", "malga"]},
}

# ---------------------------------------------------------------- unità

## range in caselle, speed in pixel al secondo, cd = secondi tra un colpo e l'altro, age = era richiesta.
const UNITS := {
	"villico": {"name": "Villico", "hp": 25, "atk": 3, "range": 0.3, "cd": 1.5, "speed": 64.0, "armor": 0,
		"sight": 6, "radius": 9.0, "cost": {"cibo": 50}, "time": 18.0, "worker": true, "age": 1,
		"desc": "Raccoglie risorse e costruisce."},
	"milizia": {"name": "Milizia", "hp": 55, "atk": 7, "range": 0.3, "cd": 1.4, "speed": 72.0, "armor": 1,
		"sight": 6, "radius": 10.0, "cost": {"cibo": 60, "argento": 20}, "time": 14.0, "age": 1,
		"bonus_bld": 3, "ski": true,
		"desc": "Fanteria con spada. Batte i lancieri, teme gli arcieri."},
	"esploratore": {"name": "Esploratore", "hp": 45, "atk": 3, "range": 0.3, "cd": 1.6, "speed": 135.0,
		"armor": 0, "sight": 10, "radius": 12.0, "cost": {"cibo": 80}, "time": 20.0, "cavalry": true, "age": 2,
		"desc": "Cavaliere leggero: velocissimo e vede lontano. Ideale per esplorare."},
	"lanciere": {"name": "Lanciere", "hp": 40, "atk": 3, "range": 0.45, "cd": 1.5, "speed": 72.0, "armor": 0,
		"sight": 6, "radius": 10.0, "cost": {"cibo": 35, "legno": 25}, "time": 14.0, "bonus_cav": 14, "ski": true, "age": 2,
		"desc": "Fanteria economica con lancia. Forte solo contro la cavalleria."},
	"arciere": {"name": "Arciere", "hp": 34, "atk": 6, "range": 5.0, "cd": 1.8, "speed": 70.0, "armor": 0,
		"sight": 7, "radius": 9.0, "cost": {"legno": 30, "argento": 35}, "time": 16.0, "pierce": true, "ski": true, "age": 2,
		"desc": "Tira da lontano. Forte contro la fanteria, debole contro cavalleria ed edifici."},
	"frate": {"name": "Frate", "hp": 30, "atk": 0, "range": 4.0, "cd": 1.0, "speed": 58.0, "armor": 0,
		"sight": 6, "radius": 9.0, "cost": {"cibo": 40, "fede": 60}, "time": 20.0, "healer": true, "age": 2,
		"desc": "Cura le unità ferite vicine. Si paga con la fede."},
	"cavaliere": {"name": "Cavaliere", "hp": 110, "atk": 10, "range": 0.3, "cd": 1.8, "speed": 112.0, "armor": 2,
		"sight": 7, "radius": 13.0, "cost": {"cibo": 60, "argento": 75}, "time": 24.0, "cavalry": true, "age": 3,
		"desc": "Veloce e potente. Teme i lancieri."},
	"ariete": {"name": "Ariete", "hp": 170, "atk": 3, "range": 0.3, "cd": 3.0, "speed": 40.0, "armor": 1,
		"sight": 5, "radius": 14.0, "cost": {"legno": 160, "argento": 75}, "time": 30.0, "siege": true,
		"bonus_bld": 45, "arrow_proof": true, "age": 3,
		"desc": "Sfonda porte e mura. Attacca solo gli edifici. Le frecce lo scalfiscono appena."},
	"bombarda": {"name": "Bombarda", "hp": 70, "atk": 20, "range": 9.0, "cd": 5.0, "speed": 34.0, "armor": 1,
		"sight": 10, "radius": 13.0, "cost": {"legno": 225, "argento": 225}, "time": 35.0, "siege": true,
		"bonus_bld": 70, "cannon": true, "age": 4,
		"desc": "Artiglieria a polvere nera. Abbatte gli edifici da lontano. Indifesa da vicino."},
	"canopo": {"name": "Canopo", "hp": 55, "atk": 5, "range": 0.3, "cd": 1.4, "speed": 70.0, "armor": 1,
		"sight": 6, "radius": 10.0, "cost": {"cibo": 45, "argento": 40}, "time": 16.0, "bonus_bld": 14,
		"age": 3, "only": 0,
		"desc": "Unità unica del Principato. Minatori del Calisio armati di piccone: scavano sotto le mura."},
	"schutze": {"name": "Schützen", "hp": 50, "atk": 19, "range": 6.0, "cd": 3.0, "speed": 66.0, "armor": 1,
		"sight": 8, "radius": 10.0, "cost": {"cibo": 50, "argento": 70}, "time": 20.0, "pierce": true,
		"gun": true, "ski": true, "age": 4, "only": 1,
		"desc": "Unità unica del Tirolo. Tiratori di valle con l'archibugio: colpi lenti ma devastanti."},
	"boscaiolo": {"name": "Boscaiolo di Fiemme", "hp": 70, "atk": 10, "range": 0.3, "cd": 1.5, "speed": 74.0, "armor": 1,
		"sight": 6, "radius": 10.0, "cost": {"cibo": 50, "legno": 45}, "time": 16.0, "bonus_bld": 7,
		"age": 3, "only": 2,
		"desc": "Unità unica di Fiemme. Scure a due mani: colpisce forte e costa legno, non argento. Si addestra anche in caserma. Teme gli arcieri."},
	"cacciatore": {"name": "Cacciatore di camosci", "hp": 44, "atk": 11, "range": 6.5, "cd": 2.3, "speed": 76.0, "armor": 0,
		"sight": 10, "radius": 9.0, "cost": {"cibo": 45, "argento": 45}, "time": 17.0, "pierce": true, "ski": true,
		"age": 3, "only": 3,
		"desc": "Unità unica dei Ladini. Balestriere di montagna: vede e tira più lontano degli arcieri. Teme la cavalleria."},
	# contadini in rivolta: nessuno li addestra
	"ribelle": {"name": "Contadino ribelle", "hp": 50, "atk": 5, "range": 0.4, "cd": 1.5, "speed": 66.0, "armor": 0,
		"sight": 5, "radius": 9.0, "cost": {}, "time": 1.0, "bonus_bld": 8, "ribelle": true,
		"desc": "Ha lasciato i campi con quello che aveva in mano. Se il capo cade, o se ascolti le richieste, torna al lavoro."},
	"ribelle_capo": {"name": "Capo dei ribelli", "hp": 130, "atk": 8, "range": 0.4, "cd": 1.4, "speed": 64.0, "armor": 1,
		"sight": 6, "radius": 10.0, "cost": {}, "time": 1.0, "bonus_bld": 8, "ribelle": true,
		"desc": "Porta la bandiera della rivolta. Senza di lui gli altri si disperdono."},
	# unità speciali: si addestrano solo nel luogo storico scritto in "site"; "limit" è il massimo per giocatore
	"vescovo": {"name": "Vescovo", "hp": 900, "atk": 22, "range": 0.3, "cd": 1.6, "speed": 80, "armor": 5, "sight": 9, "radius": 14, "cost": {"cibo": 500, "argento": 500, "fede": 400}, "time": 90, "age": 3, "site": "duomo", "limit": 1, "army_heal": {"every": 60, "range": 8},
		"desc": "Uno solo per giocatore. Ogni minuto ricarica tutta la vita dell'esercito che ha intorno."},
	"giostra": {"name": "Cavaliere della Giostra", "hp": 130, "atk": 11, "range": 0.3, "cd": 1.8, "speed": 112, "armor": 3, "sight": 7, "radius": 13, "cavalry": true, "cost": {"cibo": 75, "argento": 90}, "time": 26, "age": 3, "site": "buonconsiglio", "limit": 12, "charge": {"bonus": 30, "run": 3},
		"desc": "Il primo colpo dopo una corsa di 3 caselle fa 30 danni in più. Teme i lancieri."},
	"lanzichenecco": {"name": "Lanzichenecco", "hp": 80, "atk": 10, "range": 0.6, "cd": 1.5, "speed": 68, "armor": 2, "sight": 6, "radius": 10, "bonus_cav": 10, "cost": {"cibo": 50, "argento": 55}, "time": 18, "age": 3, "site": "beseno", "limit": 12,
		"desc": "Fanteria pesante con picca e spadone. Forte in mischia, anche contro la cavalleria."},
	"bal_cavallo": {"name": "Balestriere a cavallo dei Tono", "hp": 75, "atk": 12, "range": 4.5, "cd": 2.0, "speed": 120, "armor": 1, "sight": 8, "radius": 12, "cavalry": true, "pierce": true, "cost": {"cibo": 60, "argento": 65}, "time": 22, "age": 3, "site": "thun", "limit": 12,
		"desc": "Tira e si allontana prima di essere raggiunto. Teme i lancieri."},
	"bal_galea": {"name": "Balestriere di galea", "hp": 50, "atk": 20, "range": 7.0, "cd": 3.2, "speed": 62, "armor": 1, "sight": 8, "radius": 10, "pierce": true, "ignore_armor": true, "cost": {"legno": 45, "argento": 70}, "time": 20, "age": 3, "site": "riva", "limit": 12,
		"desc": "Tiro lento e lunghissimo che ignora l'armatura. Teme la cavalleria."},
	"pavesaro": {"name": "Pavesaro", "hp": 110, "atk": 4, "range": 0.3, "cd": 1.5, "speed": 58, "armor": 3, "sight": 6, "radius": 11, "pierce_mult": 0.4, "shield_aura": {"range": 1.5, "mult": 0.7}, "cost": {"cibo": 60, "legno": 40}, "time": 18, "age": 2, "site": "pergine", "limit": 12,
		"desc": "Subisce il 60% di danni in meno dai tiri e ripara i vicini (30% in meno). Attacca poco."},
	"stradiotto": {"name": "Stradiotto", "hp": 75, "atk": 8, "range": 0.3, "cd": 1.3, "speed": 138, "armor": 0, "sight": 9, "radius": 12, "cavalry": true, "bonus_worker": 6, "loot": {"argento": 5}, "cost": {"cibo": 65, "argento": 30}, "time": 18, "age": 2, "site": "montalbano", "limit": 12,
		"desc": "Il cavaliere più veloce. Colpisce i villici con 6 danni in più e per ognuno saccheggia 5 argento."},
	"bombardiere": {"name": "Bombardiere di San Marco", "hp": 50, "atk": 14, "range": 3.5, "cd": 3.0, "speed": 62, "armor": 0, "sight": 7, "radius": 10, "bonus_bld": 22, "fire": true, "area": {"range": 1.3, "mult": 0.5}, "cost": {"legno": 40, "argento": 60}, "time": 20, "age": 3, "site": "rovereto", "limit": 12,
		"desc": "Lancia pignatte di fuoco: colpisce anche i nemici attorno al bersaglio e rovina gli edifici. Lento e fragile, teme la cavalleria."},
	"capitano": {"name": "Capitano delle Giudicarie", "hp": 140, "atk": 12, "range": 0.3, "cd": 1.5, "speed": 78, "armor": 4, "sight": 8, "radius": 11, "command_aura": {"range": 4, "mult": 1.2}, "cost": {"cibo": 90, "argento": 110}, "time": 30, "age": 3, "site": "stenico", "limit": 3,
		"desc": "Col suo stendardo i soldati vicini fanno il 20% di danni in più. Due capitani non si sommano. Al massimo tre."},
	"montanaro": {"name": "Montanaro della Val di Sole", "hp": 75, "atk": 9, "range": 0.7, "cd": 1.4, "speed": 92, "armor": 1, "sight": 8, "radius": 10, "alpine": true, "bonus_cav": 6, "cost": {"cibo": 55, "legno": 25}, "time": 16, "age": 2, "site": "ossana", "limit": 12,
		"desc": "Neve, ghiaioni e passi aperti non lo rallentano. Veloce anche d'estate, ma ha poca armatura."},
	"fabbro": {"name": "Fabbro d'armi", "hp": 55, "atk": 5, "range": 0.3, "cd": 1.5, "speed": 66, "armor": 1, "sight": 6, "radius": 10, "worker": true, "only_gather": [], "forge": {"range": 4, "hp": 6.0, "mult": 3.0}, "cost": {"cibo": 60, "argento": 30}, "time": 20, "age": 2, "site": "castelpietra", "limit": 6,
		"desc": "Rimette in sesto da solo arieti e bombarde vicini. Col clic destro ripara gli edifici tre volte più in fretta di un villico. Non raccoglie e non costruisce."},
	"argentiere": {"name": "Maestro argentiere", "hp": 45, "atk": 4, "range": 0.3, "cd": 1.5, "speed": 64, "armor": 0, "sight": 6, "radius": 9, "worker": true, "only_gather": ["argento", "pietra"], "gather_mult": 2.0, "work_aura": {"range": 4, "mult": 1.2, "res": ["argento", "pietra"]}, "cost": {"cibo": 70, "legno": 30}, "time": 22, "age": 2, "site": "miniere", "limit": 8,
		"desc": "Raccoglie argento e pietra al doppio e fa lavorare meglio del 20% i villici vicini. Non costruisce e non combatte."},
	# unità dei codici segreti: "gratis" = non contano nella popolazione, non mangiano, non si ammalano
	"martin": {"name": "Martin, dio della guerra", "hp": 10000, "atk": 800, "range": 7.0, "cd": 2.4, "speed": 58.0, "armor": 6, "sight": 11, "radius": 26.0, "barra": -306.0, "cost": {}, "time": 1.0, "age": 1, "gratis": true,
		"desc": "Alto due volte una torre. Lancia palle di fuoco che scoppiano e laser dagli occhi. Da solo vale un esercito."},
	"cav_oro": {"name": "Cavaliere d'oro di Nomi", "hp": 220, "atk": 20, "range": 0.3, "cd": 1.8, "speed": 112.0, "armor": 2, "sight": 7, "radius": 13.0, "cost": {}, "time": 1.0, "cavalry": true, "age": 1, "gratis": true,
		"desc": "Corazza d'oro: il doppio della vita e dell'attacco di un cavaliere."},
	"gatto": {"name": "Gatto", "hp": 15, "atk": 3, "range": 0.3, "cd": 0.9, "speed": 125.0, "armor": 0, "sight": 5, "radius": 6.0, "barra": -28.0, "cost": {}, "time": 1.0, "age": 1, "gratis": true,
		"desc": "Era un cervo. Segue le tue unità e le difende con gli artigli. Ha poca vita."},
}

# ---------------------------------------------------------------- edifici

## Quanta resistenza in più a ogni era dopo quella in cui l'edificio si può costruire.
const TEMPRA_ERA := 0.15

const BUILDINGS := {
	"municipio": {"name": "Municipio", "size": 3, "hp": 1600, "cost": {"legno": 275, "pietra": 100}, "time": 60.0,
		"garrison": 15, "pop": 5, "dropoff": ["cibo", "legno", "pietra", "argento", "vino", "sale", "legname", "formaggio"], "trains": ["villico"],
		"atk": 5, "range": 6.0, "cd": 2.0, "age": 1, "sight": 8,
		"desc": "Cuore del villaggio. Addestra villici, fa avanzare d'era, accoglie le risorse e tira frecce."},
	"casa": {"name": "Casa", "size": 2, "hp": 350, "cost": {"legno": 25}, "time": 15.0, "pop": 5, "age": 1,
		"desc": "+5 popolazione."},
	"magazzino": {"name": "Magazzino", "size": 2, "hp": 600, "cost": {"legno": 100}, "time": 20.0,
		"dropoff": ["legno", "pietra", "argento"], "age": 1,
		"desc": "Deposito per legno, pietra e argento. Costruiscilo vicino a boschi e miniere."},
	"mulino": {"name": "Mulino", "size": 2, "hp": 600, "cost": {"legno": 100}, "time": 20.0,
		"dropoff": ["cibo"], "age": 1, "desc": "Deposito per il cibo. Costruiscilo vicino a bacche e campi."},
	"palizzata": {"name": "Palizzata", "size": 1, "hp": 250, "cost": {"legno": 5}, "time": 5.0, "age": 1,
		"wall": true, "sight": 2, "desc": "Muro di legno, economico. Tieni premuto e trascina per tracciare una linea."},
	"mura": {"name": "Mura", "size": 1, "hp": 1100, "cost": {"pietra": 8}, "time": 9.0, "age": 2,
		"wall": true, "sight": 2, "desc": "Muro di pietra. Tieni premuto e trascina per tracciare una linea. Teme arieti, canopi e bombarde."},
	"porta": {"name": "Porta", "size": 1, "hp": 900, "cost": {"legno": 20, "pietra": 10}, "time": 10.0, "age": 1,
		"wall": true, "gate": true, "sight": 3, "desc": "Passano solo le tue unità. Si può mettere anche sopra un tratto di muro."},
	"granaio": {"name": "Granaio", "size": 2, "hp": 700, "cost": {"legno": 120}, "time": 25.0, "age": 1,
		"dropoff": ["cibo"], "granary": true,
		"desc": "Deposito per il cibo. D'inverno riduce il consumo del 20%, fino a tre granai."},
	"fucina": {"name": "Fucina", "size": 3, "hp": 900, "cost": {"legno": 150}, "time": 30.0, "age": 2,
		"desc": "Ricerca armi, frecce e corazze migliori."},
	"campo": {"name": "Campo", "size": 2, "hp": 150, "cost": {"legno": 60}, "time": 10.0, "age": 1,
		"farm": "cibo", "food": 300.0, "desc": "Produce 300 di cibo. Un villico alla volta. D'inverno non rende."},
	"caserma": {"name": "Caserma", "size": 3, "hp": 1000, "cost": {"legno": 175}, "time": 30.0, "age": 1,
		"trains": ["milizia", "lanciere", "boscaiolo"], "desc": "Addestra milizia e lancieri. Per Fiemme anche i boscaioli, dall'era dei Castelli."},
	"mercato": {"name": "Mercato", "size": 3, "hp": 1000, "cost": {"legno": 175}, "time": 35.0, "age": 2,
		"market": true, "dropoff": ["vino", "sale", "legname", "formaggio"],
		"desc": "Compra e vendi risorse in cambio d'argento. Qui si vendono anche vino, sale, legname e formaggio."},
	"arcieria": {"name": "Tiro con l'arco", "size": 3, "hp": 900, "cost": {"legno": 175}, "time": 30.0, "age": 2,
		"trains": ["arciere"], "desc": "Addestra arcieri."},
	"stalla": {"name": "Stalla", "size": 3, "hp": 900, "cost": {"legno": 175}, "time": 30.0, "age": 2,
		"trains": ["esploratore", "cavaliere"], "desc": "Addestra esploratori e cavalieri."},
	"chiesa": {"name": "Chiesa", "size": 3, "hp": 1200, "cost": {"legno": 100, "pietra": 120}, "time": 40.0,
		"faith": 0.6, "concordia": 5.0, "trains": ["frate"], "age": 2, "desc": "Produce fede da sola, ogni secondo. Addestra frati."},
	"torre": {"name": "Torre", "size": 1, "hp": 800, "cost": {"legno": 25, "pietra": 125}, "time": 30.0,
		"atk": 6, "range": 7.0, "cd": 2.0, "pierce": true, "age": 2, "sight": 9, "garrison": 5,
		"desc": "Tira frecce ai nemici vicini."},
	"castello": {"name": "Castello", "size": 4, "hp": 4500, "cost": {"pietra": 650}, "time": 150.0, "pop": 10, "garrison": 20,
		"trains": ["canopo", "schutze", "boscaiolo", "cacciatore"], "atk": 9, "range": 8.0, "cd": 1.5, "pierce": true, "age": 3, "sight": 10,
		"desc": "Fortezza. Addestra l'unità unica della fazione e tira frecce. +10 popolazione."},
	"duomo": {"name": "Duomo di San Vigilio", "btn": "Duomo", "size": 7, "lati": Vector2i(7, 4), "hp": 5000,
		"cost": {"legno": 600, "pietra": 700, "argento": 600, "fede": 300}, "time": 300.0, "age": 3, "sight": 10,
		"desc": "La grande opera di Trento. Finita, va difesa per una stagione (10 minuti): poi hai vinto. Tutti vedranno dove sorge."},
	"lazzaretto": {"name": "Lazzaretto", "size": 3, "hp": 800, "cost": {"legno": 125, "pietra": 50}, "time": 30.0, "age": 2,
		"lazzaretto": true, "garrison": 8,
		"desc": "Accoglie 8 malati. I villici malati ci vanno da soli: lì guariscono in fretta, non muoiono e non contagiano nessuno."},
	"officina": {"name": "Officina d'assedio", "btn": "Officina", "size": 3, "hp": 900, "cost": {"legno": 200}, "time": 40.0,
		"trains": ["ariete", "bombarda"], "age": 3, "desc": "Costruisce arieti e, nell'Età delle Bombarde, bombarde."},
	"zecca": {"name": "Zecca vescovile", "btn": "Zecca", "size": 2, "hp": 900, "cost": {"legno": 150, "pietra": 150}, "time": 45.0,
		"income": {"argento": 0.35}, "age": 3, "only": 0,
		"desc": "Edificio unico del Principato. Conia argento da sola, ogni secondo."},
	"dogana": {"name": "Dogana", "size": 2, "hp": 900, "cost": {"legno": 150, "pietra": 150}, "time": 45.0,
		"income": {"argento": 0.2}, "toll": true, "age": 3, "only": 1,
		"desc": "Edificio unico del Tirolo. Riscuote pedaggi in argento: rende il doppio vicino a un passo o a un guado."},
	"regola": {"name": "La Regola", "size": 2, "hp": 900, "cost": {"legno": 200, "pietra": 100}, "time": 45.0,
		"lavoro": 0.1, "concordia": 10.0, "age": 3, "only": 2,
		"desc": "Edificio unico di Fiemme. L'assemblea della comunità: tutti i villici raccolgono il 10% in più. Ne basta una."},
	"maso": {"name": "Maso fortificato", "btn": "Maso", "size": 2, "hp": 1200, "cost": {"legno": 150, "pietra": 125}, "time": 45.0,
		"pop": 5, "atk": 6, "range": 7.0, "cd": 2.0, "pierce": true, "garrison": 8, "sight": 9, "dropoff": ["cibo"], "income": {"cibo": 0.3},
		"age": 3, "only": 3,
		"desc": "Edificio unico dei Ladini. Tira frecce, dà riparo a 8 unità, +5 popolazione e un po' di cibo anche d'inverno."},
	"segheria": {"name": "Segheria", "size": 2, "hp": 300, "cost": {"legno": 100}, "time": 15.0, "age": 3, "only": 2,
		"farm": "legname", "food": 100000.0, "desc": "Un villico vi prepara il legname, da vendere al mercato. Non si esaurisce."},
	"malga": {"name": "Malga", "size": 2, "hp": 300, "cost": {"legno": 100}, "time": 15.0, "age": 3, "only": 3,
		"farm": "formaggio", "food": 100000.0, "desc": "Un villico vi fa il formaggio, da vendere al mercato. Non si esaurisce."},
	"vigneto": {"name": "Vigneto", "size": 2, "hp": 200, "cost": {"legno": 100}, "time": 15.0, "age": 3, "only": 0,
		"farm": "vino", "food": 100000.0, "desc": "Un villico vi produce vino, da vendere al mercato. Non si esaurisce."},
	"salina": {"name": "Salina", "size": 2, "hp": 300, "cost": {"legno": 100}, "time": 15.0, "age": 3, "only": 1,
		"farm": "sale", "food": 100000.0, "desc": "Un villico vi estrae sale, da vendere al mercato. Non si esaurisce."},
}

## Menu costruzioni dei villici: [tipo, tasto]. Le voci di un'altra fazione vengono nascoste.
const RIPARA_VITA := 12.5  # vita al secondo che rimette un villico
const RIPARA_COSTO := 0.5  # rifare tutta la vita costa metà dei materiali
const RICICLO := 0.1  # parte dei materiali che torna a chi distrugge un proprio edificio
## Il Duomo di Milano del codice BonaMILANESE: un municipio che addestra chiunque.
const MILANO := {"name": "Duomo di Milano", "size": 3, "hp": 4800, "cost": {"legno": 275, "pietra": 100}, "time": 60.0,
	"garrison": 15, "pop": 5, "dropoff": ["cibo", "legno", "pietra", "argento", "vino", "sale", "legname", "formaggio"],
	"trains": ["villico", "milizia", "lanciere", "arciere", "cavaliere", "esploratore", "frate", "ariete", "bombarda", "canopo", "schutze", "boscaiolo", "cacciatore",
		"vescovo", "giostra", "lanzichenecco", "bal_cavallo", "bal_galea", "pavesaro", "stradiotto", "argentiere", "bombardiere", "capitano", "montanaro", "fabbro"],
	"atk": 5, "range": 6.0, "cd": 2.0, "age": 1, "sight": 8,
	"desc": "Il Duomo di Milano, chissà come, in Trentino. Fa tutto quello che fa un municipio e addestra tutte le unità del gioco."}
const BUILD_MENU := [
	["lazzaretto", "Minus"],
	["casa", "Q"], ["magazzino", "W"], ["mulino", "E"], ["campo", "R"], ["municipio", "T"], ["mercato", "Y"],
	["caserma", "Z"], ["arcieria", "X"], ["stalla", "C"], ["chiesa", "V"], ["torre", "G"], ["castello", "B"],
	["officina", "N"], ["vigneto", "D"], ["salina", "D"], ["segheria", "D"], ["malga", "D"],
	["zecca", "F"], ["dogana", "F"], ["regola", "F"], ["maso", "F"],
	["granaio", "U"], ["fucina", "M"], ["palizzata", "J"], ["mura", "K"], ["porta", "L"], ["duomo", "O"],
]
const TRAIN_KEYS := ["Q", "W", "E", "R"]
const TECH_KEYS := ["Z", "C", "V", "D", "F", "G"]

# ---------------------------------------------------------------- tecnologie

## at = edificio che fa la ricerca, needs = ricerca precedente. Gli effetti si sommano:
## melee/pierce attacco, armor armatura dei soldati, gather raccolta per risorsa, carry carico,
## vill_speed villici, field cibo in più per i nuovi campi, heal cura dei frati, wall_hp vita delle difese.
const TECHS := {
	"scure": {"name": "Scuri d'acciaio", "at": "magazzino", "age": 1, "cost": {"cibo": 100, "legno": 50}, "time": 25.0,
		"fx": {"gather": {"legno": 0.2}}, "desc": "Legno raccolto +20%."},
	"piccone": {"name": "Picconi del Calisio", "at": "magazzino", "age": 2, "cost": {"cibo": 125, "legno": 75}, "time": 30.0,
		"fx": {"gather": {"pietra": 0.2, "argento": 0.2}}, "desc": "Pietra e argento raccolti +20%."},
	"aratro": {"name": "Aratro pesante", "at": "mulino", "age": 1, "cost": {"legno": 125}, "time": 25.0,
		"fx": {"gather": {"cibo": 0.15}, "field": 150.0}, "desc": "Cibo raccolto +15%. I nuovi campi durano la metà in più."},
	"gerla": {"name": "Gerle", "at": "municipio", "age": 2, "cost": {"cibo": 150, "legno": 50}, "time": 35.0,
		"fx": {"carry": 5.0, "vill_speed": 0.1}, "desc": "I villici portano 5 risorse in più e camminano più veloci."},
	"muratura": {"name": "Maestri comacini", "at": "municipio", "age": 3, "cost": {"cibo": 200, "pietra": 150}, "time": 45.0,
		"fx": {"wall_hp": 0.3}, "desc": "Mura, porte, torri e castelli subiscono il 23% di danni in meno."},
	"lame1": {"name": "Lame temprate", "at": "fucina", "age": 2, "cost": {"cibo": 150}, "time": 35.0,
		"fx": {"melee": 1}, "desc": "Fanteria e cavalleria: attacco +1."},
	"lame2": {"name": "Acciaio di Stiria", "at": "fucina", "age": 3, "cost": {"cibo": 220, "argento": 120}, "time": 50.0,
		"needs": "lame1", "fx": {"melee": 2}, "desc": "Fanteria e cavalleria: attacco +2."},
	"frecce1": {"name": "Punte a bodkin", "at": "fucina", "age": 2, "cost": {"cibo": 100, "argento": 50}, "time": 35.0,
		"fx": {"pierce": 1}, "desc": "Arcieri, Schützen, torri e castelli: attacco +1."},
	"frecce2": {"name": "Balestre da posta", "at": "fucina", "age": 3, "cost": {"cibo": 200, "argento": 150}, "time": 50.0,
		"needs": "frecce1", "fx": {"pierce": 1}, "desc": "Arcieri, Schützen, torri e castelli: ancora attacco +1."},
	"corazze1": {"name": "Cotte di maglia", "at": "fucina", "age": 2, "cost": {"cibo": 100, "argento": 50}, "time": 40.0,
		"fx": {"armor": 1}, "desc": "Tutti i soldati: armatura +1."},
	"corazze2": {"name": "Piastre", "at": "fucina", "age": 3, "cost": {"cibo": 250, "argento": 150}, "time": 60.0,
		"needs": "corazze1", "fx": {"armor": 1}, "desc": "Tutti i soldati: ancora armatura +1."},
	"sci": {"name": "Sci di legno", "at": "caserma", "age": 2, "cost": {"legno": 150, "cibo": 50}, "time": 35.0,
		"fx": {"ski": 1}, "desc": "Milizia, lancieri, arcieri, Schützen e cacciatori con gli sci: sulla neve vanno più veloci che d'estate."},
	"confraternita": {"name": "Confraternita", "at": "chiesa", "age": 2, "cost": {"fede": 150}, "time": 40.0,
		"fx": {"heal": 3.0}, "desc": "I frati curano il doppio."},
}

# ---------------------------------------------------------------- difficoltà

## vills = villici massimi, attack = primo attacco (secondi), wave = soldati della prima ondata,
## think = secondi fra una decisione e l'altra, idle = quota di tempo in cui la produzione resta ferma.
const DIFFICULTY := {
	"facile": {"name": "Facile", "vills": 26, "attack": 900.0, "wave": 4, "grow": 2, "think": 2.0, "early": 0, "idle": 0.4, "pop": 55, "luogo": 0.0,
		"techs": false},
	"normale": {"name": "Normale", "vills": 40, "attack": 540.0, "wave": 6, "grow": 4, "think": 1.0, "early": 2, "idle": 0.0, "pop": 85, "luogo": 1.5,
		"techs": true},
	"difficile": {"name": "Difficile", "vills": 50, "attack": 320.0, "wave": 4, "grow": 5, "think": 0.5, "early": 4, "idle": 0.0, "pop": 100, "luogo": 1.25,
		"techs": true},
}

# ---------------------------------------------------------------- luoghi speciali e vittoria

## Ogni partita ha un solo luogo storico, scelto a caso e messo a metà strada fra i due villaggi.
## guards: chi lo presidia. unit: cosa addestra chi lo conquista. stars: difficoltà da 1 a 5.
## soldiers: esercito consigliato. gate_hp: vita della porta. arrows: frecce tirate a ogni colpo.
## Numeri e nomi vengono da una ricerca storica fatta per il gioco.
const LUOGHI := {
	"miniere": {"name": "Miniere dei Canopi", "lati": Vector2i(3, 3), "unit": "argentiere", "stars": 1, "soldiers": 10, "gate_hp": 600, "arrows": 0, "vein": 4000,
		"guards": {"milizia": 5, "arciere": 3},
		"desc": "Le miniere d'argento del monte Calisio, scavate dai Canopi. Attorno c'è una vena ricchissima."},
	"montalbano": {"name": "Montalbano di Mori", "lati": Vector2i(7, 6), "unit": "stradiotto", "stars": 1, "soldiers": 12, "gate_hp": 900, "arrows": 1,
		"guards": {"milizia": 6, "arciere": 4, "stradiotto": 1},
		"desc": "Lo sperone di roccia sopra Mori."},
	"pergine": {"name": "Castel Pergine", "lati": Vector2i(6, 9), "unit": "pavesaro", "stars": 2, "soldiers": 16, "gate_hp": 1400, "arrows": 1,
		"guards": {"milizia": 5, "arciere": 6, "pavesaro": 3},
		"desc": "Guarda la Valsugana e le miniere d'argento."},
	"thun": {"name": "Castel Thun", "lati": Vector2i(8, 6), "unit": "bal_cavallo", "stars": 3, "soldiers": 20, "gate_hp": 1800, "arrows": 2,
		"guards": {"milizia": 6, "arciere": 6, "bal_cavallo": 4},
		"desc": "Val di Non: la casa dei Tono, poi conti Thun."},
	"riva": {"name": "Rocca di Riva del Garda", "lati": Vector2i(5, 5), "unit": "bal_galea", "stars": 3, "soldiers": 22, "gate_hp": 1800, "arrows": 2,
		"guards": {"milizia": 6, "lanciere": 4, "bal_galea": 5},
		"desc": "La rocca sull'acqua del Garda."},
	"rovereto": {"name": "Castello di Rovereto", "lati": Vector2i(7, 6), "unit": "bombardiere", "stars": 3, "soldiers": 24, "gate_hp": 2200, "arrows": 2,
		"guards": {"milizia": 7, "arciere": 6, "bombardiere": 4},
		"desc": "La rocca dei Castelbarco, rifatta dai Veneziani coi torrioni per le artiglierie. Guarda la città dall'alto del Leno."},
	"ossana": {"name": "Castello di Ossana", "lati": Vector2i(9, 6), "unit": "montanaro", "stars": 2, "soldiers": 18, "gate_hp": 1600, "arrows": 2,
		"guards": {"milizia": 5, "arciere": 5, "montanaro": 4},
		"desc": "San Michele, in Val di Sole: una torre di 25 metri sullo sperone, a guardia della strada del Tonale."},
	"stenico": {"name": "Castello di Stenico", "lati": Vector2i(9, 6), "unit": "capitano", "stars": 3, "soldiers": 24, "gate_hp": 2200, "arrows": 2,
		"guards": {"milizia": 8, "arciere": 6, "capitano": 1},
		"desc": "Sopra le Giudicarie: qui il capitano amministrava la giustizia per conto del vescovo."},
	"castelpietra": {"name": "Castel Pietra", "lati": Vector2i(6, 5), "unit": "fabbro", "stars": 2, "soldiers": 16, "gate_hp": 1500, "arrows": 1,
		"guards": {"milizia": 6, "arciere": 6, "lanciere": 2},
		"desc": "Il castello dei Welsperg su un masso, all'ingresso della Val Canali. Dentro aveva mulino, segheria e fucina."},
	"beseno": {"name": "Castel Beseno", "lati": Vector2i(13, 5), "unit": "lanzichenecco", "stars": 4, "soldiers": 32, "gate_hp": 2800, "arrows": 3,
		"guards": {"lanzichenecco": 8, "arciere": 8, "milizia": 4},
		"desc": "La fortezza lunga sul colle che chiude la Vallagarina."},
	"buonconsiglio": {"name": "Castello del Buonconsiglio", "lati": Vector2i(5, 9), "unit": "giostra", "stars": 4, "soldiers": 38, "gate_hp": 3200, "arrows": 3,
		"guards": {"milizia": 10, "arciere": 8, "giostra": 5},
		"desc": "Trento, residenza dei principi vescovi."},
	"duomo": {"name": "Duomo di Trento", "lati": Vector2i(7, 4), "unit": "vescovo", "stars": 5, "soldiers": 55, "gate_hp": 3600, "arrows": 4,
		"guards": {"milizia": 14, "arciere": 12, "lanciere": 8, "cavaliere": 8},
		"desc": "La cattedrale di San Vigilio, il luogo meglio difeso di tutti. Chi lo prende può chiamare il Vescovo."},
}
## Paesaggi naturali: in ogni partita ne compare uno solo. "massi" è il raggio in caselle.
const PAESAGGI := {
	"marocche": {"name": "Marocche di Dro", "lati": Vector2i(3, 3), "massi": 13.0},
	"piramidi": {"name": "Piramidi di Segonzano", "lati": Vector2i(3, 3)},
}
## Un borgo: quanto rende al secondo a chi lo tiene, chi lo difende, e quanti soldati e secondi servono per prenderlo.
const BORGO_RENDITA := {"cibo": 0.6, "argento": 0.3}
const BORGO_DIFESA := {"milizia": 2, "arciere": 1}
const BORGO_SOLDATI := 2
const BORGO_TEMPO := 10.0
const PRESA_RAGGIO := 3.0  # caselle dal bordo del luogo
const PRESA_TEMPO := 20.0  # secondi, a porta sfondata e difensori sconfitti, senza soldati nemici accanto
const PRESA_SOLDATI := 3
const PORTA_PRESA := 0.5  # quota di vita della porta quando il luogo cambia padrone
const PORTA_RIPARA := 8.0  # vita al secondo, dopo LUOGO_QUIETE secondi senza colpi
const LUOGO_QUIETE := 20.0
const DIFENSORI_CURA := 2.0
const DIFENSORI_GUINZAGLIO := 8.0  # caselle: oltre tornano al loro posto
const FRECCE_DANNO := 6.0
const FRECCE_GITTATA := 7.0
const FRECCE_OGNI := 2.0
const LUOGO_VISTA := 9

## Vittorie possibili, scelte nel menu. La conquista vale sempre.
const VITTORIE := {"conquista": "Conquista", "luogo": "Luogo storico", "duomo": "Duomo", "tutte": "Tutte"}
const TENUTA_LUOGO := 600.0  # una stagione
const TENUTA_DUOMO := 600.0

# ---------------------------------------------------------------- mercato

## Argento ricevuto vendendo 100 unità (si compra al prezzo +30%). I prezzi scendono vendendo e salgono comprando.
const MARKET_START := {"cibo": 100.0, "legno": 100.0, "pietra": 130.0}
## Argento ricevuto per ogni unità di vino o sale venduta (a lotti di 20).
const SPECIAL_PRICE := {"vino": 3.0, "sale": 3.5, "legname": 3.0, "formaggio": 3.3}
const MARKET_STEP := 4.0


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.y / TILE))


static func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c) * TILE + Vector2(TILE, TILE) * 0.5


static func dist_point_rect(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return sqrt(dx * dx + dy * dy)


static func cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for r in RES_ORDER:
		if cost.has(r):
			parts.append("%d %s" % [int(cost[r]), RES_SHORT[r]])
	return " ".join(parts)


static func allowed_for(def: Dictionary, f: int) -> bool:
	return not def.has("only") or int(def["only"]) == popoli[f]


## Lati in caselle di un edificio (larghezza, profondità).
static func lati(t: String) -> Vector2i:
	var b: Dictionary = BUILDINGS[t]
	return b.get("lati", Vector2i(b["size"], b["size"]))


## Una direzione diversa per ogni unità, per separare chi sta esattamente nello stesso punto. Seno e coseno sono
## arrotondati: l'ultima cifra può cambiare da un computer all'altro, e online le partite devono restare identiche.
static func verso(n: int) -> Vector2:
	var a := float(posmod(n * 37, 628)) / 100.0
	return Vector2(roundf(cos(a) * 10000.0) / 10000.0, roundf(sin(a) * 10000.0) / 10000.0)
