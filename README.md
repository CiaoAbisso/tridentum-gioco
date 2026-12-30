![Tridentum: i soldati del Tirolo assediano Castel Beseno di notte](immagini/tridentum.jpg)

# Tridentum

Gioco di strategia in tempo reale nel Trentino medievale. Si gioca da soli contro il computer o **online con gli amici**, da Windows e da Mac insieme.

## Scarica

- **[Windows](https://github.com/CiaoAbisso/tridentum-gioco/releases/latest/download/Tridentum-Windows.zip)**
- **[Mac](https://github.com/CiaoAbisso/tridentum-gioco/releases/latest/download/Tridentum-Mac.zip)**

Ogni file pesa circa 300 MB. È gratis e non serve un account.

## Com'è fatto

![Una città del Tirolo in Val d'Adige](immagini/citta.jpg)

| Un paese ladino d'inverno | La scelta del popolo |
|---|---|
| ![Un paese ladino sotto la neve](immagini/inverno.jpg) | ![Il menu iniziale con i quattro popoli](immagini/menu.jpg) |

## Il codice

Tutto il gioco è aperto da leggere: codice, disegni, mappe e suoni sono nella cartella [sorgente](sorgente). Il collegamento a internet sta in due file, [rete.gd](sorgente/scripts/rete.gd) e [mqtt.gd](sorgente/scripts/mqtt.gd): serve solo per giocare online con gli amici.

Se non ti fidi del file scaricato, puoi aprire il codice con Godot, un programma gratuito, e giocare da lì: [ecco come](sorgente/README.md). GitHub costruisce anche da solo il gioco partendo da questo codice, e chiunque può [vedere il risultato](https://github.com/CiaoAbisso/tridentum-gioco/actions/workflows/costruisci.yml).

## Aprirlo su Windows

1. Tasto destro sul file scaricato, poi **Estrai tutto**.
2. Nella cartella estratta apri **Tridentum.exe**.
3. La prima volta può comparire un avviso azzurro, perché il gioco non ha una firma a pagamento. Premi **Ulteriori informazioni**, poi **Esegui comunque**.

## Aprirlo su Mac

1. Doppio clic sul file scaricato, poi trascina **Tridentum** nella cartella **Applicazioni**.
2. Apri Tridentum. La prima volta il Mac lo blocca, perché il gioco non ha una firma a pagamento: chiudi l'avviso.
3. Apri **Impostazioni di Sistema**, poi **Privacy e sicurezza**. Scorri in basso e premi **Apri comunque** accanto a Tridentum.

## Giocare insieme

1. Nel menu del gioco apri **Online con amici**.
2. Uno preme **Crea partita** e manda agli altri il **codice di sei caratteri**.
3. Gli altri scrivono il codice e premono **Entra**.
4. Quando ci siete tutti, chi ha creato la stanza preme **Si comincia**.

Si gioca da due a quattro persone. Dovete avere tutti la stessa versione: se il gioco vi dice che sono diverse, riscaricatelo da qui.

Il collegamento passa da servizi pubblici gratuiti, che non danno garanzie. Se non funziona, riprovate più tardi o da un'altra rete: scuole e uffici spesso bloccano i giochi.
