# Changelog

> **Release note (architect sign-off, v0.0.1):** BloodLoss v0.0.1 is a local-first retirement planner
> written in Blood, with a deterministic monthly projection engine and annual tax settlement, US
> federal and Canadian federal/provincial estimates, seeded stochastic/Monte Carlo analysis, a shared
> native and browser/Wasm UI, CLI, chart/table drill-down and printable report. Native plans save
> locally; the browser is in-memory only by decision. All 373 workspace tests pass (at commit `92579ef`; counts move as the chart wave lands). Estimates are
> educational, not tax/legal/investment advice. Full multi-member couple planning, historical
> backtests pending licensed data, 50-state taxes, advanced pension/health/budgeting features, true
> scenario comparison and parallel Monte Carlo are deferred.

## v0.0.1 — first complete P1 build (2026-12-27)

BloodLoss is a local-first retirement planner written entirely in [Blood](https://github.com/anomalyco/blood):
one pure deterministic engine (US + Canada), a native desktop app (macOS; Windows experimental in Blood),
a browser build (Wasm, installable PWA) and a CLI. 352 tests pass; QA's independent verification record
(`docs/qa/feature-status.md`) shows 33 requirements verified, 64 partial (implemented, headless/limited
evidence), 2 deferred by decision, 21 not started (all P2/P3), 0 failing.

### Engine (`planner.engine` 0.0.1)
- Monthly ledger with annual tax settlement; tax reserve pays the year's tax first; iterative settlement
  (≤10 passes, $1 tolerance) with per-year notes; deterministic from `(plan, returns, seed)`.
- Fixed-age and sticky SWR-target retirement triggers; Fixed, seedable Stochastic and Monte Carlo
  (`project_many`, Philox4x32-10, 500 runs ≈ 0.8 s, deterministic per seed); return scenarios
  (Conservative/Expected/Optimistic, view-only).
- US: tax-aware withdrawal order with 12% bracket fill, pre-59½ order, RMDs (SECURE 2.0, Uniform Lifetime
  Table), cost-basis pro-rata gains, early-withdrawal penalties, Roth conversions (fixed or fill-bracket),
  glide path, US Social Security claim-age benefit (retired worker / spouse / survivor helpers),
  contribution-limit breaches, age-65+ standard deduction, opt-in Medicare/IRMAA premiums and ACA
  premium tax credit.
- Canada: federal + 13 provincial/territorial tables, age amounts, 50% inclusion, CPP/OAS with deferral,
  the 10% OAS bump at 75 and clawback (prior-year income), RRIF/LIRA/LIF/RRSP/FHSA minimums, TFSA,
  even-split couple via `income_splitting`.
- Contribution waterfall (dollar / % of surplus / unlimited, max-balance cap, income link, employer flat
  + tiered match + cap, Roth employer sub-account, contribution end age, per-account salary override).

### Apps
- `packages/ui` (52 headless tests): Plan (9 sections), Results (cards, explain dialogs, scenario switch,
  charts, Monte Carlo fan/bands/trial drill-down, year table), Methodology, Help, Report tab (print-friendly;
  Save report writes a self-contained HTML file), templates/clone/session saved plans, import preview,
  validation + warnings (prep checklist, run-out suggestions, contribution limits).
- `apps/native`: macOS window (violet palette, macOS title-bar safe inset), Save/Load `~/bloodloss-plan.json`,
  Save report `~/bloodloss-report.html`. Windows target is experimental in Blood.
- `apps/web`: the same screens as Wasm; PWA manifest + service worker shell; no browser persistence
  (native-only by decision).

### CLI (`planner.cli`)
`example`, `validate`, `run [--json|--csv] [--scenario NAME]`, `export-csv [--scenario NAME]`, `mc
[--sims N] [--seed S] [--json]`, `version`, `help`. Country-aware CSV headers (US: AGI / State Tax;
CA: Net Income / Provincial Tax) and scenario stamps in text and CSV metadata.

### Deferred to V2 (recorded in `DECISIONS.md`)
Full two-member household filing and survivor planning; historical backtest (needs a licensed monthly
dataset); physical assets / real-estate lifecycle and §121; 50-state income tax; itemized deductions;
pensions/annuities breadth; budgeting categories; true side-by-side scenario compare; parallel Monte
Carlo (sequential by decision); browser persistence; formal screen-reader pass.

### Verified limitations
Headless-only checks: native title-bar placement, offline service-worker activation, interactive print
output and screen-reader behaviour could not be exercised in this environment.
