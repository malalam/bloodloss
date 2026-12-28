# BloodLoss

**BloodLoss** is a local-first retirement planner written entirely in [Blood](https://github.com/anomalyco/blood).
One pure, deterministic calculation engine drives a native desktop app (macOS, Windows), a browser
build (Wasm) and a command-line runner. Your plan is a single JSON document that stays on your
machine; nothing is sent to a server and no account is needed.

- **Plan** — accounts, income streams, expenses, debts, physical assets, contribution rules,
  market assumptions, tax settings, simulation settings.
- **Projection** — a month-by-month ledger with annual tax settlement (US federal first, Canada next).
- **Analysis** — fixed returns, Monte Carlo, historical backtest.
- **Outputs** — year-by-year tables, charts, key metrics, CSV/JSON export, print report.

![BloodLoss Results tab — Monte Carlo analysis](docs/media/screenshot.png)

▶ **[Watch the demo (15 s, MP4)](docs/media/demo.mp4)** — scripted session: Plan → Results with chart hover → Pessimistic scenario → Monte Carlo on demand → Report → light theme with the Appearance menu. Light theme + Appearance menu: [`docs/media/screenshot-light.png`](docs/media/screenshot-light.png). Rebuild them with `sh scripts/capture-demo.sh` ([`tools/capture`](tools/capture) renders the app headlessly; the clip is titled and encoded with [Bloodshot](https://github.com/anomalyco/blood).

> **Status: feature-complete P1 (early, pre-alpha toolchain).** What works today, tested end to
> end: the plan model, JSON codec, validation, demo plans and formatting (`planner.core`); US
> federal 2026 tax rules (`planner.us`, 56 tests) and Canada 2026 federal/provincial rules, CPP/OAS,
> RRIF minimums and limits (`planner.ca`, 35 tests); the projection engine **0.0.1** (`planner.engine`,
> 106 tests) — monthly ledger with annual tax settlement, US + Canada, fixed-return, seeded
> stochastic and Monte Carlo projections, withdrawal strategies, RMDs/RRIF minimums, Roth
> conversions, glide path, US Social Security claiming, contribution-limit breaches, age-65+
> credits, opt-in Medicare/IRMAA and ACA premium tax credit, return scenarios (Pessimistic / Average); the CLI
> (`planner.cli`); the shared UI screens (`packages/ui`, 69 headless tests), the native desktop
> app (`apps/native`) and the browser build with PWA shell (`apps/web`); independent QA fixtures,
> invariants and oracles (`packages/qa`, 91 tests; `fixtures/`; `docs/qa/feature-status.md`).
> **Workspace: 408 tests, 408 passing** (`blood test`; engine version 0.0.1).
>
> Not modelled (deferred, see `docs/features-status.md`): historical backtest (no licensed
> dataset yet), physical assets / real estate, full two-person filing beyond the aggregate household
> model (a spouse can be added: per-member salary, benefits, owner-based RMDs, US MFJ — with no
> automatic survivor benefit step-up and unchanged spending after a death), browser persistence (native-only),
> parallel Monte Carlo (sequential on purpose, ~0.2 s for 500 runs in the release build; ~0.8 s CLI wall incl. process start), 50-state income tax
> (flat placeholder rate), itemized deductions, pensions/annuities, budgeting, a side-by-side
> scenario comparison view.

---

## Install Blood

BloodLoss is built with Blood **0.0.25** (pre-alpha). Install it from
[anomalyco/blood](https://github.com/anomalyco/blood):

```sh
# macOS 15+ arm64 / Linux x86-64-v3 (official installer script from a release):
# see https://github.com/anomalyco/blood/releases for the install.sh and Windows install.ps1
sh install.sh                       # installs blood + its precompiled std-store into ~/.blood
export PATH="$HOME/.blood/bin:$PATH"
blood --version                     # blood 0.0.25
```

Requirements:

- **Clang 16+** to build binaries (`$BLOOD_CC` to point at one). On macOS that means Xcode
  Command Line Tools 16.3+ on macOS 15+ arm64. Linux needs x86-64-v3 (or arm64 with a release
  archive).
- **Windows 10/11 x86-64-v3** is experimental in Blood 0.x: Clang 16+, `lld-link`, MSVC C++
  Build Tools and the Windows SDK.
- `blood test` and `blood check` need no C toolchain; building native executables does.

Updating Blood later: `blood update` (managed under `~/.blood/toolchains`).

## Quick start

```sh
export PATH="$HOME/.blood/bin:$PATH"
git clone git@github.com:malalam/bloodloss.git
cd bloodloss

blood check          # typecheck every package in the workspace
blood test           # run every test
```

### Build and run the native app (macOS / Windows)

```sh
scripts/build-native.sh     # builds ./bloodloss-native (apps/native, ui.app.run)
./bloodloss-native
```

(or from `apps/native`: `blood pkg lock && blood build -o ../../bloodloss-native`).

- **Start**: the app opens with the minimal plan; **New from template → Standard** loads the demo
  plan (`demo_us`), plus *Early retirement* / *Minimal*; **Clone plan** and a session saved-plans
  list (rename / open / delete) are in the same row.
- **Look**: default palette **Red** (classic crimson), with a **5-palette switcher** (Red,
  Violet, Blue, Emerald, Amber) and Light/Dark inside the top bar's **⚙ Appearance** popover;
  theme and palette are remembered across restarts. The top bar carries the BloodLoss brand
  lockup (blood-drop mark + wordmark; the drift-forever sheen was removed so an idle window asks for no
  frames — native plays a one-shot sheen sweep then stays static, the browser mark is static),
  fixed-width tabs, a primary **Save** and a **⋯** actions menu (Save report ·
  Load plan… · Reset plan… with a confirmation); status feedback is a bottom-right toast.
- **Temporary session**: the working plan, theme, palette and an unsaved flag live in
  `~/bloodloss-session.json` (`$BLOODLOSS_SESSION` overrides the path), written **only when the
  plan or a preference actually changes** (`24e1b4b` — not on hover/tab/legend clicks) and
  restored on the next launch when there were unsaved edits ("Restored your unsaved session —
  Save to keep it as ~/bloodloss-plan.json"). A crash or force-quit never loses edits.
- **Responsiveness (`24e1b4b`, `191f728`)**: typing debounces the projection (~300 ms, mode line
  shows `· updating…`); Monte Carlo runs only on demand (**Run Monte Carlo** button); hover redraws
  only; charts on native play a one-shot grow-in reveal.
- **Files**: explicit **Save** writes the plan to `$BLOODLOSS_PLAN` or `~/bloodloss-plan.json`
  (atomic, clears the session draft); **Load** reads it back through the import-preview dialog;
  **Save report** writes a self-contained printable HTML report to `~/bloodloss-report.html`
  (`$BLOODLOSS_REPORT`).
- **Unsaved changes**: closing the window or Cmd+Q with unsaved edits shows **"You have unsaved
  changes"** with **Save and close** / **Discard and close** / **Cancel** (Escape = Cancel); a
  clean plan closes immediately.

*Status: the app builds and the UI headless tests run (`blood test packages/ui`, 69 tests);
Windows native is experimental in Blood. See [`docs/user-guide.md`](docs/user-guide.md).*

### Browser build (Wasm)

```sh
scripts/build-web.sh        # builds apps/web/surface.wasm (bloodloss.web -> wasm32, --release --opt z --lto full)
scripts/serve-web.sh        # serves apps/web at http://localhost:8080/ (port optional)
```

Same screens and engine in the browser; the plan stays in memory (Save/Load are native-only,
no desktop session/prompt, theme/palette not persisted across reloads). It ships as an installable
**PWA** (`manifest.webmanifest`, icons 192/512, `sw.js` offline shell cache — needs https or
localhost) with the Red-default shell: `theme-color` `#EF4444`, manifest/page background `#141012`.
**Browser behaviour (`191f728`, `dcc86a9`, `1dc42ef`, `46c4e18`)**: `scripts/build-web.sh` builds
with `--release --opt z --lto full` so `surface.wasm` is about **1.27 MB** (was ~2.03 MB, faster
to download/compile); charts appear instantly (no grow-in reveal; native keeps it and samples 31
points vs the browser's 17) and the brand mark is static (idle page requests no frames — idle 2 s
main-thread time 532 ms → 0.6 ms; native plays a one-shot sheen sweep, `46c4e18`); pointer moves
are coalesced to at most one hover update per animation frame (a 300-move burst sends 4 messages),
and when nothing moves the app is idle. **HiDPI text is rendered at the correct size at DPR 1,
1.5 and 2** (`1dc42ef`: vendored host JS/`ui.wgsl` match the compiler's v0.0.25 `ui` package; the
app boots once). Service-worker cache is **`bloodloss-shell-v3`** — if a browser showed the old
tiny-text page, one reload picks up the new shell (after a rebuild, hard-reload or wait for the new
worker to activate). *Status: `apps/web` (host JS, index.html, surface.blood) is on `main`.*

### Run the CLI

```sh
blood run planner.cli.main -- example > plan.json       # a realistic demo plan
blood run planner.cli.main -- validate plan.json       # validate (exit 0 ok, 1 invalid)
blood run planner.cli.main -- run plan.json            # text report: yearly table + metrics
blood run planner.cli.main -- run plan.json --json     # the Projection as JSON
blood run planner.cli.main -- run plan.json --csv      # yearly rows as CSV
blood run planner.cli.main -- export-csv plan.json rows.csv
blood run planner.cli.main -- mc plan.json --sims 500 --seed 9521   # Monte Carlo summary
```

*Status: **works** (v0.0.1): `example`, `validate`, `run [--json/--csv]`, `export-csv`, `mc
[--sims N] [--seed S] [--json]`, `version`, `help`. Full command reference, output formats and
exit codes: [`docs/agent-guide.md`](docs/agent-guide.md) §5.*

## Features at a glance

Everything listed in [`docs/features.md`](docs/features.md) (FR-001 … FR-187) is on the roadmap;
the delivery order is the slices in its §4. What the first usable release aims at:

**Plan & data** — one self-contained, schema-versioned plan document; household members from day
one (single-person flow first); typed validation with readable messages; JSON save/load;
local-first (files or browser storage, no server).

**Accumulation** — US account types (401(k)/403(b), Roth variants, traditional/Roth IRA, taxable
brokerage, HSA, cash savings) and Canadian types (RRSP, TFSA, RRIF, LIRA, LIF, FHSA,
non-registered); per-account allocation between stocks and bonds; contribution rules in priority
order (dollar amount, percent of surplus, unlimited, max-balance cap, salary linkage); employer
match (flat percent + tiered match + annual cap); statutory contribution limits with catch-ups.

**Income & spending** — income streams with frequency (one-time, yearly, quarterly, monthly,
biweekly, weekly), time points (start, retirement, life expectancy, date, age), inflation-adjusted
or fixed nominal, growth, withholding; expenses the same way; spending modes: withdrawal rate
(SWR × portfolio at retirement) or a target annual amount in today's dollars with age-based
spending steps; gross-up for taxes; shortfall and portfolio-depletion tracking.

**Retirement drawdown** — month-by-month simulation loop with annual tax settlement; US withdrawal
order (RMD → bracket-fill → Roth → taxable → HSA → pre-tax → early-access fallback); Canadian
minimum withdrawals; RMDs (SECURE 2.0 ages, IRS Uniform Lifetime Table); cost basis and realized
gains; early-withdrawal penalties.

**Taxes & benefits** — US federal brackets, standard deduction, long-term capital gains stacking,
NIIT, Social Security provisional-income taxation, capital-loss carryover, FICA, a flat state
placeholder and early-withdrawal penalties; Canada federal + provincial tax, CPP/OAS and OAS
clawback (later slice). Every table is versioned, sourced and cited in code, and every result
carries its `rules_id`.

**Return models** — fixed/deterministic, seeded stochastic (Monte Carlo) and historical backtest,
all from the same versioned provider contract; results are reproducible from
`(plan, return stream, seed)`.

**Outputs** — year-by-year tables (net worth, cash flow, taxes, returns, contributions,
withdrawals), charts, headline metrics, explainable formulas, CSV export, print report.

**UI** — native desktop screens for editing the plan and reading results; same screens in the
browser (Wasm); light/dark theme.

## Project layout

| Path | Package (namespace) | What | Today |
|---|---|---|---|
| `packages/core` | `planner.core` | Plan model (`model.blood`), JSON codec, validation (`validate.blood`), demo plans (`demo.blood`), formatting/parsing (`format.blood`), result shapes (`result.blood`, incl. `Metrics`, `MultiSummary`, `TrialStats`, `YearPercentiles`) | **works** |
| `packages/engine` | `planner.engine` | Engine 0.0.1: US + Canada, FixedAge + sticky SwrTarget trigger, multi-member households (up to 2: per-member salary until own retirement, SS/CPP/OAS stop at life expectancy, RMD/RRIF by account owner, horizon = later life expectancy), monthly loop, withdrawals and withdrawal strategies, RMD/RRIF minimums, tax reserve and settlement, Roth conversions, glide path, SS claiming, limit breaches, opt-in Medicare/ACA, fixed + stochastic providers, Philox4x32-10 RNG, `project_many` Monte Carlo summary, return scenarios, `analyze` | **Works** — 106 tests (incl. chart_data, `bench_tests.blood` hot-path budget, Canada, MC, strategies, conversions, health costs, country-dispatched penalties, two-member households); historical backtest rejected (no dataset); physical assets and multi-member not simulated |
| `packages/us` | `planner.us` | US federal rules and versioned tables (`settle`, `rmd_*`, `contribution_limit`, `early_penalty_rate`, SS claiming `benefit_cents`, IRMAA premiums, ACA premium tax credit; two-member MFJ: `TaxFacts.spouse_wages_cents`, `payroll_tax_household_cents`, `spouse_65_plus`) | **works** (56 tests) |
| `packages/ca` | `planner.ca` | Canada 2026 federal/provincial rules, age amounts, CPP/OAS, RRIF minimums, limits (`ca-2026.v1`) | **works and wired into the engine and UI** (35 tests; country/province selector, CPP/OAS fields, even-split toggle; 8 CA engine tests, 8 QA oracles) |
| `packages/ui` | `planner.ui` | Shared screens (`draw(s, v)` / `on(s, msg, cmds)`), state, PlanStore/import preview, results cards/charts (`charts.blood`: gradient marks, hover crosshair readouts, legend toggles, stacked tax bars + effective-rate line, MC fan bands)/table, Report tab, Plan management + templates, ⚙ Appearance popover (theme + 5 palettes), Add spouse + per-member cards, Owner tabs on accounts/income streams, income presets (inheritance / windfall, supportive income) | **works** — 69 headless tests; Red default palette, animated brand lockup, primary Save + ⋯ menu, toasts, macOS title-bar inset, PWA shell; Taxable income vs bracket tops card with bracket-top/deduction/marginal-rate overlay (fcb877d); P1 chart types pending |
| `packages/cli` | `planner.cli` | CLI: plan JSON in, projection/CSV/Monte Carlo out | **works** (`validate`, `run`, `example`, `export-csv`, `mc`) |
| `apps/native` | `bloodloss.app` | Native desktop entry (`ui.app.run`): Save/Load `~/bloodloss-plan.json` / `$BLOODLOSS_PLAN`, Save report `~/bloodloss-report.html` / `$BLOODLOSS_REPORT`, temporary session `~/bloodloss-session.json` / `$BLOODLOSS_SESSION`, unsaved-changes prompt on close/quit | **works** (macOS; Windows experimental in Blood) |
| `apps/web` | `bloodloss.web` | Wasm exports (`surface.blood`) + `index.html` + JS host (`js/`) + `ui.wgsl` + PWA (`manifest.webmanifest`, `sw.js`, icons) | **works** (in-memory plan; no browser persistence) |
| `scripts/` | — | `build-native.sh`, `build-web.sh`, `serve-web.sh` | **on main** |
| `fixtures/`, `packages/qa` | `planner.qa` | Independent oracle fixtures (`fixtures/<name>/{plan,expected}.json`), invariants (conservation, determinism, seeded MC repeatability, settlement convergence), oracles | **80 tests passing** — 18 plan fixtures + CA/US/SS/IRMAA/ACA oracles; verdicts in `docs/qa/feature-status.md` |
| `docs/` | — | Specifications, guides, methodology, status | see below |
| `ARCHITECTURE.md`, `DECISIONS.md` | — | Design record (architect) | current draft |

`workspace.blood` at the repository root lists the members (`packages/*`, `apps/*`).

## Documentation

| File | Read it for |
|---|---|
| [`docs/agent-guide.md`](docs/agent-guide.md) | Machine-facing guide: build, Plan JSON schema and field reference, CLI, calling the engine from Blood, determinism, common errors |
| [`docs/user-guide.md`](docs/user-guide.md) | Every screen and control of the app, flows, save/load, theme |
| [`docs/methodology.md`](docs/methodology.md) | Exactly how every number is calculated: ledger, taxes, withdrawals, RMDs, metrics, with sources |
| [`docs/features-status.md`](docs/features-status.md) | FR-001…FR-187 → where implemented → verified by → status, with QA's verdict column |
| [`docs/qa/feature-status.md`](docs/qa/feature-status.md) | QA's independent verification record (thing4): whether each requirement was verified, with evidence |
| [`docs/design-review-001.md`](docs/design-review-001.md), [`docs/design-review-002.md`](docs/design-review-002.md) | Architect's design reviews (Blood alignment; Canada/UI architecture) |
| [`docs/development.md`](docs/development.md) | Building, testing, Blood pitfalls, web build, troubleshooting |
| [`CHANGELOG.md`](CHANGELOG.md) | Release notes (v0.0.1, architect-signed) |
| [`docs/faq.md`](docs/faq.md) | Short answers |
| [`docs/features.md`](docs/features.md) | Master requirement list (FR-001…FR-187), conflicts, delivery slices |
| [`docs/use-cases.md`](docs/use-cases.md) | Personas and 20 use cases mapped to requirements |
| [`docs/working-agreement.md`](docs/working-agreement.md) | Who owns which package, git protocol, non-negotiables |
| [`ARCHITECTURE.md`](ARCHITECTURE.md), [`DECISIONS.md`](DECISIONS.md) | Design record: module boundaries, API, open decisions |
| [`docs/research/`](docs/research) | Behaviour inventories of the reference projects and the commercial benchmark |

## Status

| Area | State (see `docs/features-status.md` for the FR-by-FR view) |
|---|---|
| Plan model, JSON encode/decode, validation, demo plans/templates, formatting | **Works** — 14 tests in `packages/core` |
| US federal 2026 tax rules (brackets, standard deduction + age 65+, LTCG stacking, NIIT, Social Security taxation + claim-age benefit formulas, capital losses, FICA, flat state placeholder, RMDs, contribution limits, early penalties, IRMAA premiums, ACA credit) | **Works** — 56 tests in `packages/us` |
| Projection engine 0.0.1 — US + Canada, tax reserve pays the year's tax first, FixedAge + sticky SwrTarget trigger, withdrawal strategies, RMDs/RRIF minimums, Roth conversions, glide path, SS claiming, limit breaches, opt-in Medicare/IRMAA + ACA credit, return scenarios, Roth employer sub-account, contribution end age, savings/withdrawal rates, fixed/stochastic/Monte Carlo, Philox RNG, settlement notes, metrics | **Works** — 91 engine tests; physical assets, withdrawal-start-age enforcement and multi-member households not implemented |
| CLI (`validate`, `run [--json/--csv]`, `example`, `export-csv`, `mc`) | **Works** — `packages/cli` tests; `mc` prints the Monte Carlo summary or `--json` |
| UI: screens, native app, browser build | **Works** (69 headless tests) — Red default palette + 5-palette switcher (Red/Violet/Blue/Emerald/Amber), macOS title-bar inset, temporary session autosave + "You have unsaved changes" Save/Discard/Cancel prompt, Fixed / Stochastic / Monte Carlo modes, MC cards + fan chart + bands table, all-trial table + drill-down, tax settlement notes, explain dialogs on key figures, Results chrome + Report tab + Save report HTML, Plan check + warning callouts, templates, clone, session saved-plans, import preview, atomic save; native via `scripts/build-native.sh`, web via `scripts/build-web.sh` |
| QA fixtures + invariants | **91 tests** — 18 plan fixtures + rule-only US / Canada / SS / IRMAA / ACA oracles + invariants (`docs/qa/feature-status.md`; QA status doc at `fc92fec` (HiDPI/double-boot fix verified at DPR 1/2; 408 passed, ui 69; wasm 1,275,346 B): 35 ✅ verified / 62 ◐ partial / 2 ⏸ deferred / 21 ⬜ not started, 0 ✖; 356 workspace tests pass at `9dadb62`) |
| Monte Carlo (`project_many`, CLI `mc`, UI Monte Carlo mode) | **Works** — engine summary + per-trial `TrialStats`, CLI `mc` text/JSON, UI cards + P10–P90 fan chart + yearly bands table (on demand "Run Monte Carlo"); 500 runs ≈ 1 s; sequential (no worker pool); fixed vol/correlation constants |
| Canadian rules (`planner.ca`, `ca-2026.v1`) | **Works in `planner.ca`, the engine and the UI** — CA facts/settle, FR-072 order, RRIF/RRSP minimums, CPP/OAS + clawback, age credits, limits, even-split couple; `rules_id` `ca-2026.v1`; UI country/province selector, CPP/OAS member fields, income-split toggle |
| Historical backtest | **Rejected visibly** — empty projection with `rules_id` `unsupported-simulation-mode` (no licensed dataset yet) |
| `blood check` / `blood test` (`9a11e`) | `blood check` ok; `blood test`: 408 picked, **408 passed, 0 failed, 0 skipped**; engine version 0.0.1 |

## Known limitations

- **Not a finished product.** Expect changes; `docs/features-status.md` says exactly what works
  and what is verified. The M0 engine handles US fixed-return projections only.
- **Engine scope (0.0.1)**: US and Canada; fixed, single stochastic and Monte Carlo; FixedAge
  and sticky SwrTarget triggers; historical backtests are rejected visibly (no licensed
  dataset); physical assets are not simulated; debts capitalise monthly interest for both simple
  and compound types; `withdrawal_start_age` is not enforced; only the first household member is
  simulated (plus the Canada even-split couple mode and US MFJ brackets); Roth 401(k) employer
  money without `employer_contributions_roth` goes to a synthetic pre-tax sub-account; employer
  match tiers are percent points (6.0 = 6%); stochastic volatility/correlation are fixed
  constants (stock 0.17, bond 0.06, inflation 0.015; corr +0.10/−0.10/+0.20).
- **US federal + Canada 2026** in the engine, CLI and UI (US state tax is a flat placeholder
  rate — 50-state tables are deferred; Canada: basic personal and age credits, no CPP/EI
  credits, dividend tax credit or pension splitting). Medicare/IRMAA and the ACA premium tax
  credit are opt-in toggles; itemized deductions and further credits are later slices (see
  `docs/features.md`).
- **Single member** in the first usable release — the plan schema has a member list, but couple
  tax workflows come later (`DECISIONS.md` D-003).
- **Pre-alpha toolchain.** Blood 0.0.25 has no backwards-compatibility promises and its
  crypto/TLS packages are unaudited; BloodLoss uses neither.
- **Windows** native builds are experimental in Blood; expect rough edges.
- **No market data** is bundled: historical datasets must be separately licensed, attributed and
  checksummed before they ship (D-007).
- **Browser**: installable PWA with an offline app shell (FR-165, `3968e1d`), but **persistence is desktop-only in this build (M0 exception)**: the native app saves one JSON file
  atomically (`$BLOODLOSS_PLAN` or `~/bloodloss-plan.json`) with schema checks and an import
  preview; the browser build keeps the plan in memory for the session only (no localStorage /
  IndexedDB / autosave). `DECISIONS.md` D-008 (amended `18f7baf`) records native PlanStore in M0
  with browser persistence deferred, and that FR-150 / UC-15 / UC-16 acceptance statements still
  need reconciling (either state the browser deferral or add a browser PlanStore before claiming
  the cross-platform requirement done); FR-150 is not marked complete.
- **Not tax advice.**

## Contributing

Read [`docs/working-agreement.md`](docs/working-agreement.md) first (package ownership, git
protocol, non-negotiables) and [`docs/development.md`](docs/development.md) for the toolchain.
Commits go to `main` with an area prefix: `[core]`, `[engine]`, `[us]`, `[ca]`, `[ui]`, `[web]`,
`[cli]`, `[qa]`, `[docs]`, `[design]`. Never copy code, tests, tables, CSV data or wording from
the reference projects — tax numbers come from authoritative published sources and are cited in
the code.

## Disclaimer

BloodLoss produces projections from the assumptions you enter and from published tax rules that
may change. It is an educational planning tool, **not financial, tax or legal advice**. Verify
figures against the current IRS/CRA publications and consult a qualified professional before
making decisions.

## Licence

AGPL-3.0 — see [`LICENSE`](LICENSE).
