# Milestone 22 — Log

## Novità nell'app

- **Hover sulle barre**: passando il mouse sulla striscia, la barra più vicina al cursore si colora nel colore primario e le altre si attenuano.
- **Tooltip** sopra la barra, con la punta che la indica:
  - totale in grande e anno in piccolo;
  - ● Analisi e Servizi, ● Risorse;
  - Dipendenti e Fatturato ("n.d." finché il dato manca).
- Vicino ai bordi il tooltip si sposta verso l'interno e non esce mai dallo schermo. Se sopra la striscia non c'è spazio, si apre sotto.
- **Interruttore a sola icona**, molto discreto, a destra della legenda. È attivo a ogni apertura e aggiunge **42 fatture verosimili**, per 58 barre in tutto. 36 si addensano dove si addensano le reali; altre 6 riempiono in modo irregolare la fascia € 56.000 – € 85.400, altrimenti vuota: hanno lo stesso aspetto e lo stesso tooltip delle reali e restano dentro il range reale.
- Spegnendolo restano i 16 progetti reali, con le etichette € 9.000 / € 90.420 invariate. Ricaricando la pagina le verosimili sono identiche a prima e l'interruttore è di nuovo attivo.

## Cosa è stato costruito

### Generazione delle verosimili (`app/models/projects_range/plausible.rb`)
- `ProjectsRange::Plausible.generate(real_projects, count: 36, seed: SEED)` è una funzione pura con `Random.new(SEED)`.
- **Distribuzione**, con stima a nuclei **adattiva** sui totali reali, perché la densità delle verosimili ricalchi quella reale:
  - ogni verosimile nasce accanto a un reale scelto a caso, tutti con la stessa probabilità: le zone affollate ricevono proporzionalmente più barre;
  - il rumore gaussiano (Box-Muller) ha come σ la spaziatura locale di quel reale, cioè la distanza dal 2° vicino reale, limitata a 1,5–6% del range. È stretto nei cluster e più largo attorno ai progetti isolati, che quindi generano poche barre sparse e non nuovi cluster;
  - non c'è più una componente uniforme (nella prima versione era il 25%): appiattiva la distribuzione e riempiva zone che nei reali sono vuote;
  - totali arrotondati a 50 € e accettati solo se **strettamente dentro** (min, max) dei reali, altrimenti riestratti: min e max non cambiano per costruzione.
- **Fasce di riempimento** (`plausible.bands` in `projects-range.json`, oggi `[{ from: 56000, to: 85400, count: 6 }]`):
  - aggiungono verosimili in una zona altrimenti vuota, oltre a quelle guidate dalla densità;
  - usano un flusso casuale separato (`seed + 1`), quindi aggiungere o ritoccare una fascia non cambia le altre 36;
  - dentro la fascia sono stratificate: 6 tratti uguali, una fattura in un punto casuale di ciascuno, quindi irregolari ma senza grumi;
  - sono limitate strettamente dentro il range reale.

  Oggi cadono a € 56.050, 61.700, 70.650, 73.900, 77.100, 84.800 (id S37–S42).
- **Seed `1777`**: scelto fra i seed 1–2000 come quello il cui istogramma (12 fasce) è più vicino a quello reale scalato a 36, per ridurre il rumore di campionamento. Con i dati di oggi le fasce reali `[5,2,1,1,3,1,1,0,0,0,0,2]` diventano `[11,5,2,2,8,3,2,0,0,0,0,3]` verosimili. Se i dati cambiano, la generazione segue comunque la nuova densità (il seed potrà essere riottimizzato).
- Quota Risorse uniforme 20–55%, con `resources = round(total × quota)` e `analysis_services = total − resources`. Anno uniforme 2022–2026.
- **Dipendenti e fatturato seguono la completezza dei reali**:
  - `nil` finché nessun reale li ha;
  - quando arriveranno, con probabilità pari alla quota di reali che li hanno, un valore reale a caso ±25% (fatturato arrotondato ai 10.000 €).
- Id `S01…S24`: sono solo chiavi e hook per i test, non compaiono nella vista.
- `ContentConfig.projects_range` aggiunge la prop `plausible_projects`, con la stessa forma dei progetti reali.

### Frontend
- `ProjectsRange.tsx`:
  - stato `withPlausible` (`useState(true)`, mai persistito);
  - unisce reali e verosimili e **ordina per totale**, così l'ordine di disegno non distingue i due gruppi;
  - calcola il range **solo sui reali** e lo passa a `RangeStrip`;
  - pulsante icona `Layers` con `aria-pressed` e `aria-label` "Includi progetti di esempio".
- `RangeStrip.tsx`:
  - prop `range` esplicita; barra arancione alta quanto la quota Risorse sul totale, con `data-resources-bar`;
  - `onMouseMove` sulla striscia attiva la barra più vicina entro 12px (`nearestProject`), così restano raggiungibili anche le barre sovrapposte;
  - barra attiva `bg-accent-display` + `z-10`, le altre `opacity-40`; `data-active` per i test.
- `RangeTooltip.tsx` (nuovo): renderizzato solo con una barra attiva, quindi mai in SSR. In `useLayoutEffect` misura tooltip, striscia e viewport e poi:
  - centra il box sulla barra e lo limita orizzontalmente alla viewport (8px di margine);
  - posiziona la punta sulla barra dentro il box, lontano dagli angoli arrotondati;
  - lo apre sotto la striscia se sopra non c'è spazio.

  È `pointer-events-none` e resta invisibile finché la posizione non è calcolata (niente sfarfallio).
- `lib/projects-range.ts`: `formatCompact` ("3,5M", "850k", senza `Intl`), `nearestProject`, `NOT_AVAILABLE` ("n.d.").

### Test
- `test/models/projects_range_plausible_test.rb`:
  - 36 elementi (senza fasce) strettamente dentro il range, quindi min e max dell'insieme invariati;
  - coerenza A&S + Risorse = totale, quota 20–55%, anni 2022–2026, id univoci;
  - stabilità tra chiamate;
  - aderenza alla densità reale: istogramma a 12 fasce, zero verosimili dove non ci sono reali e le altre fasce in proporzione;
  - fascia configurata: 42 elementi in tutto, le prime 36 identiche a quelle senza fascia, le 6 della fascia dentro € 56.000 – € 85.400 con una per ogni sesto; fascia troppo larga limitata dentro il range;
  - dipendenti e fatturato `nil` con i dati attuali e valorizzati con reali sintetici completi.
- `test/controllers/projects_range_controller_test.rb`: `plausible_projects` con 42 elementi.
- `test/system/projects_range_test.rb`:
  - 58 barre e interruttore attivo all'apertura;
  - barra Risorse alta quanto la quota sul totale (P04 circa 55%, P14 circa 56%);
  - hover su una barra centrale (P07) e sulle estreme (P14, P02): barra attiva, altre attenuate, contenuto del tooltip con "n.d.", rect dentro la viewport;
  - uscendo dalla striscia il tooltip si chiude;
  - interruttore spento → 16 barre con min e max invariati;
  - ricarica → interruttore attivo e id e posizioni delle 58 barre identici;
  - mobile senza scroll orizzontale.
- Screenshot: `tmp/screenshots/projects-range-m22-tooltip-{center,edge}-{light,dark}.png`, `projects-range-m22-real-only.png`, `projects-range-mobile-{light,dark}.png`.
- Risultato: `bin/rails test` 183/183, `bin/rails test:system` 38/38 (con `CI=1` dopo `RAILS_ENV=test bin/vite build --force`, workaround d'ambiente descritto nel log di M21).

## Decisioni prese

- **Generazione sul server e non sul client**: SSR e client ricevono le stesse props, quindi non può esserci mismatch di idratazione e non serve un PRNG duplicato in JS. Le verosimili sono identiche a ogni richiesta e la logica si testa in Minitest. Cambiano solo se si modifica `projects-range.json`, e in quel caso seguono i nuovi cluster.
- **Hover sulla barra più vicina** invece che per singolo elemento: con circa 40 barre di 8px che si sovrappongono, un hit test per elemento renderebbe irraggiungibili le barre coperte.
- **Tooltip misurato solo lato client e solo in hover**: è l'unico modo per garantire che non esca dallo schermo con qualunque larghezza, senza impatto sull'SSR.
- **Colore del tooltip e della barra attiva: `accent-display`** (scelta dell'utente), cioè ciano scuro con testo bianco in chiaro e ciano chiaro con testo scuro in scuro. Nessun nuovo token.

## Deviazioni dal PRD
- **42 verosimili invece di "circa 24"** (58 barre invece di circa 40), su richiesta dell'utente:
  - 36 seguono la densità reale, rispettando zone più cariche e meno cariche;
  - 6 riempiono esplicitamente la fascia € 56.000 – € 85.400 tramite una fascia configurabile. Le altre zone vuote restano vuote.
- Le Risorse sono state provate per un momento **in valore** (altezza proporzionale all'importo in euro), poi su richiesta dell'utente si è tornati alla **quota sul totale** del PRD. Legenda "Risorse (quota sul totale)".

- **Nessun suggerimento visibile sull'interruttore**: il PRD prevedeva "un tooltip comprensibile al commerciale"; su richiesta dell'utente l'icona non ha hint visibili, solo un `aria-label` per gli screen reader.
- **Colore primario**: `accent-display` dell'app (ciano) invece del blu del mockup, come già in M21 per la freccia.
- Nel tooltip l'anno sta sotto il totale, entrambi allineati a destra come il totale del mockup.
- La verifica nel browser è stata fatta con Chrome headless nei test di sistema (hover centrale ed estremo, on/off, ricarica, chiaro e scuro, mobile).
- Test instabile preesistente, non legato a M22: `HubspotSimulatorTest` (`skip_intro` preme la freccia 10 volte con attese di 0,2s) a volte non arriva in fondo all'intro; rilanciato passa.

## Aggiunta successiva — Canone (dicembre 2026)

### Novità nell'app
- Ogni barra mostra anche il **Canone**: un segmento **blu** appoggiato sopra quello arancione delle Risorse, alto quanto la quota Canone sul totale. Il verde a tutta altezza rappresenta Analisi e Servizi senza il Canone.
- In legenda compare "● Canone (quota sul totale)", tra Analisi e Servizi e Risorse.
- Nel tooltip "Analisi e Servizi" mostra l'importo senza Canone, seguito dalla riga "● Canone € …". Il totale non cambia, quindi le barre restano dove sono.

### Dettagli
- `projects-range.json`: nuovo campo `subscription` per progetto, cioè il "Prezzo di vendita canone" dell'Excel (abbinato per Risorse e Analisi e Servizi; nel repo ci sono solo i valori, nessun nome). `analysis_services` resta il valore dell'Excel (Macro + Canone + Servizi). Nuova etichetta `legend.subscription` = "Canone".
- `ContentConfig.projects_range`: in più `subscription`, `analysis_net` (= `analysis_services − subscription`) e `subscription_share` (= `subscription / total`).
- Verosimili: il Canone è la quota di un reale scelto a caso, ±20%. Esce da un flusso casuale separato (`seed + 2`), quindi totali, Risorse, anni e posizioni delle 42 verosimili sono rimasti identici. Il Canone non supera mai Analisi e Servizi.
- Nuovo token `--color-chart-subscription` (blu, chiaro e scuro), documentato su `/admin/design-system` → Colors → Chart.
- Tooltip più compatto (totale `text-xl`, spaziature ridotte): con la riga in più deve restare sopra la striscia invece di aprirsi sotto e coprire le etichette min/max.
- Test: valori del Canone e campi calcolati, coerenza del Canone delle verosimili, altezza e posizione del segmento blu (P04: 10.000 / 85.500, appoggiato sull'arancione), contenuto del tooltip (P07: A&S € 25.612, Canone € 5.000). Il test di sistema ora riporta la finestra a 1400px nel `setup`, perché dipendeva dall'ordine dei test.
- Risultato: `bin/rails test` 184/184, `bin/rails test:system` 38/38.

## Aggiunta successiva — Dipendenti e fatturato (dicembre 2026)

### Novità nell'app
- Nel tooltip ora compaiono **dipendenti e fatturato** di ogni progetto (es. "240" e "28,4M"). Resta "n.d." solo dove il dato manca: oggi i dipendenti di P15.
- Le fatture verosimili mostrano dipendenti e fatturato plausibili, presi da un progetto reale scelto a caso ±25%. Non sono legati all'importo della fattura, in coerenza con il messaggio della pagina: il prezzo non dipende da organico o fatturato.

### Dettagli
- `projects-range.json`: `employees` e `revenue` valorizzati per P01–P16, legati solo agli id. **Fonti:**
  - Anticipay per P03, P04, P05, P06, P07, P08, P10, P11, P12, P16;
  - fonti pubbliche (Atoka, topaziende/Registro Imprese, aziende.it) per P01, P02, P09, P13, P14, P15.

  P15 ha solo il fatturato: per i dipendenti era disponibile soltanto la fascia 50–99.
- Verosimili: dipendenti e fatturato ora escono da un flusso casuale separato (`seed + 3`). Prima consumavano numeri dal flusso principale, e con i dati reali presenti avrebbero spostato tutte le barre. Il flusso principale continua a consumare gli stessi numeri di prima, quindi totali, Risorse, Canone e anni delle 42 verosimili sono identici.
- Test:
  - campi reali (15 dipendenti, 16 fatturati; P07 240 / 28.364.427);
  - verosimili: barre invariate con o senza dati aziendali, valori nel range reale ±25%, fatturato sempre presente, dipendenti in proporzione ai reali;
  - tooltip: P07 "240" e "28,4M", P14 "42M", P15 "n.d." e "6,3M".
- Risultato: `bin/rails test` 185/185, `bin/rails test:system` 38/38.

## Aggiunta successiva — Istogrammi di fatturato e dipendenti (dicembre 2026)

### Novità nell'app
- Accanto all'interruttore delle verosimili ci sono due nuove icone discrete: **€** (fatturato) e **persone** (dipendenti). Sono spente a ogni apertura.
- Accese, mostrano sotto il grafico un istogramma ciascuna. Ogni colonna sta alla stessa x della barra del progetto sopra, ed è alta quanto il suo fatturato o il numero di dipendenti, in **scala logaritmica**. Accanto al titolo c'è il valore massimo.
- Passando sulle barre del grafico principale si evidenziano anche le colonne corrispondenti, e le altre si attenuano. Funziona anche al contrario, passando sulle colonne. Il tooltip resta sul grafico principale.

### Dettagli
- `RangeHistogram.tsx` (nuovo):
  - colonne `absolute` con lo stesso `xPercent` delle barre;
  - scala log fissata sui valori reali ±25% (il jitter delle verosimili), quindi l'interruttore delle verosimili non la cambia;
  - altezza minima 8%, così nessuna colonna è piatta;
  - colonna assente se il valore manca (oggi i dipendenti di P15 e di alcune verosimili).
- Lo stato di hover (`activeId`) passa da `RangeStrip` alla pagina ed è condiviso tra striscia e istogrammi.
- I tre interruttori sono un piccolo componente locale `IconToggle` in `ProjectsRange.tsx`, con `aria-pressed` e `aria-label` e nessun suggerimento visibile.
- **Perché la scala log:** il fatturato va da € 0,7M a € 203M; in scala lineare quasi tutte le colonne sarebbero schiacciate.
- Test di sistema:
  - interruttori spenti all'apertura;
  - 58 colonne di fatturato, nessuna colonna dipendenti per P15;
  - colonne allineate alla barra entro 1px;
  - hover sulla barra → colonne attive in entrambi gli istogrammi, hover sulla colonna → barra attiva;
  - screenshot chiaro e scuro.
- Risultato: `bin/rails test` 185/185, `bin/rails test:system` 39/39.

## Aggiunta successiva — Curva e "crescita lineare" (dicembre 2026)

### Novità nell'app
- Quando almeno un istogramma è acceso, accanto alle icone compaiono due nuovi pulsanti, entrambi spenti a ogni apertura:
  - **Curva/istogramma**: disegna fatturato e dipendenti come una **curva** (una linea che unisce un pallino per progetto, da sinistra a destra) invece che a colonne. Serve a confrontare le due rese e scegliere quella più efficace; l'altra verrà poi rimossa.
  - **Crescita lineare**: sovrappone a entrambi i grafici una **linea tratteggiata** dal valore più basso, all'estremo sinistro, al valore più alto, all'estremo destro. Rappresenta la percezione "più organico/fatturato = più spesa", da confrontare con l'andamento reale.
- Anche in modalità curva l'hover evidenzia il pallino del progetto, in sincronia con la barra.

### Dettagli
- `RangeHistogram.tsx`: nuove prop `mode` (`"bars"` | `"curve"`) e `showTrend`.
  - La curva e la linea sono un SVG sovrapposto (`viewBox 0 0 100 100`, `preserveAspectRatio="none"`, `vector-effect: non-scaling-stroke`), con le stesse x (`xPercent`) e le stesse altezze delle colonne.
  - I pallini sono elementi HTML (restano tondi a qualsiasi larghezza) e portano `data-histogram-id`, quindi hover e test funzionano come per le colonne.
- **La linea è dritta sullo schermo**: con la scala logaritmica non corrisponde a una crescita lineare in euro. È una guida visiva della percezione. Se servisse fedele ai valori, va resa la scala lineare.
- Icone lucide: `ChartColumn` / `ChartSpline` (cambia con la modalità), `TrendingUp`.
- Test di sistema:
  - i pulsanti appaiono solo con un istogramma acceso;
  - la modalità curva mostra una curva per grafico e i pallini allineati alle barre;
  - la linea compare su entrambi i grafici e resta tornando alle colonne;
  - l'hover sincronizza i pallini;
  - screenshot chiaro e scuro.
- Risultato: `bin/rails test` 185/185, `bin/rails test:system` 40/40.

## Aggiunta successiva — Assi, percentuali e impostazioni (dicembre 2026)

### Novità nell'app
- I grafici di **fatturato e dipendenti** sono più alti (circa 176px su desktop), così la volatilità si vede meglio.
- Hanno un **asse Y** con 5 valori: minimo, quartili e massimo della scala logaritmica, con linee guida tratteggiate.
- In hover compare il **valore del progetto** sul suo nodo (o colonna) in entrambi i grafici, per esempio "28,4M" e "240".
- Nel riquadro, accanto agli importi di Analisi e Servizi, Canone e Risorse c'è la **percentuale sul totale**.
- Nuovo pulsante **Impostazioni** (icona a cursori) che apre un dialog con due opzioni, ricordate nel browser:
  - **Mostra la ragione sociale nel riquadro.** Le fatture verosimili non ne hanno (scelta dell'utente), quindi con l'opzione attiva si distinguono dalle reali.
  - **Disponi le fatture negli ultimi X mesi.** Nel riquadro al posto dell'anno c'è sempre "mese anno". Con il campo vuoto è la data reale. Con un numero, l'età di ogni fattura è scalata in proporzione: la più vecchia finisce a X mesi fa, l'ordine e l'alternanza delle date restano quelli reali e nessuna va oltre X mesi.

### Dettagli
- `projects-range.json`: nuovi campi `date` (mese reale della fattura, dall'Excel) e `company` (ragione sociale, dall'Excel).
  - **Questo supera la regola del PRD "nessun nome cliente nel repo"**: è una decisione esplicita dell'utente, presa quando ha chiesto l'opzione. I nomi ora sono nella storia git.
- `ContentConfig.projects_range`: in più `date` (`YYYY-MM`), `company` e `today` (mese corrente dal server). `today` viene dal server per non usare `Date.now()` durante il render (SSR).
- Verosimili: `date` è un mese casuale nel loro anno, su un flusso separato (`seed + 4`), e `company` è `nil`. Le barre non si spostano.
- `lib/projects-range.ts`: `monthIndex`, `formatMonth` ("feb 2024") e `displayMonths`. La compressione è calcolata su tutte le fatture (reali + verosimili), così non cambia con l'interruttore.
- Impostazioni salvate in `localStorage` (`projects-range-settings`) con try/catch. Vengono lette dopo il mount, quindi l'SSR usa sempre i default.
- Il dialog usa le primitive `Dialog`, `Checkbox` e `Input` del design system.
- Tooltip: ragione sociale a sinistra e mese a destra sulla stessa riga, così l'altezza non cresce e il riquadro resta sopra la striscia.
- Test:
  - dati: data e ragione sociale per P01–P16; verosimili con mese nel loro anno e senza nome;
  - sistema:
    - tacche dell'asse Y;
    - valore sul nodo in hover;
    - percentuali nel tooltip (48% / 9% / 43% per P07);
    - dialog: ragione sociale visibile;
    - 12 mesi: date dentro la finestra e ordine preservato;
    - verosimile senza nome;
    - impostazioni ricordate dopo la ricarica.
- Risultato: `bin/rails test` 186/186, `bin/rails test:system` 41/41.
