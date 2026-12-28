# Project docs index

**BloodLoss** — a local-first retirement planner written in Blood. All docs here are owned by the
documenter; `ARCHITECTURE.md`, `DECISIONS.md` belong to the architect and `docs/research/` is the
reference inventory. Start at the root [`README.md`](../README.md) if you are new.

## Guides

| File | What it is | Audience |
|---|---|---|
| [`../README.md`](../README.md) | What BloodLoss is, install, quick start, layout, status, disclaimer, licence | everyone |
| [`agent-guide.md`](agent-guide.md) | Machine-facing guide: build/test commands, Plan JSON encoding rules, annotated example, field-by-field reference (units, defaults, validation), result shapes, calling the engine from Blood, CLI, determinism/seeds/`rules_id`, extending, fixtures, common errors | agents, developers |
| [`user-guide.md`](user-guide.md) | Every screen, control and flow of the app; getting started, input sections, results tabs, charts, tables, JSON save/load, theme, browser differences, limitations | users |
| [`methodology.md`](methodology.md) | Exactly how every number is calculated: conventions, monthly ledger and annual settlement, returns/inflation, contributions and employer match, income, spending and gross-up, withdrawal order (US/CA), RMDs, cost basis, taxes (US federal, Canada), settlement convergence, metrics, Monte Carlo/historical; sources per table and status of each section | users, reviewers, QA |
| [`features-status.md`](features-status.md) | FR-001…FR-187 → implemented where (file/function) → verified by (test/fixture) → status; kept in sync with QA's `docs/qa/feature-status.md` | team, QA |
| [`development.md`](development.md) | Toolchain, building (native/web), testing, Blood gotchas, troubleshooting | developers |
| [`media/`](media/) | Demo media embedded in the root README: `demo.mp4` (15 s scripted session), `screenshot.png` (Results, dark), `screenshot-light.png` (light theme); built with `tools/capture` + Bloodshot (`32888c8`) | everyone |
| [`../CHANGELOG.md`](../CHANGELOG.md) | Release notes (v0.0.1, architect-signed) | everyone |
| [`faq.md`](faq.md) | Short answers about scope, accuracy, privacy, licensing | everyone |
| [`working-agreement.md`](working-agreement.md) | Team/agent working agreement: package ownership, toolchain, git protocol, non-negotiables | team |

## Specification & design

| File | What it is |
|---|---|
| [`features.md`](features.md) | **Master specification**: unified, deduplicated requirement list FR‑001…FR‑187 with priorities (P0–P3), coverage against both references and the Boldin benchmark, conflict resolutions (C‑1…C‑12), delivery slices (M0–M4). |
| [`use-cases.md`](use-cases.md) | Personas P1–P8 and 20 use cases UC‑01…UC‑20, each mapped to FRs with acceptance signals. |
| [`../ARCHITECTURE.md`](../ARCHITECTURE.md) | Target architecture (architect): **Blood everywhere** (D-001 confirmed), package map (`core`, `us`, `ca`, `engine`, `reporting`, `ui`, `cli`, `apps/native`, `apps/web`, `fixtures`, `tests`), dependency direction, boundaries, testing plan, milestones. |
| [`../DECISIONS.md`](../DECISIONS.md) | Decision log D-001…D-009: D-001 Blood everywhere (confirmed); D-002 licence/provenance, D-003 household scope, D-004 tax scope remain open gates; D-009 Boldin as benchmark only. |
| [`design-review-001.md`](design-review-001.md) | Architect's design review 001 (records/links the Blood alignment). |
| [`design-review-002.md`](design-review-002.md) | Architect's design review 002: Canada / UI architecture (sync `dd94d3b`). Closed: OAS clawback maps into `TaxYear.oas_clawback_cents`; CA couple split via `TaxSettings.income_splitting` (not MFJ); `FilingStatus` doc comment fixed (`1c2d8df`); CSV labels country-aware (`Net Income (cents)` / `Provincial Tax (cents)`, `a40444b`); early-penalty country routing (`e2adc76`); `MultiSummary` country/province (`98bb41a`); visual top-bar inset (`44827be`). Remaining review notes: provincial/net-income labeling on the remaining UI/export surfaces, single-primary province + couple scope, M4 fixture coverage. |
| [`../DECISIONS.md`](../DECISIONS.md) | also D-003 (household scope) and D-010 (P1 vs V2 scope triage: glide path, advanced pensions, budgeting, Medicare/IRMAA deferred; FR-124 scenarios kept in M1) |
| [`research/ignidash-features.md`](research/ignidash-features.md) | Behaviour inventory of `schelskedevco/ignidash` (IGN‑001…166) — reference only, never copied. |
| [`research/mjcrepeau-retirement-planner-features.md`](research/mjcrepeau-retirement-planner-features.md) | Behaviour inventory of `mjcrepeau/retirement-planner` (MJC‑001…159) — reference only. |
| [`research/boldin-features.md`](research/boldin-features.md) | Commercial benchmark notes on Boldin (BOLD‑001…028) + gap table. |

How to read: users start with `../README.md` then `user-guide.md`; agents start with
`agent-guide.md`; to check a number start with `methodology.md`; to know whether something works
read `features-status.md`; to build or fix code read `development.md` and `working-agreement.md`.
