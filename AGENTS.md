# bloodloss — agent guide

BloodLoss is a local-first retirement planner written in Blood (https://github.com/anomalyco/blood).
It runs as a native desktop app (macOS, Windows) and in a web browser (Wasm), with a pure,
deterministic calculation engine shared by both.

## Layout

- `packages/core` (`planner.core`) — plan model, JSON schema, money/format helpers, output shapes.
- `packages/engine` (`planner.engine`) — monthly projection loop, withdrawals, RMDs, analysis, return providers.
- `packages/us` (`planner.us`) — United States tax and benefit rules (versioned tables).
- `packages/ca` (`planner.ca`) — Canada tax and benefit rules.
- `packages/ui` (`planner.ui`) — the shared Blood UI (`draw`/`on` over `ui.View<Msg>`).
- `packages/cli` (`planner.cli`) — command-line runner: plan JSON in, projections/CSV out.
- `apps/native` — desktop entry (`ui.app.run`).
- `apps/web` — Wasm export wrapper + browser host (`ui.web`).
- `docs/` — feature spec (`features.md`), use cases (`use-cases.md`), `agent-guide.md`, `methodology.md`.

## Before editing Blood

Read the Blood skill: `/tmp/bloodref/blood/skills/blood/SKILL.md` (or your own clone of anomalyco/blood),
and `docs/guide/packages.md`. The language is pre-alpha: `let` is mutable (no `let mut`), `@derive(...)`
not `#[derive]`, `needs`/`fails` after the return type, `pub`/`priv` on items and fields.

## Commands (from the repo root, with `~/.blood/bin` on PATH)

```sh
blood check packages/core        # typecheck a package (fast)
blood test packages/core         # run tests (fast, incremental)
blood test                       # whole workspace
blood build                      # native app via apps/native (entry)
blood build apps/web.surface --cdylib --target wasm32-unknown-unknown -o apps/web/dist/surface.wasm
```

## Rules

- All money is integer cents, all rates decimals (0.05 = 5%). Never floats for money.
- The engine never reads the clock, files, network or UI; time comes from the plan's start date.
- Reference repos (ignidash, mjcrepeau) were behaviour references only: never copy their code,
  tests, tables, CSVs or wording. Tax data comes from authoritative published tables, cited in code.
