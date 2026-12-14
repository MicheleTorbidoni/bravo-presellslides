# Milestone 21 — Log

## Novità nell'app

- Nel menu di sinistra c'è una nuova voce **"Range progetti"** (icona a grafico), sotto "Sessioni". È visibile solo da autenticati e si evidenzia quando si è sulla pagina.
- La pagina **"Range dei progetti"** è separata dal flusso della call. Mostra la frase da leggere al prospect, la legenda (● Analisi e Servizi, ● Risorse "quota sul totale") e una **striscia orizzontale** con i 16 progetti Bravo conclusi, in forma anonima.
- Ogni progetto è una barra verde semitrasparente posizionata in scala lineare sul suo totale. Dove i progetti si addensano il verde si satura e i cluster emergono da soli.
- Su ogni barra, una barra arancione sale dal basso fino alla quota Risorse sul totale.
- Sotto la striscia ci sono le etichette **€ 9.000** e **€ 90.420**, con la bandierina allineata alla barra estrema, unite da una freccia nel colore primario.
- La pagina funziona in tema chiaro e scuro e resta leggibile su mobile, senza scroll orizzontale. Da non autenticati rimanda al login.

## Cosa è stato costruito

### Dati (`content/config/projects-range.json`)
- `texts`: `intro` (la frase introduttiva) e `legend` (`analysis`, `resources`, `resources_hint`).
- `projects`: 16 elementi `{ id, year, resources, analysis_services, employees, revenue }` presi dalla tabella del PRD. `employees` e `revenue` sono `null` finché non si recuperano. Il totale non è salvato. Nessun campo sensibile (ragione sociale, note, licenze, tipologia).
- Per aggiornare un importo basta modificare il file: in dev la modifica si vede subito, in produzione al riavvio (cache di `ContentConfig`).

### Backend
- `ContentConfig.projects_range` (`app/models/content_config.rb`) restituisce `{ texts:, projects: }`. Ogni progetto ha in più `total` (= resources + analysis_services) e `resources_share` (= resources / total), calcolati a ogni lettura.
- `ProjectsRangeController#show` → `render inertia: "ProjectsRange"`, protetto da `require_authentication`.
- Rotta `GET /projects-range` (`projects_range_path`), aggiunta ai `Disallow:` di `public/robots.txt`. Non va in sitemap né in llms.txt perché è una pagina interna.

### Frontend
- `app/frontend/lib/projects-range.ts`: tipi (`RangeProject`, `ProjectsRangeTexts`) e helper puri: `rangeOf`, `xPercent` (scala lineare con `STRIP_PADDING_PCT` = 4% per lato) e `formatEuro` (`€ 9.000`, arrotondato all'euro).
- `app/frontend/components/projects-range/RangeStrip.tsx`: striscia, barre, etichette min/max con bandierina, freccia.
- `app/javascript/pages/ProjectsRange.tsx`: pagina con `<Head>` completo (title, description, og:title, og:description), `<h1>`, frase, legenda e striscia.
- `MainNav.tsx`: nuova voce in `DEFAULT_NAV_ITEMS`; la voce attiva ora ha anche `aria-current="page"`.
- `AppShell.tsx`: nuova prop opzionale `width="wide"` (`max-w-6xl`). Le altre pagine restano su `max-w-4xl`.

### Design system
- Due nuovi token, chiaro e scuro, in `design-system.css`: `--color-chart-analysis` (verde lime) e `--color-chart-resources` (arancione ambrato). Si usano con il modificatore di opacità (`bg-chart-analysis/55`, `bg-chart-resources/75`).
- Documentati su `/admin/design-system` → Colors, nel nuovo gruppo "Chart" (`palette.ts`, `ColorsSection.tsx`).
- Tutto il resto usa token esistenti: striscia `bg-accent-faded` con `border-hairline`, etichette `bg-ink-muted text-page`, freccia `accent`.

### Test
- `test/models/content_config_test.rb`: 16 progetti P01–P16, totale e quota calcolati (incluso il decimale di P15), min 9.000 e max 90.420, testi, chiavi ammesse nel file (niente totali né campi sensibili).
- `test/controllers/projects_range_controller_test.rb`: redirect al login da non autenticato; da autenticato il componente `ProjectsRange` riceve 16 progetti.
- `test/system/projects_range_test.rb`: click sulla voce di menu → h1, frase, legenda, 16 `[data-project-id]`, etichette min/max, voce attiva, ordine lineare (P14 a sinistra di P02); a 390px nessuno scroll orizzontale. Salva gli screenshot `tmp/screenshots/projects-range-{desktop,mobile}-{light,dark}.png`.
- Risultato: `bin/rails test` 175/175 verdi, `bin/rails test:system` 36/36 verdi (eseguiti con `CI=1`, vedi sotto).

## Decisioni prese

- **HTML/CSS e non SVG, senza librerie.** Le barre sono `div` assoluti con `left: x%`: responsive senza misurare il DOM, nessuna API del browser, quindi SSR e client producono lo stesso markup. Recharts/visx sarebbero sovradimensionati per un grafico senza assi.
- **Formatter importi senza `Intl`**: evita differenze di ICU tra Node (SSR) e browser e il formato `9.000 €` di `it-IT`.
- **Colore primario = `accent`** dell'app (ciano), non il blu del mockup: niente nuovo token blu.
- **Etichette min/max**: la bandierina sta sul bordo sinistro dell'etichetta per il min e sul bordo destro per il max, come nel mockup, così l'etichetta resta dentro la striscia anche agli estremi.

## Cosa serve sapere per M22

- Ogni barra ha `data-project-id` ed è un elemento DOM a sé: basta aggiungere `onMouseEnter`/`onMouseLeave` in `RangeStrip` per gestire l'evidenziazione (blu = `bg-accent`) e attenuare le altre (es. opacità ridotta sulle non attive).
- Il tooltip può essere un div HTML nel container della striscia, posizionato con lo stesso `xPercent(p.total, range)`. Per non farlo uscire dai bordi conviene un `translateX` calcolato dalla x: ancorato a sinistra sotto ~15%, a destra sopra ~85%, centrato altrimenti. Si può fare senza misurare il DOM.
- Le fatture verosimili vanno generate sul client (o sul server) con un PRNG **con seed fisso** (es. mulberry32), così sono deterministiche e coerenti con SSR. Devono restare dentro `rangeOf(reali)`: calcolare il range sui soli reali e passarlo esplicitamente a `xPercent`, invece di ricavarlo dall'elenco unito, per avere min e max invariati per costruzione.
- `employees`/`revenue` sono `null` sui reali: il tooltip mostra "n.d.". `formatEuro` copre gli importi; per il fatturato compatto ("3,5M") servirà un helper apposito.
- Il PRD per M22 dice "colore primario (il blu del mockup)": qui si usa `accent`.

## Deviazioni dal PRD e note

- **Risorse come barra dal basso, non come pallino**: il mockup ha un pallino a metà altezza, il PRD una barra alta quanto la quota. Ho seguito il PRD.
- **Verifica nel browser** fatta con Chrome headless dentro i test di sistema (navigazione dal menu, tema chiaro e scuro, desktop e 390px), perché l'estensione Claude in Chrome non era connessa.
- **Ambiente di test (preesistente, non legato a M21)**: con Chrome 158 tutti i test di sistema fallivano nel teardown, perché Capybara 3.40 passa l'origine `*` a `Storage.clearDataForOrigin` e Chrome la rifiuta. In `test/application_system_test_case.rb` c'è ora una patch mirata che ripiega su `Network.clearBrowserCookies` più la pulizia dell'origine del server di test; va rimossa quando Capybara avrà un fix.
- **Vite in test**: su questa macchina (Ruby compilato per darwin25 su Darwin 27) `Socket.tcp` verso una porta chiusa risulta "connesso", quindi vite_ruby crede che il dev server di test (:3037) sia attivo e le pagine non caricano gli asset. Il workaround è lanciare i test con `CI=1` (vite_ruby salta il proxy) dopo `RAILS_ENV=test bin/vite build --force`. Non ho cambiato nulla nel codice per questo.
