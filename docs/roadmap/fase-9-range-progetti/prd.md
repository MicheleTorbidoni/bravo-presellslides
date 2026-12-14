# Bravo Manufacturing Pre-Sale Tool — Fase 9: Range dei progetti

> **Informazioni su questi file di roadmap:** questa cartella (`docs/roadmap/fase-9-range-progetti/`) contiene il PRD della **Fase 9**, un incremento costruito **sopra** i milestone già rilasciati (fino a M20, Fase 8). Come le fasi precedenti è un artefatto di guida: nessun codice, configurazione o logica di runtime deve importare o dipendere da questi file. La fonte di verità è il codice.

## Cosa stiamo costruendo

Una nuova pagina interna, **"Range dei progetti"**, raggiungibile dal menu di sinistra accanto a "Sessioni" e **indipendente dal flusso della call** presale. Il commerciale la apre quando il prospect chiede *"Ok, ma di che cifre parliamo?"*.

La pagina non risponde con un prezzo. Mostra su una striscia orizzontale tutti i progetti Bravo conclusi, in forma anonima: il minimo, il massimo, i raggruppamenti tipici e il peso della componente **Risorse** rispetto ad **Analisi e Servizi**. Il messaggio da far passare è che il prezzo non dipende solo da organico o fatturato. Il progetto del prospect può cadere in qualunque punto del range, e per capire dove serve un'attività di analisi approfondita. È anche lo spunto per spiegare il processo di Bravo nel definire il prezzo.

Lo scopo è **comunicativo, non certificativo**. Per questo un interruttore discreto, attivo di default, aggiunge alle fatture reali alcune **fatture verosimili** che rendono la visualizzazione più ricca e densa.

La Fase 9 è costruita in **due milestone** (M21, M22) sullo stack esistente (Rails 8 + Inertia + React 19 + Tailwind v4 e il design system dell'app).

---

### Cosa fa l'app

- Nel menu di sinistra compare una nuova voce **"Range progetti"**, sotto "Sessioni".
- La pagina mostra una frase introduttiva da leggere al prospect e una legenda in linea (Analisi e Servizi / Risorse).
- Una **striscia orizzontale** in scala lineare posiziona ogni progetto in base al suo importo totale.
- Ogni progetto è una **barra verde** semitrasparente a tutta altezza: dove i progetti si addensano le barre si sovrappongono e il verde si satura, così i cluster emergono da soli.
- Su ogni barra, una **barra arancione** parte dal basso ed è alta quanto la quota Risorse sul totale.
- Sotto la striscia ci sono le etichette dell'**importo minimo** e **massimo**, unite da una freccia che indica il range.
- **In hover** su una barra: la barra si evidenzia in blu, le altre si attenuano e compare un tooltip con totale, anno, Analisi e Servizi, Risorse, dipendenti e fatturato.
- Un **interruttore a sola icona**, discreto e attivo di default, aggiunge circa 24 fatture verosimili (circa 40 barre in tutto). Le verosimili sono indistinguibili dalle reali.

---

### Già presente nella codebase

- Login e protezione delle pagine (`require_authentication`), utente corrente.
- L'AppShell con il menu di sinistra (`app/frontend/components/MainNav.tsx`), oggi con la sola voce "Sessioni".
- Il design system completo (token, primitive, tema chiaro/scuro) documentato su `/admin/design-system`.
- Il modello "contenuti da file" in `content/config/*.json`, letto tramite `ContentConfig`.
- `public/robots.txt` con l'elenco dei prefissi riservati.

---

### Fuori scope

- **Interazione touch, click o tastiera sulle barre**: per ora solo hover. L'uso previsto è il desktop in condivisione schermo.
- **Filtri** per segmento, anno o tipologia: l'unica variante è l'interruttore delle verosimili.
- **Collegamento con la sessione presale**: niente progetti "simili al prospect" evidenziati, niente link dalla call. La pagina è separata.
- **Schermata admin o import Excel**: i dati si aggiornano modificando il file di configurazione.
- **Pagina pubblica o link al prospect**: solo utenti autenticati.
- **Esportazione** in PDF o immagine.
- **Campi sensibili o esclusi**: ragione sociale, note, numero licenze e tipologia di vendita non compaiono da nessuna parte, nemmeno nel file dati.
- **Distinzione visiva delle verosimili**, scelta del loro numero e rigenerazione a comando.
- **Asse con tacche o valori intermedi, zoom, animazioni d'ingresso, raggruppamento esplicito dei cluster.**
- **Testi diversi per segmento, note del commerciale, traduzioni.**

---

### Modello dati

Nessuna tabella nel database. I dati stanno in un nuovo file di configurazione, `content/config/projects-range.json`, che contiene:

**Testi della pagina**
- frase introduttiva: il testo da leggere al prospect (vedi M21);
- etichette della legenda: "Analisi e Servizi", "Risorse".

**Progetto** (un elemento per ogni progetto Bravo concluso, una fattura per progetto)
- id: anonimo e progressivo (P01, P02, …), nessun riferimento al cliente;
- anno: l'anno del progetto, senza mese né giorno;
- Risorse: in euro, corrisponde al "Prezzo di vendita licenze Bravo";
- Analisi e Servizi: in euro, corrisponde a "Valore Macro" + "Prezzo di vendita canone" + "Prezzo di vendita servizi";
- dipendenti: facoltativo, da recuperare (oggi assente);
- fatturato: facoltativo, da recuperare (oggi assente).

Il **totale** non si salva: è sempre Risorse + Analisi e Servizi. La **quota Risorse** è Risorse / totale.

Le **fatture verosimili** non si salvano: vengono generate al momento, sempre uguali a ogni apertura.

#### Dati iniziali (dall'Excel "VALORE PROGETTI BRAVO – dic 2026", già anonimizzati)

| id | anno | Risorse | Analisi e Servizi | Totale |
|---|---|---:|---:|---:|
| P01 | 2022 | 4.250 | 5.975 | 10.225 |
| P02 | 2022 | 45.000 | 45.420 | 90.420 |
| P03 | 2022 | 16.548 | 24.952 | 41.500 |
| P04 | 2022 | 47.260 | 38.240 | 85.500 |
| P05 | 2023 | 11.334 | 26.166 | 37.500 |
| P06 | 2024 | 6.300 | 9.420 | 15.720 |
| P07 | 2024 | 22.900 | 30.612 | 53.512 |
| P08 | 2024 | 9.000 | 10.375 | 19.375 |
| P09 | 2024 | 8.600 | 20.314 | 28.914 |
| P10 | 2026 | 11.080 | 23.720 | 34.800 |
| P11 | 2026 | 14.829 | 31.671 | 46.500 |
| P12 | 2026 | 9.000 | 7.450 | 16.450 |
| P13 | 2026 | 4.000 | 7.155 | 11.155 |
| P14 | 2026 | 5.000 | 4.000 | 9.000 |
| P15 | 2026 | 4.500 | 5.459,38 | 9.959,38 |
| P16 | 2026 | 8.579 | 31.421 | 40.000 |

Range reale: **€ 9.000 – € 90.420**. Alcuni totali (servizi "in progress") verranno aggiornati più avanti, modificando il file.

---

## Milestone M21 — Pagina e grafico del range

Consegna la pagina completa in versione **statica**, con i soli dati reali: si vede già come si raggruppano i progetti in scala lineare.

### Cosa viene costruito

- La voce **"Range progetti"** nel menu di sinistra, sotto "Sessioni", con un'icona a grafico, visibile solo da autenticati e attiva quando si è sulla pagina.
- La pagina protetta da login con `<h1>` **"Range dei progetti"** e i metadati obbligatori (title, description, og:title, og:description). Il suo prefisso è aggiunto ai `Disallow:` di `robots.txt`.
- Il file `content/config/projects-range.json` con i 16 progetti della tabella qui sopra e i testi della pagina.
- Sotto il titolo, la **frase introduttiva**: *"Ogni barra è un progetto Bravo concluso. Il costo finale dipende da scelte e analisi che emergono solo approfondendo: il vostro progetto può collocarsi in qualunque punto di questo range."*
- Una **legenda in linea**: ● Analisi e Servizi (verde), ● Risorse (arancione, "quota sul totale").
- La **striscia** a tutta larghezza su sfondo leggero, con scala lineare dal minimo al massimo e un piccolo margine ai lati.
- Per ogni progetto, una **barra verde** sottile, di un solo colore e semitrasparente (le sovrapposizioni saturano il verde), e una **barra arancione** dal basso, alta quanto la quota Risorse.
- Sotto la striscia, l'**etichetta del minimo** e quella **del massimo**, ciascuna con la punta allineata alla barra corrispondente, unite da una freccia nel colore primario. Importi in formato italiano (€ 9.000).
- Colori e superfici dal design system. Se servono nuovi token (verde Analisi, arancione Risorse), vanno aggiunti al design system e non usati come valori ad hoc. Tema chiaro e scuro funzionanti.
- Layout pensato per il desktop, che resta leggibile anche su schermi stretti.

### Cosa M21 esplicitamente NON include

- Tooltip ed evidenziazione in hover (M22).
- Fatture verosimili e interruttore (M22).
- Asse con valori intermedi, filtri, interazione touch o click.

### Fatto quando

Da autenticato, clicco "Range progetti" nel menu e vedo la pagina con frase, legenda e striscia. Ci sono 16 barre posizionate in scala lineare, ognuna con la sua quota arancione, i cluster si leggono dalle sovrapposizioni e sotto ci sono le etichette € 9.000 e € 90.420 con la freccia. Tutto funziona in tema chiaro e scuro, su desktop e su mobile. Da non autenticato la pagina rimanda al login.

---

## Milestone M22 — Tooltip e fatture verosimili

Rende il grafico interattivo e lo arricchisce con le fatture verosimili.

### Cosa viene costruito

- **Hover su una barra**: la barra si evidenzia nel colore primario (il blu del mockup) e le altre si attenuano leggermente.
- **Tooltip** sopra la barra, con la punta che la indica, nello stile del mockup (sfondo primario, testo chiaro). Il contenuto, in quest'ordine:
  - **Totale** in grande;
  - **anno** in piccolo;
  - ● **Analisi e Servizi**: €;
  - ● **Risorse**: €;
  - **Dipendenti**;
  - **Fatturato** in formato compatto (per esempio "3,5M").

  Gli importi sono in formato italiano. "n.d." dove il dato manca. Vicino ai bordi il tooltip si sposta all'interno per non uscire dallo schermo.
- Un **interruttore a sola icona**, molto discreto (in un angolo, colore attenuato), con un tooltip comprensibile al commerciale. È **attivo di default** a ogni apertura della pagina, e la scelta non viene ricordata.
- Da attivo aggiunge **circa 24 fatture verosimili** (circa 40 barre in tutto):
  - distribuite come i reali, più fitte nei cluster esistenti e qualcuna nelle zone vuote;
  - sempre **dentro il range reale**, quindi min e max non cambiano;
  - con una quota Risorse plausibile (tra il 20% e il 55% circa) e un anno plausibile (2022–2026);
  - **stabili**: identiche a ogni apertura.
- Le verosimili hanno lo stesso aspetto e lo stesso tooltip delle reali. Dipendenti e fatturato seguono la completezza dei dati reali: "n.d." finché mancano sui reali, valori verosimili quando arriveranno.
- Da spento il grafico mostra solo i 16 progetti reali.

### Cosa M22 esplicitamente NON include

- Tooltip fissato con il click, navigazione da tastiera, supporto touch.
- Scelta del numero di verosimili, rigenerazione, distinzione visiva.
- Percentuale Risorse nel tooltip.

### Fatto quando

Aprendo la pagina vedo circa 40 barre e l'interruttore a icona attivo. Passando su una barra questa diventa blu, le altre si attenuano e compare il tooltip con totale, anno, Analisi e Servizi, Risorse, dipendenti e fatturato ("n.d."), senza uscire dallo schermo neanche sulle barre agli estremi. Spegnendo l'interruttore restano le 16 barre reali, con min e max invariati. Ricaricando, le verosimili sono identiche a prima e l'interruttore è di nuovo attivo.
