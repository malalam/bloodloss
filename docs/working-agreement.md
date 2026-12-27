# Working agreement (team + agents)

Everyone on this project (human or agent) follows this page. Read it first, then the Blood
skill and `docs/features.md`.

## The product

**BloodLoss** — a fully featured, local-first retirement planner written **entirely in Blood**
(https://github.com/anomalyco/blood): a pure calculation engine, a native desktop UI for macOS
and Windows (`pkg/ui`), a browser build (`ui.web` + Wasm), and a CLI. Doc set in `docs/`
(`features.md` is the master requirement list FR-001…, `use-cases.md` the journeys).

## Where things live

| Path | Package (namespace) | Owner | What |
|---|---|---|---|
| `packages/core` | `planner.core` | lead | plan model, JSON codec, result shapes, formatting, validation |
| `packages/engine` | `planner.engine` | thing1 | monthly projection loop, withdrawals, RMDs, taxes settlement, return providers, analysis |
| `packages/us` | `planner.us` | thing2 | US federal rules & versioned tables |
| `packages/ca` | `planner.ca` | thing2 | Canada rules & versioned tables |
| `packages/ui` | `planner.ui` | thing3 | the shared screens (`draw(s, v)` / `on(s, msg, cmds)`) |
| `apps/native` | `bloodloss.app` | thing3 | native desktop entry (`ui.app.run`) |
| `apps/web` | `bloodloss.web` | thing3 | Wasm exports + `index.html` + host JS |
| `packages/cli` | `planner.cli` | thing4 | CLI: plan JSON in, projection/CSV out |
| `fixtures/`, `tests` | | thing4 | independent oracle fixtures, invariants, parity checks |
| `docs/` | | documenter | user guide, agent guide, methodology, status |
| `ARCHITECTURE.md`, `DECISIONS.md` | | architect | design review and records |

Only the owner touches a package; ask the owner (via the lead) before editing another package.
Contract changes (types in `planner.core`, function signatures in `planner.us`/`planner.engine`)
must be announced to the lead and reflected in docs.

## Toolchain (this machine)

```sh
export PATH="$HOME/.blood/bin:$PATH"     # blood 0.0.25, blood-dev
cd <your clone of bloodloss>
blood check packages/core               # typecheck one package — fast, run constantly
blood test packages/core                # run tests — fast, incremental
blood test                              # whole workspace
blood build                             # native app (apps/native entry) -> ./bloodloss (macOS arm64)
```

- Blood skill / reference: `/tmp/bloodref/blood/skills/blood/SKILL.md`, `docs/guide/{language,packages,ui}.md`,
  `pkg/ui/README.md`, `pkg/ui/examples/`, `tools/ui-preview/` (browser host recipe).
- SerumUI (MIT, copy-paste components): `/tmp/bloodref/serumui/` (`llms.txt`, `src/components/`).
- Blood Anything (migration helper): `/tmp/bloodref/blood-anything/` — not needed for new Blood code.
- Browser build works: `blood build <ns> --cdylib --target wasm32-unknown-unknown -o surface.wasm`
  (needs `core: "..."`-less package + `ui` + `ui.web` deps; see `apps/web`).

### Blood gotchas learned so far

- `let x = 1` — locals are mutable; `let mut` is a syntax error.
- `@derive(...)` — never `#[derive(...)]`.
- `str` push: `s.push(",")` (a str, not a char); `s.push_byte(b: u8)` for bytes; `std.text.show(x)` to stringify.
- Return type goes before `needs`/`fails`: `fn f(x: T) -> U fails { E }`.
- `pub` on items and on every exported struct field; `priv` on internal ones.
- Money is integer cents (`i64`), rates are decimals (`0.05` = 5%).
- Ownership: values stored/returned must be owned; call `.clone()` on `str`/`Vec` borrows you keep.
- Tests live in sibling `*_tests.blood` files with `test "name" { ... }`; `assert x == y`.

## Git protocol

- The remote `main` is protected: PR + review needed for contributors; the repo owner's account
  (which this machine is logged in as) bypasses it. Everyone here pushes to `main` directly.
- Work in your **own clone** (your workspace folder). Commit small and often:
  `git pull --rebase origin main && git add -A && git commit -m "[engine] ..." && git push`.
- Never force-push. Never commit secrets or `target/`/`.blood/`/built wasm.
- Commit prefix = your area: `[core]`, `[engine]`, `[us]`, `[ca]`, `[ui]`, `[web]`, `[cli]`, `[qa]`, `[docs]`, `[design]`.

## Non-negotiables

1. **No copying** from the reference projects (`ignidash`, `mjcrepeau/retirement-planner`): no code,
   tests, tables, CSVs, wording. They were behaviour references only. Tax numbers come from
   authoritative published sources (IRS revenue procedures, CRA) with the year and source cited in
   the code comment. Market data only from properly licensed datasets.
2. **Pure engine**: no clock, files, network, randomness in calculation code. `Plan.start_year/start_month`
   provides "today". A run is reproducible from `(plan, return stream, seed)`.
3. **Explainable numbers**: every tax rule cites its year; results carry a `rules_id`.
4. **Docs are part of the work**: documenter owns `docs/`; feature owners add concise notes there
   (or message documenter) when behaviour lands.
5. **QA gates everything**: thing4 independently verifies each feature against `docs/features.md`
   with hand-computed fixtures and reports failures to the owner + lead.

## The contract already in the repo

- `packages/core/model.blood` — `Plan` and everything in it (JSON-serializable via `std.Json`).
- `packages/core/result.blood` — `YearRow`, `AccountYear`, `TaxYear`, `Projection`, `RunContext`, `Metrics`, `Phase`.
- `packages/us/lib.blood` — `TaxFacts`, `TaxResult`, `settle`, `rmd_start_age`, `rmd_divisor`,
  `contribution_limit`, `early_penalty_rate` (stubs until thing2 lands).
- `packages/engine/lib.blood` — `project_fixed(plan) -> Projection` (stub until thing1 lands).

## Communication

- Reply to the lead's message with progress/blockers; message another teammate by name
  (`architect`, `thing1`…`thing4`, `documenter`) for interface questions.
- Short status when you finish a slice: what works, what is stubbed, what you need.

## Docs map (documenter-owned)

| File | Contents |
|---|---|
| `README.md` (root) | what BloodLoss is, install, quick start, layout, status, disclaimer, licence |
| `docs/README.md` | docs index — start here |
| `docs/agent-guide.md` | machine-facing guide: Plan JSON schema + field reference, CLI, engine API, determinism, errors |
| `docs/user-guide.md` | every screen and control of the app |
| `docs/methodology.md` | every calculation with sources and status marks |
| `docs/features-status.md` | FR-001…FR-187 → where implemented → verified by → status |
| `docs/development.md` | toolchain, builds, Blood gotchas, troubleshooting |
| `docs/faq.md` | short answers |

When a slice lands, message `documenter` with what works, the FRs it closes, and any new
CLI/UI/rules surface. Never claim a feature works in docs until code + QA say so — use the
status marks (`✅ works` / `◐ partial` / `⬜ not started`).
