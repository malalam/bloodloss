# Design review 001 — Blood architecture and M0 contract

Date: 2026-12-27
Scope: review of the current committed BloodLoss tree against docs/features.md §2/§4 and docs/use-cases.md; recommendations only. This file does not change calculation/UI packages or tax/data scope.

## Executive recommendation

1. Keep planner.core as the shared JSON-safe plan/result vocabulary and planner.engine as the only financial loop. Add a pure planner.reporting package before UI components grow.
2. Use explicit runtime dispatch on Plan.country and SimulationMode in planner.engine, calling planner.us / planner.ca pure functions directly. Do not model tax law as a Blood service/layer: Blood traits are static/compile-time constraints; services/layers suit substitutable capabilities such as storage and host I/O.
3. Keep the public annual Projection contract portable, but ensure each run's metrics, provenance and warnings cannot be accidentally paired with a different projection. Current engine has a separate analyze(plan, projection); current UI duplicates that in summarize.
4. M0 is the single-member US fixed-return vertical slice: federal tax, withdrawal order/RMDs, basis, tax convergence, annual results/charts, local persistence/import/export and native/web entry points. M1 adds broader US and Monte Carlo/history; M4 is Canada.
5. Historical M1 is blocked until D-007 licenses a monthly dataset. Never use either reference repo's CSV. FR-072 is listed in the M0 range but describes Canadian withdrawal ordering; keep it in M4 and fix the spec range.

## Snapshot reviewed

Latest fetched committed baseline during this review: 9a42f58. It includes the monthly M0 engine, 2026 planner.us rules, CLI, planner.ui, apps/native/apps/web, typed unsupported-country/rate-path handling, tax settlement notes, annual-exact monthly proration and the M1 Philox stochastic provider/project_many summary. planner.reporting is not present. Verification on this snapshot: blood check passed; blood test was 140/141 with one remaining UI empty-result failure and two skipped future-feature tests (the skip messages still say the engine lacks MC/settlement diagnostics even though those APIs have landed).

## 1. Layout review

The existing package split is sound:

- planner.core: schema-versioned Plan, fields/enums, validation, JSON codec and result DTOs.
- planner.us / planner.ca: jurisdiction policy and cited data.
- planner.engine: loop, balances, returns, withdrawal order, annual settlement and single-run analysis.
- planner.ui: shared Blood screens/state/reducer.
- planner.cli: edge-only JSON/CSV I/O.
- apps/native and apps/web: host shells around the same planner.ui behavior.

Recommendations:

- Add planner.reporting (new Blood package, depending on core result types only): metrics, charts, typed tables, real-dollar transforms and explainability/derivation models. UI and CLI use the same extractors.
- Keep PlanStore, file/clipboard APIs and browser-local storage behind a platform service/layer or an app adapter. Provide an in-memory implementation for tests. The engine/core never receive storage effects.
- The native app currently persists a JSON file in a fixed home-directory path, which is a useful first adapter. Web export/import currently works in memory, but browser-local save/load is not wired. Add a local browser store and schema migration/atomic-write behavior for FR-009/150/151.
- Put historical datasets outside the pure projection loop or pass an immutable validated dataset value. Never read a file in project_fixed/project_with_rates.
- Use Blood's existing pkg/csv for CSV output; do not write another parser/quoting implementation.

## 2. Jurisdiction call style: explicit direct dispatch

Use an exhaustive match at the engine boundary:

- US plan → construct planner.us-specific facts from the annual ledger, call its pure functions, normalize the result to planner.core.TaxYear.
- CA plan → analogous planner.ca route when M4 arrives.
- No country package calls planner.engine, and planner.core does not depend on either jurisdiction.

This minimizes indirection for a runtime country enum, makes package direction visible, avoids assuming a dynamic trait-object facility, and lets each country keep genuinely different facts/benefits. If repeated signatures become cumbersome, factor shared input/output value types into core; do not turn tax law into a host service. A generic trait may help compile-time helpers, but it does not replace runtime dispatch. Layers are appropriate for native filesystem vs browser-local persistence vs test memory, not tax tables.

The M0 CA guard and typed short-rate-path error are now implemented: rate-path functions fail EngineError.UnsupportedCountry / ShortRatePath, while project_fixed returns a rejected Projection whose rules_id tags the rejection. At M4, use explicit country dispatch at each law boundary, not just a rules_id match. One mode issue remains: unsupported_mode rejects historical modes but permits StochasticReturns and MonteCarloStochastic; project_fixed still builds fixed rates, and the UI currently calls project_fixed regardless of mode. The UI must dispatch fixed vs single-stochastic vs project_many, or the fixed entry must reject a non-fixed mode, so a selected MC scenario cannot silently show fixed output.

## 3. M0 model/output review

### Plan model

Strengths: Plan is one JSON-serializable document with schema_version and country; cents are i64; rate fields are decimal; the model includes accounts/bases, income, expenses, debts, properties, contributions, market/tax/spending and simulation settings. Member vector and ownership fields create a path to D-003 household support.

Contract risks to resolve before persistence schema becomes entrenched:

- Member has no stable ID and Account/Income owner is an array index (u8); array reorder changes identity. Add stable member IDs, or explicitly freeze member order as a validated invariant. Account IDs already exist as str.
- TimePoint.Retirement/LifeExpectancy are tied to members[0]. That is an acceptable single-member M0 limitation, but later needs member-scoped timelines rather than silently treating every spouse as primary.
- AccountKind is a cross-country union. Validation/import must reject country-incompatible account types.
- The current model contains contribution waterfalls/employer formulas although M0's feature scope is smaller. This is safe if M0 explicitly says only the supported subset is active; limit warnings should not claim per-person/shared-limit checks until implemented.
- TaxSettings.state_tax_rate and US TaxFacts.state_tax_rate exist. M0 is federal-first; either ignore/force zero with disclosure or define the precise interim flat estimate and align it with FR-099(M1). Do not let a nonzero UI field masquerade as full state law.

### Result DTO

Keep planner.core.result as a portable annual financial DTO shared by engine, UI and CLI, not a bespoke chart contract. Current YearRow / TaxYear / AccountYear / Projection / RunContext / Metrics is a good base, but close these gaps:

- Projection currently contains rows and context; Metrics is a separate value from planner.engine.analyze(plan, projection). Either return one wrapper with projection + metrics + warnings, or rigorously make the paired API/result identity explicit. UI's summarize function must not calculate a competing success/tax/portfolio answer.
- AccountYear.account is u32 while Plan.Account.id is str. Prefer stable account_id, or include a result-local ID map in context; a positional index is fragile across reordered/imported plans.
- YearRow has annual aggregates, inflation_index, rate assumptions, per-account growth/withdrawals/gains, tax totals and shortfall. P0 charts/tables need enough income/expense and tax-category facts; current income_cents/expenses_cents alone cannot drive stream/category charts. Add typed annual breakdowns only for required views, keeping month state private.
- Metrics has nominal cent fields and no real headline field. Keep inflation_index and provide one reporting function that derives real headlines at their corresponding year. For real lifetime aggregates, deflate annual components before summing.
- RunContext has rules_id and ages/years but not mode/provider/seed, base year, data version/checksum or historical-year mapping. Add those when relevant; the run must be explainable/reproducible from an export.
- There is no explicit result warning list yet. FR-101 requires a nonconvergence warning/residual, and validation/unsupported-mode failures need surfaced status. Add typed warning/error data instead of silently turning an incomplete path into an empty Projection.
- Keep chart colors/layout out of core. reporting view models may expose named series/columns and derivation sources but not UI IDs or widget state.

## 4. Current M0/M1 gaps and concrete recommendations

| Concern | Current implementation | Recommendation / milestone |
|---|---|---|
| Projection entry | project_with_rates and project_with_rates_detailed now fail EngineError.ShortRatePath; project_fixed returns tagged rejected projections for unsupported country/history mode. Metrics remain a separate analyze API. | Resolved: no silent short path. Keep UI aware of rejection tags and show an actionable message, not generic “no rows.” Still ensure project_fixed cannot run fixed rates for a selected stochastic mode. |
| Country dispatch | sim.blood directly calls planner.us; unsupported Canada is checked before the US path and project_fixed marks it with unsupported-country:ca. | M0 guard is done. M4 still needs exhaustive dispatch at every law boundary to planner.us / planner.ca and normalized core DTOs. |
| US federal rules | planner.us is implemented with 2026 IRS/SSA/IRC citations: ordinary brackets/deduction, capital gains, SS taxation, NIIT, payroll/additional Medicare, early penalties, RMD divisor table and contribution limits. | Strong base. Check table/calc boundaries independently against IRS sources; state flat estimate and payroll scope must match selected slice. FR-033 calls basic FICA P0 but §4 lists it in M1, while the implementation includes payroll/additional Medicare. Lead/thing2 should settle the exact M0 behavior. |
| Tax convergence | settle_and_capture iterates up to 10 passes and $1 tolerance; project_fixed_detailed returns DetailedProjection with per-year SettlementNote {passes, residual_cents}; project_many counts residual runs/max residual. | Engine diagnostics are done. Core Projection/YearRow still do not carry a warning; ensure the single-run UI calls the detailed API and renders residual notes, and ask lead to add row-level tax_residual_cents/pass fields if results must serialize them. Re-enable the skipped QA convergence invariant. |
| RMD | Planner.us has birth-based 73/75 start, divisor table and rmd_cents. Engine processes in the first simulated month of year, before returns, using opening account balance. | Matches FR-070/074 intent. Preserve tests for age/year table boundaries, account kind, prior-Dec-31 balance, tax reporting and “withdrawal start age cannot block RMD.” |
| Withdrawal order | Engine owner resolved Cash/Savings as the first part of the FR-071 taxable step, after Roth and before taxable brokerage (cash basis equals balance/no gain); documented in fund_need. Age < 60 remains the whole-age approximation for 59½. | Resolved in implementation; ensure methodology/output reports “taxable bucket = cash then brokerage” and keep tests for every step and tax gross-up. |
| Cost basis / Roth basis | Engine initializes taxable and Roth basis, realizes taxable gains pro-rata, consumes Roth basis before earnings and applies early penalty via planner.us. | Good M0 core. Ensure basis conservation with market growth, employer deposits and tax settlement retries; test zero/current basis, full depletion and capital-gain tax interaction. |
| Taxable investment yield | engine maps all stock yield to qualified dividends and bond/cash yield to taxable interest. MarketAssumptions has one stock_yield. | Documented implementation assumption: all stock yield is qualified; this is not a user-editable qualified/non-qualified split. If requirements demand both dividend characters, add a model field before claiming FR-093's split is supported. |
| Surplus/debt/property | Engine includes contribution rules/leftover, debt monthly compounding and documents physical assets as not simulated; Simple vs Compound are currently both monthly capitalized. | Waterfall is M1 and may be present early, but mark statutory limits/age-owner limitations. Debts/property are M1; ensure result/UI discloses debt interest simplification until corrected. Net worth is not total portfolio alone. |
| Fixed / MC / historical | Fixed and M1 stochastic providers are implemented; rng.blood is Philox4x32-10 v1 with raw vectors; project_many summarizes seeded stochastic runs. Historical modes are explicitly rejected pending data. | MC/RNG is now present. Historical remains blocked by D-007. project_many lacks representative trial IDs/metrics for FR-134 percentile drilldown, and UI must call the provider appropriate to the selected mode. Re-enable the skipped MC QA invariant. |
| Metrics/reporting | Annual account rows and aggregates are populated; engine.analyze defines success as retirement reached + no shortfall (zero ending balance can still be success); UI derive.summarize independently recomputes success and omits the retirement-reached condition. | Use engine/reporting as sole truth; replace UI summarize with engine.analyze/reporting, add stable account IDs, required stream breakdowns and warning/provenance fields. |
| Persistence/import/export | Plan has std.Json derive and schema_version; native Save/Load writes a fixed home-directory JSON file. UI import/export is JSON in memory; browser Save/Load is not wired to local storage, and import does not enforce size/migration/validation preview. | M0 needs both adapters to meet local-first semantics: schema migrations, 1 MiB JSON limit, import preview, validation/duplicate-ID/country checks, atomic writes/rollback, browser-local save/load and roundtrip tests. |
| UI/native/web | planner.ui, apps/native and apps/web are now committed. Native provides filesystem access; web uses ui.web.Surface with planner.ui.draw/web_on; headless Scene tests exist. | Good shared UI base. Add unsupported-mode/country gating; default to a blank/checklist plan rather than silently starting from the demo if matching UC-01; avoid running full project + duplicate metrics synchronously on every keystroke. |

## 5. UI, data and quality notes

- planner.ui.state.State.recompute currently calls project_fixed and summarize after plan edits; the UI has a full results card/table, but input changes can re-run the whole simulation while typing. Keep drafts local and recompute only on a valid commit or debounce; M0 must still feel responsive.
- planner.ui.derive.summarize does not exactly match planner.engine.analyze: UI marks success from no Bankrupt phase + zero shortfall, while engine requires retirement reached + no shortfall. Remove the duplicate implementation; use one authoritative metric definition and test it.
- planner.ui exposes US/CA and five simulation modes. Engine now rejects CA/history, but project_fixed still routes to fixed rates for modes that have a stochastic provider; the UI must dispatch to project_stochastic/project_many or show a blocked mode. Never let a selected MC plan silently render fixed results.
- Native save/load is a minimal local path adapter, but import_json only decodes/rejects a newer schema; no size check, migration, preview, core validation or transactional browser persistence yet. Keep those as M0 acceptance work.
- The default State.initial_state loads a Demo plan; UC-01 starts with a blank-plan checklist and makes the demo optional. Choose one onboarding contract and align UI tests/docs.
- The current UI empty-projection test fails because initial_state always has a demo projection; either build a true empty/no-period fixture for the test or change the expected state. Do not weaken the test by treating a missing projection as success.
- Latest blood test has one failure: UI empty projection assertion; three QA spend-down/shortfall rounding oracles passed after monthly_slice made annual schedules reconcile exactly. Two QA tests remain skipped with stale reason text (“engine has no multi-run entry point” / no settlement iteration API), although project_many and project_fixed_detailed now exist; update/re-enable them. The UI empty test starts from initial_state, which contains a demo projection; use an explicit empty-period plan or fix the expected state.
- serumui has MIT license; if the team copies components, retain MIT and per-component attribution. Blood pkg/csv should handle RFC 4180 output; add spreadsheet-formula neutralization.

## 6. M0 delivery ambiguities to resolve with owner

1. FR-072 appears in the M0 requirement range but defines Canadian withdrawal priority; move it to M4 or record an explicit exception. M0 narrative and D-004 are US-only.
2. FR-033 calls basic FICA P0, but delivery slice lists it in M1; current tax module includes payroll/additional Medicare. Decide precisely what is included in M0 and align the UI/disclaimer/tests.
3. M0 FR-078 says US 10% early tax; HSA has a distinct 20% pre-65 additional tax and current planner.us includes it. Confirm wording/scope so users are not led to think all penalties are 10%.
4. M0 wants household schema but a single-member UI. Keep MFJ/even-split out unless D-003 explicitly accepts it. The model's owner indices currently make stable member identity a migration concern now.
5. M1 includes historical backtest while D-007 defers dataset choice. Secure redistributable data before M1 acceptance or re-scope the history feature; do not borrow the references' datasets.

## 7. Follow-up after engine-owner resolutions (latest inspected: 7f5d656)

Implemented since the first review: typed unsupported-country and short-rate-path errors; a tagged rejected projection for unsupported plans/modes; detailed per-year settlement notes and Monte Carlo residual aggregates; cash/savings explicitly grouped within the taxable withdrawal step after Roth; annual-exact monthly proration; Philox4x32-10 RNG v1 and stochastic project_many. The dividend-character assumption is documented as “all stock yield is qualified”; this remains a limitation until a separate split is modeled.

Still open from this review: project_fixed is callable for StochasticReturns/MonteCarloStochastic and generates fixed rates, while planner.ui.recompute still calls project_fixed for every selected mode; make the UI dispatch correctly or reject that entry/mode combination. MultiSummary reports percentile values but no representative trial IDs/metrics for FR-134 path drilldown. DetailedProjection/SettlementNote is not yet surfaced in the ordinary single-run Projection/UI result. UI still has a separate summarize implementation and web storage/import migration remains incomplete.

Verification on 7f5d656: blood check refused the new healthy-path call in packages/qa/qa_tests.blood:346 because it does not handle project_with_rates' EngineError. blood test had 4 failures, 2 skips: CLI metrics_of expected 120,000 but got 60,000; CLI invalid-JSON expectation; QA cash-vs-taxable-order retirement spending expected 4.5M but got 3M; QA shortfall-bankruptcy expected 10M but got 4M. The former empty-UI-state test is now fixed. Two QA skip reasons still claim the MC/settlement APIs do not exist; re-enable/update those tests. Treat these as current blockers, not as approved changes to the independent oracle.

## Definition of done

The stage definitions in ARCHITECTURE.md control. In short: Slice 0 has license/source/toolchain/contract decisions; M0 passes tests for fixed-return single-member US federal tax and a useful local native/web slice; M1 adds broader US and seeded/historical analysis with licensed history; M4 adds Canada only after authoritative province rules/data exist. M0 must ensure every supported input yields a complete result, and every unsupported country/provider/path is an explicit validation failure/warning rather than a silent empty projection. All UI metrics and charts come from one projection/reporting pipeline.
