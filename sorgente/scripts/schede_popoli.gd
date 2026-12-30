extends RefCounted
## Schede dei popoli per il menu iniziale: come si giocano, punti forti (da 1 a 5, 3 = come gli altri) e cose uniche.
## I numeri citati vengono da data.gd: se cambiano là, vanno aggiornati qui.

const VOCI := ["Economia", "Attacco", "Difesa", "Rapidità", "Facilità"]

const POPOLI := [
	{
		"storia": "Dal 1027 il vescovo di Trento è anche principe: governa la città, le valli e le miniere d’argento.",
		"come": "Punta su argento e fede. Costruisci presto le chiese: danno fede da sole. Nell’Età dei Principi apri la zecca, che conia argento senza villici, e manda i canopi a scavare sotto le mura nemiche.",
		"inizio": "Appena il cibo regge, manda i villici alla vena d’argento più vicina.",
		"debole": "Il canopo sfonda i muri ma in mischia colpisce piano: scortalo. Zecca e canopi arrivano solo alla terza età.",
		"punti": [[4, "Argento +15% e zecca"], [3, "Forte contro i muri"], [4, "Fede +50%: frati e cure"], [3, "Come gli altri"], [2, "Per chi ha già giocato"]],
		"unici": [["canopo", "Canopo"], ["zecca", "Zecca"], ["vigneto", "Vigneto"]],
		"figure": ["canopo", "castello"],
	},
	{
		"storia": "Da Castel Tirolo, sopra Merano, i conti tengono i passi e le strade dei mercanti.",
		"come": "Attacca presto. Caserme e tiri con l’arco lavorano più in fretta, quindi puoi rimpiazzare subito chi cade. Metti la dogana vicino a un passo o a un guado: rende il doppio. Alla fine gli Schützen decidono le battaglie.",
		"inizio": "Costruisci subito la caserma e disturba i villici avversari.",
		"debole": "Non ha bonus nella raccolta: senza pedaggi, alla lunga resti indietro. Schützen solo alla quarta età.",
		"punti": [[3, "Pedaggi in argento"], [5, "Schützen: 19 danni"], [3, "Come gli altri"], [5, "Addestra più in fretta"], [4, "Buono per iniziare"]],
		"unici": [["schutze", "Schützen"], ["dogana", "Dogana"], ["salina", "Salina"]],
		"figure": ["schutze", "castello"],
	},
	{
		"storia": "Dal 1111 la valle ha i suoi patti col vescovo: boschi in comune e decisioni prese insieme.",
		"come": "Cresci in fretta grazie al legno e costruisci molto. I boscaioli si pagano in cibo e legno, senza argento, e si addestrano già in caserma. Con La Regola tutti i villici rendono di più.",
		"inizio": "Metti il magazzino accanto al bosco e ricerca subito le Scuri d’acciaio.",
		"debole": "I boscaioli temono gli arcieri, e nessuna tua unità unica tira da lontano: affiancali con arcieri tuoi.",
		"punti": [[5, "Legno +20%, La Regola"], [4, "17 danni agli edifici"], [3, "Come gli altri"], [3, "Come gli altri"], [5, "Il migliore per iniziare"]],
		"unici": [["boscaiolo", "Boscaiolo"], ["regola", "La Regola"], ["segheria", "Segheria"]],
		"figure": ["boscaiolo", "regola"],
	},
	{
		"storia": "Gente di Fassa e delle valli alte, con la propria lingua, i pascoli e i passi tra le crode.",
		"come": "Difendi la valle con i masi fortificati, che tirano frecce e danno cibo anche d’inverno. Quando nevica gli altri rallentano e tu no: è il momento di attaccare. I cacciatori colpiscono da più lontano degli arcieri.",
		"inizio": "Raccogli molto cibo e prepara i soldati per il primo inverno.",
		"debole": "Il cacciatore ha poca vita e teme la cavalleria: proteggilo con i lancieri. Masi e cacciatori arrivano alla terza età.",
		"punti": [[4, "Cibo +15%, più i masi"], [3, "Colpisce da lontano"], [5, "Masi che tirano frecce"], [4, "La neve non li frena"], [3, "Serve un po’ di pratica"]],
		"unici": [["cacciatore", "Cacciatore"], ["maso", "Maso"], ["malga", "Malga"]],
		"figure": ["cacciatore", "maso"],
	},
]
