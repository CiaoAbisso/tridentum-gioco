# Crediti e licenze dei suoni di Tridentum

Musica composta e generata per il progetto con un programma scritto apposta (sorgenti in `musica/officina/`). Nessun brano di altri, nessun servizio a pagamento o generatore di musica esterno. Tutto il materiale registrato usato qui è **CC0 (pubblico dominio)**: si può usare anche in un gioco venduto, senza obbligo di citazione. Citiamo comunque gli autori.

## Strumenti
| Suono | Fonte | Licenza |
|---|---|---|
| Flauti dritti, ocarina, organo rinascimentale, arpa popolare, cetra a tre corde, salterio ad arco e pizzicato, liuto (registro di liuto di un clavicembalo), campane, campanelle, tamburi, incudine | Versilian Community Sample Library, https://github.com/sgossner/VCSL | CC0 |
| Viella (violino solista), violoncelli, viole, contrabbasso, corno, trombone | VSCO 2 Community Edition, https://github.com/sgossner/VSCO-2-CE | CC0 |
| Ghironda e voci senza parole | generate da zero (`officina/sintesi.py`); nessuna voce reale | nostre |
| Riverbero | generato da zero | nostro |

## Melodie
| File | Origine |
|---|---|
| menu, primavera, estate, autunno, inverno, battaglia, vittoria, sconfitta, tema_0, tema_2, tema_3 e i segnali | originali. Il tema del menu torna in autunno e nella vittoria |
| tema_1 (Tirolo) | la prima frase riprende l'apertura di "Innsbruck, ich muss dich lassen" di Heinrich Isaac (morto nel 1517, pubblico dominio), trascritta a memoria; il resto è originale |
| peste, ev_peste | sequenza gregoriana "Dies irae" (XIII secolo, pubblico dominio), trascritta a memoria e arrangiata da noi |
| partita_1..12, battaglia_2, battaglia_3, menu_2 | originali (29 dicembre 2026), stessi strumenti dei brani precedenti |

## Effetti
| File | Fonte | Licenza |
|---|---|---|
| scure, piccone, martello, ariete, crollo, cade, passi_neve, clic, ordine, costruito, parte di falce e balestra | Kenney, "Impact Sounds" e "RPG Audio" (https://kenney.nl), dalle versioni per Godot di Boyquotes su GitHub; più tamburi, incudine e arpa VCSL | CC0 |
| spada, freccia, balestra, falce (fendente) | MedicineStorm, "Medieval sound effects", https://opengameart.org/content/medieval-sound-effects-weapon-impacts e .../medieval-sound-effects-weapon-textures | CC0 |
| archibugio, bombarda, valanga | generati da zero (la valanga usa anche passi e tonfi Kenney) | nostri + CC0 |
| ballo, laser, tuono, fuoco | composti e generati da zero per la tappa 18 (il ballo è una melodia nostra, non la canzone famosa) | nostri |
| amb_estate, amb_inverno | Thimras, "Park ambiences", https://opengameart.org/content/park-ambiences ; Some Weirdo, "Windy ambient noise", https://opengameart.org/content/windy-ambient-noise | CC0 |
| amb_villaggio | vento di Thimras, più Technopeasant, "Baby Animals", https://opengameart.org/content/baby-animals-sounds-pack , colpi di incudine VCSL e di legno Kenney | CC0 |

Dal 29 dicembre 2026 amb_estate e amb_villaggio non contengono più uccelli: resta l'acqua con un filo di vento.

I file di OpenGameArt vengono dalla copia https://github.com/zuujis-cc0 , che dichiara CC0 per ogni voce. Le pagine originali non sono state riaperte: prima di una vendita conviene ricontrollarle.

## Misure
Musica stereo 44.100 Hz, -16 LUFS, picchi sotto -1 dB, cicli chiusi al campione esatto (la coda del riverbero rientra all'inizio). Ambienti fra -28 e -30 LUFS. Effetti mono. Le stagioni, la battaglia e la peste hanno tutte il re come nota di base, quindi si possono sfumare una nell'altra.
