# Design review 001 — Blood architecture and M0/M1 contracts

Date: 2026-12-27
Reviewed snapshot: a63aad0 (Blood 0.0.25)
Scope: compare current contracts and implementation against docs/features.md §2/§4 and docs/use-cases.md. Design review only; package changes belong to their owners.

## Executive summary

- Keep planner.core → planner.us/planner.ca → planner.engine → planner.ui/reporting/CLI boundaries. Country policy is pure; platform I/O is outside the engine.
- M0's monthly US fixed-return engine, federal tax, RMD/convergence, basis-aware withdrawals and shared native/web UI are implemented. The current snapshot passes blood check and blood test (193/193).
- M1 now includes Philox4x32-10 RNG v1, stochastic single-path, project_many, per-trial metrics/percentiles and UI sort/drilldown. Historical backtest is correctly blocked until D-007 supplies a licensed dataset.
- Browser persistence is memory-only by explicit M0 implementation scope; D-008/FR-150/UC-15/UC-16 must retain the documented native-only exception or browser-local persistence must be added.
- Remaining architecture work: planner.reporting remains a proposal; CA rules are implemented but engine integration remains M4; worker progress/cancel is not implemented; single stochastic RunContext should record seed/provider/RNG version; tax table/payroll/penalty scope and member IDs remain contract concerns.

## 1. Layout and jurisdiction dispatch

Committed packages include planner.core, planner.us, planner.ca, planner.engine, planner.ui and planner.cli, plus apps/native/apps/web.

- planner.core owns Plan, validation, JSON value types and result DTOs; it must not depend on engine/tax/UI/host packages.
- planner.us/planner.ca own jurisdiction-specific facts/tables/functions, with primary-source/year citations.
- planner.engine owns the monthly state transition, provider selection, account/tax state, settlement and analysis.
- planner.ui owns form state and draws; platform wrappers handle filesystem/browser/clipboard; CLI handles argv/files/stdout.
- A separate planner.reporting package remains a useful addition if typed chart/table/explanation read models should be shared without placing aggregation in screens.

Use explicit, exhaustive runtime dispatch on Plan.country inside planner.engine; country tax functions remain pure and normalize outputs to planner.core types. This is preferable to a Blood service/layer: Blood traits are static/compile-time, while layers fit substitutable capabilities such as filesystem/browser storage/test memory. The engine currently rejects CA before calling US rules; planner.ca tables exist, but routing/integration is still M4.

Simulation routing is now explicit: FixedReturns → project_fixed, StochasticReturns → project_stochastic with seed/trial 0, MonteCarloStochastic → project_many, historical modes/CA → visible blocked state. Direct country/mode calls never silently substitute US/fixed results.

## 2. Plan/result contract review

The Plan is a solid schema-versioned document with country/start date, members, accounts/bases, incomes, expenses, debts, properties, contributions, market/tax/spending and simulation settings. Core result rows remain annual and portable; month state stays private in engine.

- Member has no stable ID and Account/Income owner is an array index. Add stable member IDs, or freeze/reject reordering before spouse support. AccountYear.account is u32 while Plan.Account.id is str; prefer stable result account IDs.
- TimePoint.Retirement/LifeExpectancy is tied to members[0], appropriate for single-member M0 but not a full couple model (D-003).
- Projection holds rows/context; planner.engine.analyze(plan, projection) returns Metrics separately. UI now uses analyze, so there is one metric implementation; a result wrapper may reduce accidental mismatch but is not a current correctness blocker.
- RunContext still does not identify provider/mode/seed/RNG version for a single stochastic path. MultiSummary has seed/RNG/provider; single stochastic exports should also record run provenance.
- YearRow has annual aggregates, inflation index, rates, per-account growth/withdrawals/gains, tax totals and shortfall. Add typed income/expense breakdowns as required for P0/P1 tables/charts.
- D5 is resolved: YearRow.contributions_cents and lifetime_contributions_cents = employee rule contributions + employer contributions + surplus saved via leftover Save (including RMD proceeds routed to Extra savings). This is total account inflow/savings, not a statutory tax-deductible retirement contribution. Employer is separately shown per AccountYear; IRS limit checks use eligible employee contributions only. UI/methodology should use a label that explains the aggregate.
- FR-101 SettlementNote contains year, passes and residual; State now receives notes from project_fixed_detailed/project_stochastic_detailed and shows a normal convergence line or a residual warning card. MC summary carries residual counts/max; trial drilldown displays its own notes.
- Keep chart colors/layout out of core. UI tables/charts consume result data; a reporting layer is still advisable for reusable extractors and derivations.

## 3. M0 engine/tax semantics

- Monthly order follows FR-070: calendar advance/open-year snapshot; retirement transition; first-month RMD; market return/yield and inflation; income; expenses; debts; surplus/contribution or withdrawals; year-end settlement/row capture.
- RMD uses prior Dec-31 balance before January market return. Tax reserve: post-spending/post-contribution surplus is held outside account balances, earns no return, and pays current-year tax first; only the gap is withdrawn from the portfolio. Refund/remaining reserve routes through Save/Spend.
- Tax retries use a fixed opening capital-loss carryover snapshot; only converged carryover is applied forward. DetailedProjection reports passes/residual; nonconvergence becomes shortfall and a note.
- Withdrawal order resolution: Cash/Savings is the first part of the FR-071 taxable step, after Roth and before taxable brokerage (cash basis equals balance/no gain); early-access order uses cash first. This implementation choice is documented in engine code and should be stated in methodology.
- D5 contribution semantics above also mean RMD proceeds re-saved into Extra savings count as an account inflow and can appear as both a withdrawal and saved contribution; do not describe the metric as statutory retirement-plan deferrals.
- Stock yield is treated as qualified dividends; bond/cash yield as taxable interest. MarketAssumptions has one stock_yield, so no qualified/non-qualified split exists yet; disclose it or add a field before claiming that split is modeled.
- FR-033 calls basic FICA P0 but §4 lists it in M1; current US tax function includes payroll/additional Medicare. FR-078's M0 “10%” shorthand omits HSA's distinct 20% pre-65 penalty. Keep the supported scope/disclaimer aligned.
- Physical assets are not simulated yet. Debt Simple/Compound both accrue monthly on declining balance; SE income tax and Roth employer subaccounts remain disclosed simplifications.

## 4. M1 analysis and remaining gaps

- Philox4x32-10 RNG_VERSION 1 is implemented in pure Blood arithmetic. Counter=(trial, calendar-year index, domain, block), key=64-bit seed. Raw vectors are exact; Box-Muller/lognormal floats use tolerance.
- MultiSummary exposes run denominator, success definition, annual bands, aggregate taxes/withdrawals/spending and per-trial TrialStats with P10/P50/P90 trial indices. UI 5d9d5ac adds sortable All simulations, percentile buttons and trial drilldown by re-running project_stochastic(plan, seed, trial). Good FR-134 coverage.
- project_many remains sequential: no worker pool/progress/cancellation (FR-125/184 partial).
- Historical modes remain rejected until D-007 licenses a monthly dataset with stock/bond/cash returns/yields, inflation, source/license/checksum and simulated-to-historical mapping. Never use reference CSVs.
- CA rules/tables now exist (13 provinces/territories, benefits/minimums and source-year metadata) but engine still rejects CA until M4 integration.
- UI is a single planner.ui state/draw/update path reused by ui.app.run and ui.web.Surface, with headless scene tests. It starts at core.minimal_plan, uses core.validate and engine.analyze, and exposes fixed/stochastic/MC tabs; native storage is atomic with import preview. Web remains in-memory only by current M0 scope.

## 5. Decisions and acceptance gaps

1. Browser persistence is deferred in the current M0 scope; keep the exception in D-008/FR-150/UC-15/UC-16. If the owner reverses it, add browser-local storage before acceptance.
2. FICA scope (FR-033 P0 vs M1) and HSA 20% penalty wording need owner/UI documentation alignment.
3. Stable member/account IDs remain a migration concern before couple support.
4. Single stochastic RunContext should serialize seed/provider/RNG version; detailed settlement notes are in UI state but not a core Projection/YearRow field.
5. M2/M3 are unassigned, M4 remains Canada, and Boldin-only breadth remains P2/P3.
6. Existing feature/status docs should remain in sync with the latest MC UI, native-only persistence exception and Canada-not-yet-integrated state.

## Verification

On snapshot a63aad0, blood check and blood test passed (193/193, no failures or skips). Re-run after later engine/UI changes; do not weaken independently authored QA oracles to quiet regressions.
