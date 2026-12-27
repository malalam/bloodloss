# Design review 001 — Blood architecture and M0/M1 contracts

Date: 2026-12-27
Reviewed snapshot: 84be0d8 / 18f7baf (Blood 0.0.25)
Scope: compare current contracts and implementation against docs/features.md §2/§4 and docs/use-cases.md. Design review only; package changes belong to their owners.

## Executive summary

- The Blood package direction is appropriate: core → country rules → engine → UI/CLI adapters. Keep direct runtime dispatch on Plan.country and SimulationMode in planner.engine; do not model pure tax law as a service/layer.
- M0's monthly US fixed-return engine, US federal tax, RMD/convergence, basis-aware withdrawals and shared UI/native/web shells are implemented. The current reviewed workspace passes blood check and blood test (186/186).
- M1 now includes Philox4x32-10 RNG v1, stochastic single-path, project_many, per-trial metrics and percentile trial IDs. Historical backtest is still correctly blocked until D-007 supplies a licensed dataset.
- Remaining architecture work: browser persistence is explicitly deferred in the current M0 UI scope but FR-150/UC-15/UC-16 need that exception reflected; planner.reporting remains a proposal; single-run settlement diagnostics are not surfaced in planner.ui; M1 percentile trial IDs are not yet used for UI drilldown; no worker/progress/cancel; single stochastic run provenance is not in RunContext; Canada rules exist but engine rejects CA until M4.

## 1. Layout and runtime dispatch

Committed packages now include planner.core, planner.us, planner.ca, planner.engine, planner.ui and planner.cli, plus apps/native and apps/web. Keep the current ownership boundaries:

- planner.core owns the Plan schema, validation, serialization/value types and result DTOs; no engine/tax/UI/host dependency.
- planner.us and planner.ca own their jurisdiction-specific facts/tables/functions and cite authoritative rule years.
- planner.engine owns the monthly state transition, returns, withdrawal policy, tax convergence and analysis.
- planner.ui owns form state and draws; native/web packages are thin Blood host wrappers; CLI owns file/stdin/stdout.
- Keep an optional pure planner.reporting layer for typed table/chart/explanation projections if UI view code starts duplicating aggregation. It is not in the current package tree.

**Tax dispatch:** use an explicit exhaustive match on the runtime Country enum in the engine, invoking planner.us or planner.ca pure functions and normalizing outputs to planner.core result types. This is a better fit than a service/layer: Blood traits are static/compile-time, while layers are for substitutable capabilities/effects such as native filesystem vs browser-local store vs test memory. M0/M1 currently rejects Country.Ca before any US calculation; Canada rules package data may exist, but routing/integration remains M4.

**Simulation dispatch:** current planner.ui State.recompute routes FixedReturns → project_fixed, StochasticReturns → project_stochastic(seed, trial 0), MonteCarloStochastic → project_many, and displays a blocked message for historical modes/CA. project_fixed is fixed-only. This now avoids the earlier risk of silently displaying fixed output for a selected MC mode.

## 2. Plan and result contract

The existing planner.core.Plan is a solid single document: schema version, country/start date, members, accounts/bases, incomes, expenses, debts, assets, contributions, market/tax/spending and simulation settings. Core results remain annual and portable; month state stays private in engine.

Items to keep visible:

1. Member has no stable ID and account/income ownership uses array indexes. Reordering members can change identity; add stable IDs or freeze order as a validated invariant before spouse support.
2. TimePoint retirement/life-expectancy references members[0]. Fine for single-member M0, but not a full couple model; keep D-003/UC-10 honest.
3. AccountYear.account is u32 while Plan.Account.id is str. Prefer stable account IDs or a result-local ID map before persisted outputs become entrenched.
4. Projection holds rows/context; planner.engine.analyze(plan, projection) returns Metrics separately. UI now uses analyze, so there is one metric implementation; a result wrapper could make pairing harder to mismatch but is not a current correctness blocker.
5. YearRow has annual aggregates, inflation index, rates, per-account growth/withdrawals/gains, tax totals and shortfall. Add typed stream/category breakdowns only as needed for P0/P1 tables/charts.
6. RunContext still does not identify provider/mode/seed/RNG version for a single stochastic path. MultiSummary records seed, rng_version and provider; single stochastic exports should also record run provenance (or a result wrapper should).
7. DetailedProjection/SettlementNote reports tax settlement passes/residual, and MultiSummary aggregates residual runs, but planner.ui stores only Projection/Metrics/MultiSummary; the ordinary fixed/single-stochastic UI does not currently request or display DetailedProjection settlement notes. FR-101 requires users to see a residual warning when convergence cannot fund the tax.
8. Browser result tables/charts derive from YearRows. A reporting package is an architectural option for consistent typed views and explanations; keep financial metric calculations in engine.analyze/core rather than screen components.

## 3. M0 engine/tax behavior

- Monthly order follows FR-070: calendar advance/open-year snapshot; retirement transition; first-month RMD; market return/yield and inflation; income; expenses; debts; surplus/contribution or withdrawals; year-end settlement and row capture.
- RMD table/start ages, basis-aware account withdrawals, qualified dividend assumption, federal tax and payroll routines have cited rule sources. M0 is still single-member US; state flat estimate/FICA breadth and HSA penalty wording need to match product scope explicitly.
- Annual tax settlement now holds positive post-spending/post-contribution cash in a current-year uninvested tax reserve. At year end the reserve pays tax first; only the gap is withdrawn from the portfolio, with retries to the documented tolerance/pass limit. project_fixed_detailed returns SettlementNote {year, passes, residual_cents}; carryover is a snapshot input during retries and only converged output carries forward. The ordinary planner.ui path still stores Projection/Metrics rather than DetailedProjection, so the tax-residual warning is not yet surfaced in the single-run UI.
- Withdrawal order resolution: Cash/Savings is the first part of the FR-071 taxable step, after Roth and before taxable brokerage; its cost basis equals its balance, so no gain/penalty. Early-access order uses cash first. This implementation choice is documented in engine code; methodology/UI should echo it.
- Stock yield is treated as qualified dividends; bond/cash yield as taxable interest. MarketAssumptions has one stock_yield, so no user-controlled qualified/nonqualified split exists yet. The “all stock yield is qualified” assumption must be stated rather than implying a split.
- Annual-exact monthly_slice now distributes annual cents without accumulated rounding drift; this resolved the earlier QA cents-oracle failures.
- Engine has explicit rejection for unsupported country, historical mode and short rate paths. UI shows a blocked message for CA/history; rejection tags must stay visible and must not be mistaken for a zero-balance successful projection.
- Physical assets are not simulated yet. Debt `Simple` and `Compound` both accrue monthly on the declining balance; SE income tax and Roth employer subaccounts are documented simplifications.

## 4. M1 stochastic and historical analysis

- RNG: Philox4x32-10 RNG_VERSION 1 is implemented in pure Blood arithmetic. Counter=(trial, calendar-year index, domain, block), key=64-bit seed. Raw vectors are exact; Box-Muller/lognormal transformed floats use documented tolerance. Single trial, project_many and TrialStats preserve deterministic trial identity.
- MultiSummary exposes run denominator, success definition, annual bands, aggregate taxes/withdrawals/spending and representative final percentiles with their trial indexes. UI currently displays probability/cards/fan chart/year bands, but does not yet sort TrialStats or drill a selected percentile/trial back into its exact projection (FR-134). Re-run project_stochastic(plan, seed, trial) for a selected path once the UI passes the trial ID.
- project_many is sequential (no worker-pool progress/cancellation yet), so FR-125/184 remain partial. Keep parallel scheduling outside the pure path identity.
- Historical modes are explicitly rejected until the data rights gate in D-007 is resolved. No reference CSV is acceptable as a substitute. When selected, the dataset must provide monthly stock/bond/cash returns and yields plus inflation, source/license/checksum and a simulated-to-historical month/year mapping.

## 5. Storage, UI and D-008 scope

- planner.ui now starts from core.minimal_plan, uses core.validate, engine.analyze and explicit mode dispatch. “Load demo” remains optional; this aligns with UC-01. Headless ui.Scene tests exercise screens and state.
- Native has a PlanStore adapter with atomic JSON write/read, schema version handling and a staged import preview. The web build keeps the plan in memory only; it has no durable browser persistence. This is the current scope reported by the UI owner, but it does not satisfy the unqualified “local persistence” wording in FR-150 and parts of UC-15/UC-16. Decide explicitly: (A) amend the feature/use-case acceptance to native persistence plus web in-memory/import-export for M0, or (B) add browser-local persistence before claiming those requirements done. Privacy/no server is true either way; persistence across reloads is not.
- Import checks size/schema and previews; ensure core validation and country/account compatibility are part of the committed import path. Native filesystem APIs stay in the app adapter; no IO reaches engine/core.
- The user guide/features-status should be synced with the latest UI mode work: fixed, stochastic and MC are now exposed in the UI; historical/CA are blocked. Existing docs that still say MC is engine-only or UI fixed-only are stale.

## 6. Open scope decisions

1. Browser persistence: reconcile D-008/current UI-owner scope with FR-150/UC-15/UC-16; do not mark M0 web persistence complete while it is memory-only.
2. FICA: FR-033 calls basic FICA P0 but §4 places it in M1; current US tax function includes payroll/additional Medicare. Owner must decide the M0 claim/disclaimer and sync it to docs.
3. Penalties: FR-078's “10%” M0 shorthand omits HSA's distinct 20% pre-65 rule; UI/methodology should state which account penalties are covered.
4. Canada: planner.ca tables/rules exist, but engine still rejects CA until the M4 integration; do not present this as a working CA planner yet.
5. Stable member/account IDs, nonconvergence display in ordinary results, MC trial drilldown, parallel progress/cancel and historical licensed data remain follow-up work.

## Verification

On 84be0d8 / 18f7baf, blood check and blood test pass (190/190, no failures or skips). Re-run both after subsequent engine/UI commits. The review does not modify or weaken QA fixtures.
