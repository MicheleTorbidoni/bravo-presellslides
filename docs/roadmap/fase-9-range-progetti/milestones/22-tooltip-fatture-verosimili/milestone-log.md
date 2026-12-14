# Milestone 22 — Log

## Novità nell'app

- **Hover sulle barre**: passando il mouse sulla striscia, la barra più vicina al cursore si colora nel colore primario e le altre si attenuano.
- **Tooltip** sopra la barra, con la punta che la indica:
  - totale in grande e anno in piccolo;
  - ● Analisi e Servizi, ● Risorse;
  - Dipendenti e Fatturato ("n.d." finché il dato manca).
- Vicino ai bordi il tooltip si sposta verso l'interno e non esce mai dallo schermo. Se sopra la striscia non c'è spazio, si apre sotto.
- **Interruttore a sola icona**, molto discreto, a destra della legenda. È attivo a ogni apertura e aggiunge **24 fatture verosimili**, per circa 40 barre in tutto: hanno lo stesso aspetto e lo stesso tooltip delle reali e restano dentro il range reale.
- Spegnendolo restano i 16 progetti reali, con le etichette € 9.000 / € 90.420 invariate. Ricaricando la pagina le verosimili sono identiche a prima e l'interruttore è di nuovo attivo.

## Cosa è stato costruito

### Generazione delle verosimili (`app/models/projects_range/plausible.rb`)
- `ProjectsRange::Plausible.generate(real_projects, count: 24, seed: SEED)` è una funzione pura con `Random.new(SEED)` (seed fisso `20_261_214`).
- **Distribuzione**, con stima a nuclei sui totali reali:
  - circa il 75% nasce accanto a un reale scelto a caso, con rumore gaussiano (Box-Muller, σ = 4% del range): così i cluster si addensano;
  - circa il 25% è uniforme sul range, per coprire anche le zone vuote;
  - totali arrotondati a 50 € e accettati solo se **strettamente dentro** (min, max) dei reali, altrimenti riestratti: min e max non cambiano per costruzione.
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
  - prop `range` esplicita;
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
  - 24 elementi strettamente dentro il range, quindi min e max dell'insieme invariati;
  - coerenza A&S + Risorse = totale, quota 20–55%, anni 2022–2026, id univoci;
  - stabilità tra chiamate;
  - aderenza ai cluster (almeno il 60% entro 2σ da un reale; oggi la quasi totalità);
  - dipendenti e fatturato `nil` con i dati attuali e valorizzati con reali sintetici completi.
- `test/controllers/projects_range_controller_test.rb`: `plausible_projects` con 24 elementi.
- `test/system/projects_range_test.rb`:
  - 40 barre e interruttore attivo all'apertura;
  - hover su una barra centrale (P07) e sulle estreme (P14, P02): barra attiva, altre attenuate, contenuto del tooltip con "n.d.", rect dentro la viewport;
  - uscendo dalla striscia il tooltip si chiude;
  - interruttore spento → 16 barre con min e max invariati;
  - ricarica → interruttore attivo e id e posizioni delle 40 barre identici;
  - mobile senza scroll orizzontale.
- Screenshot: `tmp/screenshots/projects-range-m22-tooltip-{center,edge}-{light,dark}.png`, `projects-range-m22-real-only.png`, `projects-range-mobile-{light,dark}.png`.
- Risultato: `bin/rails test` 181/181, `bin/rails test:system` 38/38 (con `CI=1` dopo `RAILS_ENV=test bin/vite build --force`, workaround d'ambiente descritto nel log di M21).

## Decisioni prese

- **Generazione sul server e non sul client**: SSR e client ricevono le stesse props, quindi non può esserci mismatch di idratazione e non serve un PRNG duplicato in JS. Le verosimili sono identiche a ogni richiesta e la logica si testa in Minitest. Cambiano solo se si modifica `projects-range.json`, e in quel caso seguono i nuovi cluster.
- **Hover sulla barra più vicina** invece che per singolo elemento: con circa 40 barre di 8px che si sovrappongono, un hit test per elemento renderebbe irraggiungibili le barre coperte.
- **Tooltip misurato solo lato client e solo in hover**: è l'unico modo per garantire che non esca dallo schermo con qualunque larghezza, senza impatto sull'SSR.
- **Colore del tooltip e della barra attiva: `accent-display`** (scelta dell'utente), cioè ciano scuro con testo bianco in chiaro e ciano chiaro con testo scuro in scuro. Nessun nuovo token.

## Deviazioni dal PRD

- **Nessun suggerimento visibile sull'interruttore**: il PRD prevedeva "un tooltip comprensibile al commerciale"; su richiesta dell'utente l'icona non ha hint visibili, solo un `aria-label` per gli screen reader.
- **Colore primario**: `accent-display` dell'app (ciano) invece del blu del mockup, come già in M21 per la freccia.
- Nel tooltip l'anno sta sotto il totale, entrambi allineati a destra come il totale del mockup.
- La verifica nel browser è stata fatta con Chrome headless nei test di sistema (hover centrale ed estremo, on/off, ricarica, chiaro e scuro, mobile).
