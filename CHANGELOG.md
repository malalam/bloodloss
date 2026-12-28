# Changelog

> **Release note (architect sign-off, v0.0.1):** BloodLoss v0.0.1 is a local-first retirement planner
> written in Blood, with a deterministic monthly projection engine and annual tax settlement, US
> federal and Canadian federal/provincial estimates, seeded stochastic/Monte Carlo analysis, a shared
> native and browser/Wasm UI, CLI, chart/table drill-down and printable report. Native plans save
> locally; the browser is in-memory only by decision. All 408 workspace tests pass (at commit `9a11e`). Estimates are
> educational, not tax/legal/investment advice. Full multi-member couple planning, historical
> backtests pending licensed data, 50-state taxes, advanced pension/health/budgeting features, true
> scenario comparison and parallel Monte Carlo are deferred.

## v0.0.1 — first complete P1 build (2026-12-27)

BloodLoss is a local-first retirement planner written entirely in [Blood](https://github.com/anomalyco/blood):
one pure deterministic engine (US + Canada), a native desktop app (macOS; Windows experimental in Blood),
a browser build (Wasm, installable PWA) and a CLI. 408 tests pass (core 15, engine 106, us 56, ca 35, qa 91, cli 36, ui 69); QA's independent verification record
(`docs/qa/feature-status.md`) shows 35 requirements verified, 62 partial (implemented, headless/limited
evidence), 2 deferred by decision, 21 not started (all P2/P3), 0 failing.

### Engine (`planner.engine` 0.0.1)
- Monthly ledger with annual tax settlement; tax reserve pays the year's tax first; iterative settlement
  (≤10 passes, $1 tolerance) with per-year notes; deterministic from `(plan, returns, seed)`.
- Fixed-age and sticky SWR-target retirement triggers; Fixed, seedable Stochastic and Monte Carlo
  (`project_many`, Philox4x32-10, 500 runs ≈ 0.2 s release build / ~0.8 s CLI wall incl. process start, deterministic per seed); return scenarios **Pessimistic / Average** only (Pessimistic = returns −2 pts, Average = plan assumptions, the optimistic/best case shown; view-only); bracket-fill secant solver with exact bisection finish (cent-identical; project_fixed demo 1.07→0.35 ms, MC 500 0.46→0.21 s, chart_data 0.028→0.019 ms; perf guard test `bench_tests.blood`).
- US: tax-aware withdrawal order with 12% bracket fill, pre-59½ order, RMDs (SECURE 2.0, Uniform Lifetime
  Table), cost-basis pro-rata gains, early-withdrawal penalties, Roth conversions (fixed or fill-bracket),
  glide path, US Social Security claim-age benefit (retired worker / spouse / survivor helpers),
  contribution-limit breaches, age-65+ standard deduction, opt-in Medicare/IRMAA premiums and ACA
  premium tax credit.
- Canada: federal + 13 provincial/territorial tables, age amounts, 50% inclusion, CPP/OAS with deferral,
  the 10% OAS bump at 75 and clawback (prior-year income), RRIF/LIRA/LIF/RRSP/FHSA minimums, TFSA,
  even-split couple via `income_splitting`.
- Chart-ready series (`planner.engine.chart_data` -> `ChartData`): net worth by account/category
  (incl. real net worth), income and spending components, contributions, growth, withdrawals, taxes
  total/components/cumulative, taxable/ordinary taxable income, AGI, effective and marginal rates,
  savings/withdrawal rates, returns, inflation, real CAGR, plus bracket overlay series (`bracket_tops`
  from the ladder tables, `deduction_allowance`); ladder/threshold APIs `bracket_ladder`,
  `irmaa_tiers`, `ss_provisional_thresholds`, `marginal_rate_at` (`planner.us` / `planner.ca`).
- Contribution waterfall (dollar / % of surplus / unlimited, max-balance cap, income link, employer flat
  + tiered match + cap, Roth employer sub-account, contribution end age, per-account salary override).

### Household (`b590ae9`, `af9344d`, `72da1f6`)
- **Two-member households**: `members[0]` primary + `members[1]` spouse/partner (validation rejects >2).
  Per-member salary until each member's own retirement age (the spouse keeps working and contributing after
  the primary retires), per-member US Social Security and Canada CPP/OAS with claim-age adjustments, each
  stopping at that member's life expectancy; simulation horizon = the later life expectancy; RMD / RRIF
  minimums use the account owner's age; `IncomeStream.owner` / `Account.owner` (0 primary, 1 spouse).
- **US joint taxes**: `TaxFacts.spouse_wages_cents` (MFJ only; ignored for Single/HOH), combined income for
  brackets/deduction/credits, `spouse_65_plus` in the age-65+ standard-deduction add-on, `pre_tax_deferrals_cents`
  as household total; payroll via `payroll_tax_household_cents` — 6.2% Social Security wage base per person,
  1.45% Medicare on all wages, 0.9% Additional Medicare on combined wages over the filing-status threshold.
- **Simplifications (documented)**: no automatic survivor benefit step-up (the survivor keeps only their own
  benefit — add streams to model more), retirement spending unchanged after a death, filing status unchanged,
  no dual-entitlement offset.
- **Income presets**: *Add inheritance / windfall* (one-time tax-free at Age 65, $50k, inflation-adjusted) and
  *Add supportive income* (yearly tax-free from Start, $12k/yr, inflation-adjusted); spouse salary reported as
  chart income part `income:salary_spouse`.
- **UI**: *Add spouse* (Member 1 — primary / Spouse / Partner cards with every per-member field incl. US SS and
  CA CPP/OAS; CA province household-level on Member 1; *Remove spouse*), *Owner* tabs (Member 1 | Spouse) on
  accounts and income streams when two members exist.

### Apps
- `packages/ui` (69 headless tests): red-default look with 5 palettes and a ⚙ Appearance popover
  (theme + palette), animated BloodLoss brand lockup, primary Save + ⋯ actions menu (Save report · Load
  plan… · Reset plan… with confirm), bottom-right toasts, Plan (9 sections; split layout ≥1080 pt),
  Results (cards, explain dialogs, two-tab scenario switch Pessimistic/Average default Average, year table, **upgraded charts** — gradient
  area/bar marks, smooth curves, hover crosshair with nearest-year caption readout, clickable legend
  chips, stacked 7-component tax bars + effective-rate line, Monte Carlo fan with P10–P90 / P25–P75
  bands, P50 glow and mean line, *Taxable income vs bracket tops* card with bracket-top overlay lines,
  a Real (today's $) nominal/real toggle and a Marginal rate (step) line), Monte Carlo cards/bands table/trial drill-down, Methodology, Help,
  Report tab (print-friendly; Save report writes a self-contained HTML file), templates/clone/session
  saved plans, import preview, validation + warnings (prep checklist, run-out suggestions,
  contribution limits).
- Charts (`6a3ec18` + `fcb877d` + `2f9d8d7`, `packages/ui/charts.blood` + `draw_results.blood`), all
  `ChartData`-driven: portfolio (gradient area + account lines with glow total, legend = every net-worth
  account up to 6, `Real (today's $)` nominal/real switch, hover year·age·total·accounts), income vs
  spending (paired gradient bars + green/red net band), taxes (stacked from `tax_components` with per-id
  colours, effective-rate line + `Marginal rate (step)` line, hover total/federal/capital gains/effective
  rate), **Taxable income vs bracket tops** (ordinary taxable income area/line against toggleable
  `bracket_tops` threshold lines, US federal / CA federal ladder, hover year·age·ordinary taxable
  income·deduction allowance·marginal rate·next bracket top), MC fan (P10–P90 + P25–P75 bands, P50 glow,
  mean line) with a phase-share strip under the bands (Accumulation / Retirement / Bankrupt);
  deduction-allowance line + `Bracket tops` master toggle on the bracket card; effective + marginal
  rate maxima in the taxes ticks row; one-shot grow-in reveal (snaps under reduced motion); smooth
  curves, gridlines, compact ticks, hover crosshair with nearest-year caption, clickable legend chips
  (session-only). Not built: the P1 chart types (time-range selector,
  returns/contributions/withdrawals charts with RMD marker, phase distribution, donut, NIIT/SS
  reference lines).
- Snappiness (`24e1b4b`): typed edits **debounce** the projection (~300 ms, coalesced; mode note shows
  `· updating…`); **Monte Carlo runs only on demand** ("Run Monte Carlo" button, idle card before the first
  run, stale note keeping the last run visible); the native session file is written **only when the plan or
  a preference actually changes** (hover, tabs, dialogs, debounced recompute and MC runs don't write it).
- `apps/native`: macOS window (red-default palette, macOS title-bar safe inset), Save/Load
  `~/bloodloss-plan.json` (atomic) with temporary session file and unsaved-changes prompt, Save report
  `~/bloodloss-report.html`. Windows target is experimental in Blood.
- `apps/web`: the same screens as Wasm; PWA manifest + service worker shell; no browser persistence
  (native-only by decision). `scripts/build-web.sh` builds `--release --opt z --lto full`
  (`surface.wasm` ~1.27 MB, was ~2.03 MB; `191f728`); charts appear instantly (no grow-in reveal;
  native keeps it), the brand mark is static (idle 2 s main-thread time 532 ms → 0.6 ms), pointer
  moves are coalesced to ≤ 1 hover update per animation frame (300-move burst → 4 sends) and the
  page is idle (no frames) when nothing moves; charts sample 17 points in the browser (native 31);
  service-worker cache `bloodloss-shell-v2` (`dcc86a9`), then **`bloodloss-shell-v3`** (`1dc42ef`).
  **HiDPI fix (`1dc42ef`)**: vendored host JS/`ui.wgsl` matched to the compiler's v0.0.25 `ui`
  package — text renders at the correct size at DPR 1, 1.5 and 2 (was 1/4 size), the app boots once
  (no duplicate surface/inputs), glyph clip slack; one reload picks up the v3 shell if a browser
  showed the old tiny-text page. Native polish (`46c4e18`): one-shot brand sheen sweep (`BrandTick`)
  then static, native curve sampling 31 points, income-vs-spending net band no longer bridges a
  sign flip, shorter member benefit labels ("Social Security at FRA $/yr" / "CPP $/yr at 65" with
  `0 = none` hints; Claim age and Benefit type on separate rows, `1dc42ef`). Help text updated to
  the current start flow (`d6d4dd4`: starts with the Minimal plan; templates row; ⋯ menu).
- Demo media (`32888c8`): `docs/media/demo.mp4`, `screenshot.png`, `screenshot-light.png` (README
  embeds them; built with `tools/capture` + Bloodshot).

### CLI (`planner.cli`)
`example`, `validate`, `run [--json|--csv] [--scenario pessimistic|average]`, `export-csv [--scenario pessimistic|average]` (aliases conservative/expected; no upward scenario; `optimistic` rejected exit 2), `mc
[--sims N] [--seed S] [--json]`, `version`, `help`. Country-aware CSV headers (US: AGI / State Tax;
CA: Net Income / Provincial Tax) and scenario stamps (Pessimistic / Average) in text and CSV metadata.

### Deferred to V2 (recorded in `DECISIONS.md`)
Full two-member household filing and survivor planning; historical backtest (needs a licensed monthly
dataset); physical assets / real-estate lifecycle and §121; 50-state income tax; itemized deductions;
pensions/annuities breadth; budgeting categories; true side-by-side scenario compare; parallel Monte
Carlo (sequential by decision); browser persistence; formal screen-reader pass.

### Verified limitations
Headless-only checks: native title-bar placement, offline service-worker activation, interactive print
output and screen-reader behaviour could not be exercised in this environment.
Chart scope at v0.0.1: P0 core charts are verified, including the bracket-top overlay card, the
marginal-rate step line and the Real (today's $) switch (fcb877d); P1 chart types (time-range selector,
returns/contributions/withdrawals charts with RMD marker, phase distribution, donut, NIIT/SS reference lines)
are not yet built.
