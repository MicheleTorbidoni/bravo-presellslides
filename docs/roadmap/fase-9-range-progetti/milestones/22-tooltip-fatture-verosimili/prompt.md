# Milestone 22 — Tooltip e fatture verosimili

Stai entrando in plan mode per pianificare e poi costruire il milestone 22 di questo progetto (Fase 9). Rende interattivo il grafico del range (hover e tooltip) e aggiunge le fatture verosimili con l'interruttore a icona.

## Contesto

- Leggi `@docs/roadmap/fase-9-range-progetti/prd.md`, in particolare la sezione "Milestone M22".
- Leggi `docs/roadmap/fase-9-range-progetti/milestones/21-pagina-grafico-range/milestone-log.md` per capire come è stata costruita la pagina e il grafico in M21.

## Il tuo compito

1. Pianifica l'implementazione **solo** del milestone 22 come definito nel PRD. In particolare decidi e motiva:
   - come generare le verosimili in modo **stabile** (identiche a ogni apertura), senza mismatch di idratazione con l'SSR, con una distribuzione credibile rispetto ai cluster reali e sempre dentro il range reale;
   - dove avviene la generazione (server o client) e come resta indistinguibile dai dati reali nella vista;
   - come posizionare il tooltip perché non esca mai dallo schermo.
2. Dopo che l'utente ha confermato il piano, costruisci solo ciò che rientra nello scope del milestone 22. Lavora su un feature branch: il flusso è feature branch → staging → main.
3. Verifica rispetto ai criteri "Fatto quando" del PRD: nel browser, hover su barre centrali ed estreme, interruttore on/off, ricarica per controllare la stabilità, tema chiaro e scuro. Aggiungi i test, fai gli screenshot desktop e mobile in `tmp/screenshots/` e assicurati che `bin/rails test` e `bin/rails test:system` passino al 100%.
4. Al completamento, scrivi `docs/roadmap/fase-9-range-progetti/milestones/22-tooltip-fatture-verosimili/milestone-log.md`, con `## Novità nell'app` in cima (bullet orientati all'utente) e poi le sezioni di dettaglio implementativo: cosa è stato costruito, decisioni prese, eventuali deviazioni dal PRD.

Fammi qualsiasi domanda di chiarimento usando lo strumento AskUserQuestion per definire il piano di implementazione di questo milestone.
