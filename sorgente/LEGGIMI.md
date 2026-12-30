# Tridentum — tappa 21: esploratori prudenti

## Novità della tappa 21

- **L'esploratore del computer non si suicida più**: prima, appena vedeva un tuo villico o il municipio, li attaccava da solo e moriva in meno di un minuto. Ora guarda da lontano, non combatte, scappa se viene colpito e torna a casa se è ferito gravemente.
- Il tuo esploratore si comporta come prima.
- Per giocare **online** tutti devono avere questa versione.

## Novità della tappa 20

- **Online con amici**: nel menu apri *Online con amici*. Uno crea la stanza e manda agli altri il **codice di sei caratteri**; gli altri scelgono *Entra* e lo scrivono. Poi chi ha creato la stanza fa partire la partita.
- Si gioca in **due, tre o quattro**. I posti liberi si possono dare al computer. Tre modi: tutti contro tutti, insieme contro il computer, due contro due.
- Non serve un account e non si tocca il router. Mac e Windows giocano insieme, purché abbiano tutti **la stessa versione**.
- Chiunque può mettere in pausa. Chi esce dal menu si arrende. Se a qualcuno cade la linea, dopo 12 secondi si può farlo sostituire dal computer: non può più rientrare in quella partita.
- Online non si salva e i codici segreti sono spenti. Da soli resta tutto come prima.
- I messaggi passano, cifrati, da tre ripetitori pubblici gratuiti (HiveMQ, EMQX, Mosquitto). Ne basta uno acceso, ma sono servizi offerti senza garanzie.
- Il collegamento sta in `scripts/rete.gd` e `scripts/mqtt.gd`, la stanza in `scripts/stanza.gd`.

## Novità della tappa 19

- **Tre castelli veri in più**, solo sul Trentino intero, vicini al loro posto reale: **Stenico** nelle Giudicarie, **Ossana** in Val di Sole e **Castel Pietra** in Primiero, la rovina sul masso all'imbocco della Val Canali.
- **Capitano delle Giudicarie** (Stenico, al massimo 3): i soldati entro 4 caselle colpiscono il 20% più forte. Due capitani vicini non si sommano.
- **Montanaro della Val di Sole** (Ossana, al massimo 12): la neve e i ghiaioni non lo rallentano. Il suo spiedo fa più male ai cavalieri.
- **Fabbro d'armi** (Castel Pietra, al massimo 6): da fermo rimette in sesto arieti e bombarde vicini, e ripara gli edifici tre volte più in fretta di un villico. Non costruisce e non raccoglie.
- Vita, costi e forza delle tre unità sono una proposta: si cambiano in `scripts/data.gd`, alle voci `capitano`, `montanaro` e `fabbro`.
- Per provarli subito: nel menu scegli *Trentino intero* e poi il luogo storico.
- I salvataggi della tappa 18 si aprono, sulla mappa di allora.

## Novità della tappa 18

- **Castello di Rovereto**: è fra i luoghi storici, dove sta davvero, in Val d'Adige (media e grande) e nel Trentino intero. Chi lo conquista addestra il bombardiere di San Marco.
- **Codici segreti**: in partita premi **0** (lo zero), oppure apri l'aiuto con **I** e scegli **Codici**. Scrivi il codice e premi **Invio**. Maiuscole e spazi non contano. Il pulsante *Elenco dei codici* li mostra tutti.

| Codice | Che cosa fa |
|---|---|
| Cipollotti666 | Tutte le risorse infinite per 5 minuti |
| Gretacucinaaltop | Cibo infinito per 5 minuti |
| Chiaravivaiogrosso | Legno infinito per 5 minuti |
| Zambocapodanno | Argento infinito per 5 minuti |
| Patroclotech | Ultima era e tutte le ricerche, subito |
| Anitababywhite | Inverno per 5 minuti |
| grOSS | Per 5 minuti tutte le unità, anche nemiche, scalano monti e costruzioni |
| Liquidpioneer93 | I tuoi villici diventano cavalieri, gratis |
| Musacatwoman | Per 5 minuti i cervi sono gatti che seguono e difendono le tue unità |
| Rechdance | I tuoi villici ballano per mezzo minuto |
| LaserLoris | Per 5 minuti i tuoi miliziani sparano laser che colpiscono tutti, anche i tuoi |
| MartinGodOfWar | Arriva Martin, gigante dio della guerra. La prima volta è tuo, la seconda è del nemico, e così via |
| Anastasiaslavaukraini | Per 60 secondi i colpi del Martin nemico sono innocui |
| Leopoldox | Per 30 secondi i nemici si combattono fra loro |
| Isabellaswing | Le case degli avversari diventano tue |
| Sosipower | Pegaso e i fulmini lasciano il municipio avversario più vicino a 1 di vita e colpiscono chi sta intorno per 10 secondi |
| ValentinaAI | I tuoi villici muoiono e cadono tutti gli edifici avversari |
| BonaMILANESE | Il tuo municipio diventa il Duomo di Milano e addestra tutte le unità, al loro prezzo |
| Olloseiunmito | Il castello di Rovereto è tuo (Val d'Adige media o grande, Trentino intero) |
| Perghemjack | Nomi è tuo, con 10 stalle e 50 cavalieri d'oro (solo Val d'Adige) |
| Alviseviateatro | Mori è tuo e passi all'era successiva (solo Val d'Adige grande) |

- Finite le risorse infinite, torni alla quantità che avevi prima. Un codice a tempo si può riscrivere.
- Martin, i cavalieri d'oro e i gatti non contano nella popolazione.
- I codici attivi restano nei salvataggi. **Senza codici la partita è quella di sempre.**
- I salvataggi della tappa 17 si aprono, sulla mappa di allora.
- La durata si cambia in `scripts/trucchi.gd`, alla voce `DURATA`.

## Novità della tappa 17

- **Ogni popolo ha le sue unità**: villico, milizia, lanciere, arciere, cavaliere, frate, esploratore, ariete e bombarda hanno quattro disegni diversi, da fermi, in marcia, in battaglia, sugli sci, al lavoro e quando cadono. Cambiano anche i ritratti nella plancia.
- **Principato di Trento**: gente di città, stoffe viola e bianche, scudi alti, penne sul cappello, frate francescano.
- **Tirolo**: ferro, rosso e cuoio nero, cappelli di ferro a tesa larga, lance a punta lunga, monaco cistercense.
- **Fiemme**: gente di bosco, verde e cuoio, pellicce, barbe rosse, scuri, bombarda sulla slitta, pievano.
- **Ladini**: pastori di montagna, azzurro e lana grigia, velli bianchi, mantelli, scudi tondi, cappellano col bastone.
- **Le regole non cambiano**: vita, forza e costi sono quelli di prima.
- Restano come prima le unità di un popolo solo (Canopo, Schützen, Boscaiolo, Cacciatore), quelle dei luoghi storici, i difensori neutrali e i ribelli.
- Gli abiti sono in parte interpretazione: per i Ladini le testimonianze trovate partono dal Settecento.
- I salvataggi della tappa 16 si aprono.

## Novità della tappa 16

- **Ogni popolo ha i suoi edifici**: Trento con portici, coppi rossi e facciate dipinte; il Tirolo con tetti ripidi, frontoni a gradoni e bovindi; Fiemme con pietra, tronchi e ballatoi; i Ladini con scandole grigie, muri bianchi e torrioncini.
- **A ogni era gli edifici cambiano aspetto**, tutti insieme, anche quelli già costruiti: legno e paglia nei Masi, pietra nei Castelli, intonaco nei Principi, pitture e ornamenti nelle Bombarde. D'inverno hanno la neve.
- **A ogni era sono più resistenti del 15%**, contando dall'era in cui si possono costruire. Un edificio danneggiato si rinforza, ma resta danneggiato in proporzione.
- **Gli edifici danneggiati si riparano**: seleziona uno o più villici e fai clic destro sull'edificio. Rimettere a nuovo un edificio quasi distrutto costa metà dei suoi materiali, un danno piccolo costa in proporzione. Anche gli avversari riparano. I numeri sono in `scripts/data.gd`, alle voci `RIPARA_VITA` e `RIPARA_COSTO`.
- **Corretti sei errori**: se cade il municipio durante il passaggio d'era, o l'edificio che sta facendo una ricerca, puoi ricominciare altrove (le risorse spese sono perse); chi entra al riparo non viene più colpito; più caserme insieme non superano i 100 abitanti; i ribelli di un avversario eliminato se ne vanno.
- I castelli veri, i borghi, il Duomo e i campi restano come prima. Il castello che si può costruire cambia per popolo.
- Il numero si cambia in `scripts/data.gd`, alla voce `TEMPRA_ERA`.
- I salvataggi delle tappe precedenti si aprono; la registrazione dell'ultima partita di una versione vecchia no.

## Novità della tappa 15.3

- **Distruggi**: scegli un tuo edificio, anche un cantiere, e premi il pulsante con la casa e il piccone in basso, oppure il tasto **⌫** (Canc). Serve un secondo clic entro 4 secondi per confermare. **Recuperi il 10% dei materiali**, e per intero ciò che era ancora in coda. I luoghi storici e i borghi non si distruggono. Se è un nemico ad abbattere l'edificio, non recuperi nulla.
- **Il clic destro risponde**: la fonte, il cantiere o l'edificio a cui mandi qualcuno si illumina di verde per un secondo, un nemico da attaccare di rosso.
- **La musica non si ferma più**: finito un brano ne parte subito un altro.
- **Niente più uccelli** in sottofondo: resta una brezza leggera e, vicino al paese, il lavoro lontano.
- **L'argento non si confonde con la pietra**: roccia scura con vene e pepite lucenti, la pietra resta chiara.
- **I soldati non si compenetrano più**: da fermi tengono la distanza della schiera, in marcia e in combattimento stanno un po' più larghi.

## Schermo intero

- Il gioco **parte da solo a schermo intero**, in una finestra sua, anche quando lo avvii da Godot.
- **Invio** passa da schermo intero a finestra e viceversa. Nel menu c'è il pulsante in alto a destra; in partita è nella schermata di aiuto (**I**). Il gioco ricorda la tua scelta.
- Per chiudere: **Esci** nel menu, **Esci dal gioco** nella schermata di aiuto, oppure **Cmd+Q**. La partita in corso viene salvata.

## Cosa cambia

- **Municipio e Chiesa stanno al loro posto**: prima erano disegnati spostati, e i personaggi ci finivano sopra.
- **Si seleziona ciò che si vede davanti**: cliccando un tetto prendi l'edificio, non l'albero nascosto dietro. L'edificio scelto si illumina e ha un contorno bianco che segue la sua sagoma.
- **Ogni albero, cespuglio, cervo, banco di pesci, pietra e vena d'argento si seleziona** cliccando in qualunque punto del disegno. Un contorno preciso attorno alla sagoma e una freccia lo segnano, e nella plancia leggi quanto resta. Con il clic destro i villici vanno proprio a quello.
- **Cavalieri, esploratore e ariete** rispondono al clic su tutta la figura.
- **Cantieri e macerie** non coprono più le persone nel modo sbagliato.
- **Peste e scioperi** colpiscono anche il secondo e il terzo avversario.
- Nel nero non si scoprono più risorse mai viste. Chi muore al riparo libera il posto. Nomi e contorni si leggono anche nella penombra.

I salvataggi delle tappe 13 e 14 si aprono ancora. La registrazione dell'ultima partita fatta con una versione vecchia, invece, non si può rivedere.

Dal menu scegli il tuo popolo, la mappa, la sua misura e quanti avversari affrontare.

## I popoli

| Popolo | Bonus | Unità unica | Edificio unico | Prodotto da vendere |
|---|---|---|---|---|
| Principato di Trento | Fede +50%, argento +15% | Canopo | Zecca | Vino |
| Tirolo | Fanti e arcieri pronti il 20% prima, dogane sui passi | Schützen | Dogana | Sale |
| Fiemme | Legno +20% | Boscaiolo: scure a due mani, si paga in cibo e legno, anche in caserma | La Regola: tutti i villici raccolgono il 10% in più | Legname (segheria) |
| Ladini | Cibo +15%, la neve non li rallenta, conoscono già i passi alti | Cacciatore di camosci: balestra, vede e tira lontano, usa gli sci | Maso fortificato: tira frecce, ripara 8 unità, +5 popolazione, un po' di cibo | Formaggio (malga) |

Unità ed edifici unici arrivano dall'Età dei Principi. Sul Trentino intero ogni popolo parte da uno dei suoi paesi; nelle valli può partire ovunque.

## La prima partita

La guida parte da sola la prima volta: nove passi, uno alla volta, che si spuntano mentre li fai. Si riapre dal menu (**Con la guida**) o dalla schermata di aiuto (**I**).

## Salvare e riprendere

- **F5** salva la partita (sulle tastiere del Mac può servire **fn+F5**). C'è anche il pulsante nella schermata di aiuto.
- Il gioco salva da solo ogni tre minuti, quando torni al menu e quando chiudi la finestra.
- Dal menu: **Riprendi l'ultima** apre l'ultima, **Partite salvate** le mostra tutte. La partita ripresa parte in pausa: premi **P**.

## Musica e suoni

La musica segue la stagione, la battaglia, la peste e il popolo che guidi. In *Opzioni e tasti* ci sono tre volumi: musica, effetti, ambiente. Fonti e licenze in `suoni/CREDITI.md`.

## Gli eventi oscuri

Si spengono dal menu, in **Altre scelte**.

- **Tasse** (municipio, tasto **T**): nessuna, moderate o pesanti. Rendono argento per ogni villico, ma alzano il malcontento. Lo alzano anche la fame e la peste. Trovi malcontento e paura nel riquadro delle mete.
- **Rivolta**: sopra 45 il paese mugugna, sopra 65 i villici lavorano la metà, sopra 80 una parte prende le forche e attacca granai, dogane e municipio. Puoi mandare i soldati, abbattere il capo con la bandiera, oppure **ascoltare le richieste** (tasto **S** al municipio, 150 argento e tasse tolte): in questo caso gli uomini tornano ai campi.
- **Peste**: dal minuto 9, più probabile se il paese è affollato o se commerci molto. Si passa da vicino a vicino. Rimedi: **quarantena** delle case (tasto **Q** sulla casa: ferma il contagio, ma per un po' perdi quei posti di popolazione), **lazzaretto** (tasto **-** fra gli edifici, dall'Età dei Castelli) e **processione** (tasto **R** alla chiesa, 100 fede).
- **Processi alle streghe**: arrivano quando la paura è alta e c'è fame o peste. Istruire il processo dà fede e quiete, ma porta via due villici e lascia un sospetto che non passa. Difendere le accusate costa fede e malcontento, ma scioglie la paura. Se non scegli entro 45 secondi, il paese fa da sé.

Il rogo non si vede mai. La storia dietro: a Cavalese, fra il 1501 e il 1505, quattordici persone furono condannate a morte; nel 1525 i contadini in rivolta assalirono il Buonconsiglio al grido di «Omnia sunt communia». Numeri e soglie sono scelte di gioco, non dati storici.

## Le mappe

| Mappa | Misure | Cosa trovi |
|---|---|---|
| Val d'Adige | piccola, media, grande | Il fondovalle fra Trento e Rovereto |
| Valsugana | piccola, media, grande | La Brenta e i suoi castelli |
| Val di Fiemme | piccola, media, grande | L'Avisio, i boschi e il Lagorai |
| Val di Fassa | piccola, media, grande | L'Avisio fra le Dolomiti |
| Trentino intero | una sola, la più grande | Tutta la provincia, più Bolzano ed Egna |

- **Avversari**: da uno a tre, tutti contro tutti. Chi resta senza paese esce dalla partita. Vince l'ultimo rimasto.
- **Alberi**: si abbattono tutti e non ricrescono. Tagliando si aprono strade nuove. Gli ostacoli veri sono le montagne; l'acqua si passa ai guadi.
- **Borghi**: poche case con due miliziani e un arciere. Batti i difensori, poi resta accanto con almeno 2 soldati per 10 secondi senza nemici vicini. Un borgo tuo dà cibo oppure argento finché lo tieni. Gli altri possono riprenderlo.
- Attorno alle basi c'è prato libero con boschetti, bacche, pietra e argento a portata.
- A ogni partita cambiano i paesi di partenza e il luogo storico. Chi parte più lontano dal luogo comincia con più scorte.
- Le valli sono vere nella forma, ma allargate per giocare. In Fiemme e Fassa alcuni luoghi storici sono **inventati** con i disegni di altri: Castello di Fiemme, Miniere di Predazzo, Torre di Pozza, Miniere di Fassa. In Valsugana ci sono Castel Ivano, Castel Telvana e le Miniere di Palù.
- I salvataggi della tappa 12 non si aprono più: le mappe sono diverse.

Quote: Copernicus GLO-30, (c) DLR e.V. 2010-2014 e (c) Airbus Defence and Space GmbH 2014-2018, fornite nell'ambito del programma Copernicus dall'Unione Europea e dall'ESA; tutti i diritti riservati. La mappa si rigenera con `mappe-13`, uno strumento che non è in questa cartella. Confine: ISTAT, tramite openpolis/geojson-italy.

## Come aprirlo

1. Scompatta l'archivio in una cartella nuova.
2. In Godot scegli **Importa** e seleziona `project.godot`. La prima volta l'importazione delle immagini richiede un po' di tempo.
3. Premi il triangolo ▶ in alto a destra, oppure **Cmd+B**.

## Muovere la mappa

- **Due dita sul trackpad**, oppure il puntatore fermo al bordo dello schermo.
- **Pizzico o rotella**: zoom verso il punto indicato dal puntatore.
- **Barra spaziatrice + trascina**, o tasto centrale: afferri la mappa.
- In *Opzioni e tasti* ci sono velocità separate per trackpad, bordi e zoom. Lo scorrimento ai bordi si può spegnere.

## Il luogo storico

Ogni partita ha **un solo luogo storico**, scelto a caso fra quelli della mappa. Dal menu puoi anche sceglierlo tu.

Per conquistarlo: sfonda la porta, sconfiggi i difensori, poi resta accanto con almeno 3 soldati per 20 secondi, senza nemici vicini. Chi lo tiene può addestrare la sua unità. Se l'avversario lo riconquista, l'unità passa a lui; quelle già addestrate restano tue.

| Luogo | Difficoltà | Unità | Cosa fa |
|---|---|---|---|
| Miniere dei Canopi | 1 | Maestro argentiere (max 8) | Raccoglie argento e pietra al doppio |
| Montalbano di Mori | 1 | Stradiotto | Il cavaliere più veloce, saccheggia i villici |
| Castel Pergine | 2 | Pavesaro | Scudo che ripara dai tiri sé e i vicini |
| Castello di Ossana | 2 | Montanaro della Val di Sole | Veloce anche su neve e ghiaioni, buono contro i cavalieri |
| Castel Pietra | 2 | Fabbro d'armi (max 6) | Ripara macchine d'assedio ed edifici |
| Castel Thun | 3 | Balestriere a cavallo dei Tono | Tira e si allontana |
| Castello di Rovereto | 3 | Bombardiere di San Marco | Lancia pignatte di fuoco: colpisce anche chi sta attorno, rovina gli edifici |
| Castello di Stenico | 3 | Capitano delle Giudicarie (max 3) | I soldati vicini colpiscono il 20% più forte |
| Rocca di Riva | 3 | Balestriere di galea | Tiro lunghissimo che ignora l'armatura |
| Castel Beseno | 4 | Lanzichenecco | Fanteria pesante |
| Buonconsiglio | 4 | Cavaliere della Giostra | Carica devastante |
| Duomo di Trento | 5 | Vescovo (uno solo) | 900 di vita; ogni minuto ricarica tutta la vita dell'esercito attorno a lui |

Dove non è scritto altro, le unità speciali sono al massimo 12 per giocatore. Il Vescovo costa 500 cibo, 500 argento e 400 fede.

Le **marocche di Dro** (rallentano chi le attraversa) e le **piramidi di Segonzano** sono paesaggio e si trovano solo sul Trentino intero.

## Come si vince

La conquista dell'avversario vale sempre. Nel menu puoi aggiungere:

- **Luogo storico**: vince chi lo tiene per 10 minuti di fila.
- **Duomo**: vince chi costruisce il proprio Duomo e lo difende per 10 minuti.
- **Tutte**: valgono entrambe.

## Comandi

Premi **I** in partita per l'elenco completo.

## Dove si cambiano i numeri

Tutto in `scripts/data.gd`: `LUOGHI` per luoghi e difensori, `FACTIONS` per i popoli, `UNITS` per le unità, `TASSE`, `RIVOLTA`, `PESTE_DA`, `MORTALITA` per gli eventi oscuri, `TENUTA_LUOGO` e `TENUTA_DUOMO` per la durata delle vittorie.

## Prove automatiche

- `godot --path . --fixed-fps 60 -- --inputtest` controlla comandi, conquista e unità speciali.
- `godot --path . --fixed-fps 60 -- --mousetest` controlla i movimenti della mappa.
- `godot --headless --path . --fixed-fps 30 -- --autotest --seed 7 --diff difficile --win tutte` fa giocare il computer contro sé stesso. `--faction 0..3` e `--rivale 0..3` scelgono i popoli. `--salva-al 14 nome` salva al minuto 14, `--carica nome` riprende. Con `--luogo duomo` si sceglie il luogo, con `--senza-eventi` si spengono gli eventi oscuri. `--mappa adige|valsugana|fiemme|fassa|trentino`, `--misura piccola|media|grande` e `--avversari 1..3` scelgono il campo.
