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

> **Status: early development (pre-alpha).** The data model, validation and formatting in
> `planner.core` work and are tested. The projection engine, the US/Canada tax rules, the UI and
> the CLI are interfaces and stubs that the team is filling in. See
> [Status](#status) and `docs/features-status.md` for exactly what works today.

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
blood build -o bloodloss    # builds apps/native -> ./bloodloss
./bloodloss
```

*Status: `apps/native` does not exist yet — `blood build` fails until the UI owner lands it
(see `docs/features-status.md`).*

### Browser build (Wasm)

```sh
scripts/build-web.sh        # builds apps/web/dist/surface.wasm + page assets
scripts/serve-web.sh        # serves apps/web/dist on http://localhost:8080
```

*Status: planned (`apps/web`, `scripts/`); not in the repository yet.*

### Run the CLI

```sh
blood run planner.cli.main -- <command> [options] < plan.json
```

*Status: `packages/cli` is an interface stub; command reference is in
[`docs/agent-guide.md`](docs/agent-guide.md) and is updated as the CLI owner lands each command.*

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
| `packages/core` | `planner.core` | Plan model (`model.blood`), JSON codec, validation (`validate.blood`), demo plans (`demo.blood`), formatting/parsing (`format.blood`), result shapes (`result.blood`) | **works** |
| `packages/engine` | `planner.engine` | Projection engine: monthly loop, withdrawals, RMDs, settlement, return providers, analysis | stub (`project_fixed` returns an empty projection) |
| `packages/us` | `planner.us` | US federal rules and versioned tables (`settle`, `rmd_start_age`, `rmd_divisor`, `contribution_limit`, `early_penalty_rate`) | contract + stubs |
| `packages/ca` | `planner.ca` | Canada federal/provincial rules, CPP/OAS | placeholder |
| `packages/ui` | `planner.ui` | Shared screens (`draw(s, v)` / `on(s, msg, cmds)`) | planned |
| `packages/cli` | `planner.cli` | CLI: plan JSON in, projection/CSV out | planned |
| `apps/native` | `bloodloss.app` | Native desktop entry (`ui.app.run`) | planned |
| `apps/web` | `bloodloss.web` | Wasm exports + `index.html` + host JS | planned |
| `fixtures/`, `tests` | — | Independent oracle fixtures, invariants, parity checks | planned |
| `docs/` | — | Specifications, guides, methodology, status | see below |
| `ARCHITECTURE.md`, `DECISIONS.md` | — | Design record (architect) | current draft |

`workspace.blood` at the repository root lists the members (`packages/*`, `apps/*`).

## Documentation

| File | Read it for |
|---|---|
| [`docs/agent-guide.md`](docs/agent-guide.md) | Machine-facing guide: build, Plan JSON schema and field reference, CLI, calling the engine from Blood, determinism, common errors |
| [`docs/user-guide.md`](docs/user-guide.md) | Every screen and control of the app, flows, save/load, theme |
| [`docs/methodology.md`](docs/methodology.md) | Exactly how every number is calculated: ledger, taxes, withdrawals, RMDs, metrics, with sources |
| [`docs/features-status.md`](docs/features-status.md) | FR-001…FR-187 → where implemented → verified by → status |
| [`docs/development.md`](docs/development.md) | Building, testing, Blood pitfalls, web build, troubleshooting |
| [`docs/faq.md`](docs/faq.md) | Short answers |
| [`docs/features.md`](docs/features.md) | Master requirement list (FR-001…FR-187), conflicts, delivery slices |
| [`docs/use-cases.md`](docs/use-cases.md) | Personas and 20 use cases mapped to requirements |
| [`docs/working-agreement.md`](docs/working-agreement.md) | Who owns which package, git protocol, non-negotiables |
| [`ARCHITECTURE.md`](ARCHITECTURE.md), [`DECISIONS.md`](DECISIONS.md) | Design record: module boundaries, API, open decisions |
| [`docs/research/`](docs/research) | Behaviour inventories of the reference projects and the commercial benchmark |

## Status

| Area | State (see `docs/features-status.md` for the FR-by-FR view) |
|---|---|
| Plan model, JSON encode/decode, validation, demo plans, formatting | **Works** — 7 tests in `packages/core` |
| Projection engine | **Stub** — `planner.engine.project_fixed(plan)` returns an empty `Projection` |
| US tax rules | **Contract only** — `settle`, `rmd_divisor`, `contribution_limit`, `early_penalty_rate` return zeroes/placeholders |
| Canadian rules | **Empty package** |
| Monte Carlo / historical providers | **Not started** |
| UI (native + web), CLI, fixtures | **Not in the repository yet** |

## Known limitations

- **Not a finished product.** Today the repository is the plan model plus interface stubs; do not
  rely on any projection from this code until `docs/features-status.md` marks it verified.
- **US federal only** at first: state taxes are a flat placeholder rate in v1; ACA, IRMAA,
  itemized deductions and benefit taxation beyond the documented rules are later slices (see
  `docs/features.md`). Canada is a later slice.
- **Single member** in the first usable release — the plan schema has a member list, but couple
  tax workflows come later (`DECISIONS.md` D-003).
- **Pre-alpha toolchain.** Blood 0.0.25 has no backwards-compatibility promises and its
  crypto/TLS packages are unaudited; BloodLoss uses neither.
- **Windows** native builds are experimental in Blood; expect rough edges.
- **No market data** is bundled: historical datasets must be separately licensed, attributed and
  checksummed before they ship (D-007).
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
