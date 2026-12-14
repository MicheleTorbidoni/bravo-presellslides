# Milestone 21 — Pagina e grafico del range

Stai entrando in plan mode per pianificare e poi costruire il milestone 21 di questo progetto (Fase 9). Consegna la nuova pagina interna "Range dei progetti" con il grafico a striscia statico basato sui 16 progetti reali.

## Contesto

- Leggi `@docs/roadmap/fase-9-range-progetti/prd.md`, in particolare il modello dati, la tabella dei dati iniziali e la sezione "Milestone M21".
- Leggi `docs/roadmap/fase-8-criticita-sganciate-segmento/milestones/20-criticita-sganciate-segmento/milestone-log.md` per lo stato attuale dell'app.
- Riusa:
  - `app/frontend/components/MainNav.tsx` (elenco voci del menu);
  - `app/frontend/components/AppShell.tsx`;
  - `app/models/content_config.rb`, con il pattern di lettura dei file in `content/config/`;
  - il design system (`/admin/design-system`, `app/frontend/styles/design-system.css`, `components/ui/`).
- I dati iniziali sono già anonimizzati nella tabella del PRD. Non servono altri file sorgente, e nessun nome cliente deve finire nel repo.

## Il tuo compito

1. Pianifica l'implementazione **solo** del milestone 21 come definito nel PRD. Non pianificare né costruire nulla di M22 (tooltip, hover, fatture verosimili). In particolare decidi e motiva:
   - come disegnare la striscia (SVG o HTML/CSS, eventuale libreria) tenendo conto del tooltip che arriverà in M22 e della compatibilità SSR;
   - se e quali token aggiungere al design system per il verde Analisi e l'arancione Risorse.
2. Dopo che l'utente ha confermato il piano, costruisci solo ciò che rientra nello scope del milestone 21. Lavora su un feature branch: il flusso è feature branch → staging → main.
3. Verifica rispetto ai criteri "Fatto quando" del PRD: percorri la pagina nel browser, in tema chiaro e scuro. Aggiungi i test (accesso autenticato/non autenticato, lettura del file dati), fai gli screenshot desktop e mobile in `tmp/screenshots/` e assicurati che `bin/rails test` e `bin/rails test:system` passino al 100%.
4. Al completamento, scrivi `docs/roadmap/fase-9-range-progetti/milestones/21-pagina-grafico-range/milestone-log.md`, con `## Novità nell'app` in cima (bullet orientati all'utente) e poi le sezioni di dettaglio implementativo: cosa è stato costruito, decisioni prese, cosa serve sapere per M22, eventuali deviazioni dal PRD.

Fammi qualsiasi domanda di chiarimento usando lo strumento AskUserQuestion per definire il piano di implementazione di questo milestone.
