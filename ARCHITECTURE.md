# BloodLoss architecture

Status: project-specific target architecture. Platform decision D-001 is **Blood everywhere**; this document supersedes the earlier Rust/Wasm proposal. The existing Blood files define the initial public model and DTOs; package owners implement them under the working agreement. This is a design document only, not a claim that the listed packages/apps are complete.

## Goals and boundaries

- One local-first retirement planner, with one pure deterministic Blood calculation engine shared by native desktop, browser/Wasm and CLI.
- The engine accepts the whole plan and a deterministic return source; it reads no clock, filesystem, network, random service or UI state. The plan supplies its start year/month; rates and seed are explicit data.
- Money is signed integer cents, rates are decimals, and the ledger is nominal. Real/today-dollar values are reporting projections derived from the cumulative inflation index.
- US federal rules are first. Canada is a later rules package, not a flat-rate variant of US rules. Every rules table and market dataset has source/version/license provenance.
- The only reference inputs are the feature behavior spec and use cases. Never copy reference code, tests, tables, historical CSVs or wording.

## Target package map

~~~text
workspace.blood
  packages/core/       planner.core     plan/schema, enums, validation, pure codecs/helpers, result DTOs
  packages/us/         planner.us       US federal rules and citable versioned tables
  packages/ca/         planner.ca       Canada rules and citable federal/province tables (M4 integration now landed; QA must pass)
  packages/engine/     planner.engine   monthly projection, fixed/seeded/historical return sources, settlement, analysis
  packages/reporting/  planner.reporting (new) metrics/chart/table/explanation read models over immutable results
  packages/ui/         planner.ui       shared Blood screens, state, forms and local-plan workflows
  packages/cli/        planner.cli      JSON input, validation, projection and CSV/JSON output
  apps/native/         bloodloss.app    desktop shell; ui.app.run with native host/store
  apps/web/            bloodloss.web    ui.web.Surface/Wasm entry and static browser shell
  fixtures/            independent hand-calculated plans, rules and licensed data metadata
  tests/               contract, invariant, report, storage, UI-headless and adapter tests
~~~

### Dependency direction

- planner.core has no planner package dependencies. It owns the JSON-serializable Plan and shared result value types; it must not import engine, tax, UI or host packages.
- planner.us and planner.ca depend on planner.core for shared account/status IDs and return their own country-specific tax facts/results. They do not call the engine.
- planner.engine depends on core + us + ca. It owns sequencing and maps country-specific outputs into the common core result DTO. Tax packages never own balances or the loop.
- planner.reporting depends on core result values only. It derives metrics, chart series, table rows, real-dollar views and explanation records; it never mutates a projection.
- planner.ui depends on core + engine + reporting + Blood UI. It renders projections and dispatches messages; UI widgets do not reimplement tax, balances, success metrics or chart aggregation.
- apps/native, apps/web and planner.cli are I/O boundaries. Only those packages provide filesystem/browser/clock capabilities. The calculation packages stay at caps: [] where practical.
- Current committed tree includes core/us/engine/ca/cli, planner.ui, apps/native and apps/web. planner.reporting remains a proposed new owner-reviewed package. The architecture describes target boundaries, not a request for the architect to edit another owner's package.

## Country rules: direct dispatch, not a layer object

Use **explicit direct dispatch in planner.engine** on Plan.country and SimulationMode, with country-specific pure functions:

~~~blood
// Shape only; facts/results are the country modules' own types.
fn settle_country(plan: planner.core.Plan, ledger: TaxLedger) -> planner.core.TaxYear {
    match plan.country {
        .Us => map_us(planner.us.settle(make_us_facts(plan, ledger)))
        .Ca => map_ca(planner.ca.settle(make_ca_facts(plan, ledger)))
    }
}
~~~

This is the right default for Blood: Plan.country is a runtime enum, and the engine intentionally depends on both country modules. Blood traits are compile-time/static constraints, not a reason to invent a runtime tax object; service layers are for substitutable capabilities/effects. Tax, RMD, benefits and contribution-limit functions are pure law calculations, so they should not require needs/provide or a stateful layer. A shared normalized core tax output lets the engine/reporting/UI stay country-neutral while facts and law remain country-specific. Exhaustive matches make an unimplemented country fail visibly rather than silently using US logic.

Use Blood service/layer boundaries for **platform effects**, not tax rules: for example a PlanStore / file-import effect supplied by a native filesystem layer, a browser-local-store layer, and an in-memory layer for tests. The services are provided at application roots, with host capabilities limited in package manifests. The UI reducer and engine can then be driven headlessly. Do not let an app package or layer become an alternate calculation engine.

## Canada integration review (M4)

The planner.ca tables and first engine-country dispatch are now wired (M4 implementation landed), but the new path needs a contract/QA review before claiming a complete Canadian planner. Integrating a tax module alone is insufficient. Core now has a Province enum and per-Member CPP/OAS amount-at-65 and start-age fields; however, couple splitting is inferred from a US FilingStatus value, province is selected from members[0], and the common tax DTO loses some Canadian result detail. Address the following before M4 is called done:

- **Region:** Canada currently stores Province on Member, then engine.country maps planner.core.Province to planner.ca.Province and chooses members[0]. For a household tax unit, province is normally tax-unit residence; either move it to TaxSettings/Plan or document that M4 only permits one primary-member province. Avoid duplicate province enums long-term (or maintain exhaustive mapping tests); validate province-country compatibility. Record the selected country/province in RunContext/MultiSummary and exports, not just the broad rules_id.
- **CPP/OAS inputs:** prefer a nested optional per-member CanadaBenefitSettings (CPP amount at age 65 + claim age; OAS amount at age 65 + claim age) rather than new generic IncomeKind.CPP/OAS variants. These are jurisdiction-calculated benefits with age-adjustment and OAS age-75 behavior, not arbitrary flat income streams. The owner/member association is essential; don't put a household-wide CPP/OAS value on Plan when two members can claim differently. Retain ordinary IncomeStream for manually entered pensions/benefits when the user explicitly overrides a calculated benefit.
- **Cash-flow/reporting:** engine emits distinct CPP and OAS amounts as taxable income into planner.ca.TaxFacts.cpp_cents/oas_cents and annual result breakdowns. Do not disguise them as US SocialSecurity or generic OtherIncome; OAS clawback needs its own reported value.
- **Tax settings:** add an explicit Canada income-splitting/even-split flag (default false) for FR-116; current engine infers couple_split from FilingStatus.MarriedFilingJointly, a US filing-status value. Don't infer Canada couple mode from member count or reuse the US label. The feature is an approximation, must be labeled as such. OAS recovery requires prior-year net income: use the prior simulated year for subsequent years and an explicit prior-year input or documented fallback for the first projection year.
- **Tax results (must-fix):** engine.country currently maps planner.ca.provincial_tax_cents into TaxOutcome.state and then TaxYear.state_tax_cents, and does not populate planner.core.TaxYear.oas_clawback_cents even though that field exists. Do not label provincial tax as US state tax or lose the OAS recovery-tax result. Add provincial_tax_cents and CPP/OAS benefit amounts or a tagged country-specific detail record, then map provincial and clawback outputs; preserve common total_tax_cents, withholding and rates. A common result must not erase the legal distinctions the CA module computes. The UI should label CA net_income_cents rather than US AGI.
- **Rules dispatch checklist:** the country layer now handles settle, low-bracket tests, contribution limits and mandatory minimums; sim emits CPP/OAS and has a CA withdrawal order. Verify remaining planner.us calls in sim are country-dispatched or proven US-only (early penalties currently call planner.us.early_penalty_rate; CA kinds happen to return 0 by default, but an explicit country dispatch is safer). Keep RRIF/LIF/RRSP age and withdrawal rules, no-early-penalty behavior and CA priority fixtures separate from US RMD/withdrawal fixtures.
- **Provenance:** include country, region, rules_id/tax year and, when applicable, table/data version in RunContext and MultiSummary. MultiSummary being a value-only result type in planner.core is the right boundary; it must carry enough context to label a CA fan/table without reaching back into engine globals.

**Benefits schema recommendation:** the implemented Member fields (CPP amount at age 65 + start/claim age; OAS amount at age 65 + start/claim age) are the right home for calculated, claimant-specific benefits. Do not add generic IncomeKind.CPP/OAS variants just to fit TaxFacts; these formulas have claim-age adjustments and the OAS age-75 uplift. Keep IncomeKind.SocialSecurity US-specific. If users need manual overrides, make that an explicit benefit mode. Retain separate CPP/OAS result breakdowns and add independent fixtures for claim-age adjustments, OAS age-75 uplift/clawback lag, each province's tax, RRIF minimums and the explicitly chosen income-splitting approximation.

## Data flow

1. Native/web/CLI reads a versioned Plan document at the edge, validates it with planner.core, applies explicit schema migrations when older, and shows a preview before importing it. It does not repair invalid plans silently.
2. planner.ui edits an in-memory Plan via messages. A committed, valid plan change can trigger a projection; invalid drafts stay drafts and show field errors. Avoid running a full projection for every partial keystroke. M0 runs fixed returns only.
3. planner.engine builds a private monthly working state from the validated plan. A pure provider returns rates for a calendar month; country functions provide limits, benefits, RMDs, tax settlement and penalties. No framework view object enters the engine.
4. The engine returns immutable annual Projection rows plus aggregate Metrics and RunContext provenance (in one wrapper or a documented paired API); warnings/nonconvergence must be explicit in the row/result contract. An internal monthly ledger may be maintained for correctness, but the public M0 contract need not store 60 years of month rows if the annual rows retain every M0 table/chart fact.
5. planner.reporting turns those result values into display-ready but UI-library-neutral charts, tables, metrics and step-by-step derivations. planner.ui draws them. CSV/JSON export and print/report paths consume the same reporting/read model.
6. Apps persist plans locally by default. Import/export, time, randomness for a new seed, file pickers, service workers and background scheduling are adapter concerns. None is called by projection code.

## Core contract and result/reporting contract

The existing model.blood is a useful single-plan JSON contract: country, schema_version, start year/month, members, accounts, incomes, expenses, debts, physical assets, contributions, market/tax/spending and simulation settings. The existing result.blood gives sensible shared value types (YearRow, AccountYear, TaxYear, Projection, RunContext, Metrics). Keep these as **financial facts**, not chart-library-specific objects.

Before M0 is considered contract-stable, close these concrete gaps (see design-review-001):

- Put Metrics on the returned Projection (or return one wrapper containing both); today the UI keeps a separate Metrics and recomputes it in planner.ui.derive, which duplicates financial logic outside engine/reporting.
- Keep AccountYear references stable. Plan accounts have string IDs, but AccountYear.account is u32; prefer account_id matching Plan.Account.id, not an array index that changes when reordered.
- Extend RunContext with simulation mode/provider, seed/RNG version when applicable, base year, rules/data version and historical year/window mapping. Keep rules_id, but provenance must identify every result input that affects it.
- Retain real-display derivation inputs (inflation index per year); reporting produces real headline amounts by deflating each year's nominal value before aggregating. Do not deflate a nominal lifetime total using only the final year's index.
- Add enough annual flow breakdowns for M0's cash-flow, tax and account charts/tables (income/expense categories or stream summaries, per-account withdrawals/realized gain and shortfall). Keep private month state private if the annual output is sufficient.
- D5 contribution semantics are resolved: YearRow.contributions_cents is total money added to accounts during the year = employee rule contributions + employer contributions + surplus saved via leftover Save, including RMD proceeds routed to the Extra savings bucket. This is a portfolio account-inflow/savings total, not a statutory tax-deductible retirement contribution. Employer is also reported separately in AccountYear.employer_cents; statutory limits use only eligible employee rule contributions. UI/methodology must preserve this distinction.
- Metrics.success must have one documented definition (M0: no unfunded spending shortfall through the plan horizon, not merely a positive final balance); bankruptcy/depletion is the first shortfall/depletion year as defined by FR-042/081.

Recommendation: add a small planner.reporting package now, before UI components grow. It should expose typed display models such as MetricView, ChartSeries, TableModel and Derivation; derive all summary math from immutable planner.core.Projection rows. The core result structs remain a stable data contract shared with CLI and JSON exports. Do not keep summarize(p) in planner.ui as a second source of metric truth.

## Projection semantics (M0)

- Time is calendar-month steps from Plan.start_year/start_month. Age comes from birth year/month at the step date; the engine does not read today's clock. Annual rows close at the end of the calendar tax year.
- Nominal market assumptions are annualized rates. The fixed provider emits stock/bond/cash returns and yields plus inflation, and the engine converts annual rates to effective monthly rates once per month using (1+r)^(1/12)-1. Yields are cash flows/tax inputs, not an invisible second return.
- Use one documented integer-cent posting rule (nearest cent, ties away from zero) at account, scheduled-flow and tax posting boundaries. Annual-scheduled amounts use monthly_slice so all 12 integer-cent postings sum exactly to the annual amount. Check integer overflow and rate validity; never store fractional money or use platform locale to parse engine amounts.
- Follow FR-070 order exactly: advance month → process RMDs in the first month of the tax year → apply market returns/yields and inflation → income → expenses → physical assets → debts → contributions/withdrawals → at year-end settle taxes/refunds and capture the annual row. Fix and test whether a new contribution earns that month's return; don't leave it implicit.
- RMD amount uses the prior December 31 account balance and the applicable age/table divisor; process it in January before that month's return. It is not blocked by a user withdrawal-start-age. RMD distribution is taxable income and counts toward the year's cash/surplus accounting; it cannot be double-counted as another withdrawal.
- Income funds spending first. For positive surplus, repay prior shortfall first; then run the implemented contribution rules while accumulating. The remaining surplus is held in an uninvested, current-year tax reserve (not an account balance and earns no return) until the year-end tax close; only the leftover reserve after tax is paid/refunded is routed through Save/Spend. For a deficit, use the M0 US withdrawal strategy, not an accidental account-array order: mandatory RMD → bracket-fill only up to the annual remaining need → Roth → taxable bucket (Savings first, then brokerage) → HSA → additional pre-tax → eligible early-access fallback, with the specified under-59½ branch. No hidden Roth conversion and no withdrawal beyond the remaining need in bracket-fill.
- Track taxable account cost basis and realize gains pro-rata on taxable withdrawals; Roth withdrawals use contribution basis before earnings. Pass realized gains/withholding/ordinary distributions/SS to tax facts. Do not reconstruct basis from UI output.
- At tax-year close, take a snapshot of carryovers and the year's non-tax facts. Call the country's pure settle function; pay net tax due from the current-year uninvested tax reserve first, then withdraw only the remaining amount from the portfolio. Because a tax-funded withdrawal can add taxable income, recalculate from the same opening carryover snapshot and repeat until ≤$1 or 10 passes. Avoid accumulating the same tax or consuming carryovers on each pass. Route reserve left over, refunds and over-withdrawals through Save/Spend; carry an unpaid residual into shortfall and record a SettlementNote. Keep convergence orchestration in engine, tax arithmetic in planner.us/planner.ca.
- Avoid negative account balances. If available assets/income cannot fund the year's need, record shortfall and mark depletion per the feature definition; a $0 portfolio with sufficient pension/benefit income is not bankrupt.

### Fixed and future return providers

M0 uses a deterministic fixed provider only; provider choice is explicit input, not hidden global state. Keep a clean seam such as a MonthReturns value record plus a pure provider function. The M1 stochastic path is now implemented with Philox4x32-10 (RNG_VERSION 1), Box-Muller normals, lognormal stock/bond/inflation draws and a documented Cholesky factor. Its counter is (trial, calendar-year index, domain, block), keyed by the 64-bit master seed; raw words have exact vectors and transformed floats have a documented tolerance. Never call OS/std randomness inside the engine. A “regenerate” button obtains a fresh seed outside the engine and passes it in.

- project_many provides M1 stochastic Monte Carlo with per-year percentiles and aggregate tax/withdrawal/success statistics. Preserve path identity independent of worker scheduling. For FR-134 drilldown, include the trial IDs/metrics of selected final-value percentiles (P10/P50/P90) or an explicit stable rerun locator; percentile values without path identity are not enough to reopen a representative path.
- Scheduling: each path/chunk can run alone and merge deterministically. Keep cancellation/progress in host/UI orchestration; cancelled work cannot mutate the plan or completed results.
- Historical: dataset is intentionally deferred until redistribution rights are verified. The provider should consume an immutable, licensed dataset value containing year/month, stock total return/yield, bond return/yield, cash return, inflation, dataset ID/source/version/checksum/license. It walks contiguous monthly windows, records actual-to-simulated year mapping, start override and wrap policy. Never reuse the reference CSV merely because it is available locally. Historical M1 acceptance is blocked until D-007 is resolved or the slice is re-scoped.

## UI, native/web reuse and data persistence

Use one planner.ui package as the product UI and state machine: a shared State/Msg, pure draw(state, View<Msg>) and one shared update/reducer. UI uses planner.reporting read models; it may keep draft text and validation errors separately from canonical Plan values. Reuse those view/update functions in both application shells:

- Native: apps/native entry calls ui.app.run with the same planner.ui draw/on; it provides native PlanStore/file dialog/clipboard host behavior. File I/O stays in the app/store layer.
- Web: apps/web builds the Blood Wasm surface around ui.web.Surface.step_with (or the matching ui.App interface) and the same planner.ui view/update. The small HTML/JS host is rendering/input/Wasm glue; all planner behavior, state transitions and visible application logic remain Blood. Keep the PWA/service-worker shell static and local-first.
- Headless: exercise the same UI messages with ui.Scene, ui.FakeShell and ui.OutlineText. No desktop window or browser required for state, screen and interaction tests.
- SerumUI is MIT copy-paste source, not a runtime dependency. Select accessible primitives (e.g. data table, stat card, tabs, cards) for packages/ui, retain its MIT copyright/license and applicable attribution, and avoid demo artwork/branding or components with incompatible terms.

### Top-bar inset and palette tokens (review of current UI redesign)

- Keep the top bar inside the same planner.ui draw tree for native and web. look.blood now centralizes a Pal with violet accent, surfaces, text, focus/status roles and chart colors; keep screens consuming those semantic tokens, with success/warning/danger distinct from purple and tested in dark/light/high-contrast states.
- Treat the macOS traffic lights as native window chrome, not controls painted by shared planner.ui. ui.app.run owns the standard title bar. Current State uses separate inset_top/inset_left values; apps/native sets 36pt/78pt on macOS and apps/web leaves them zero. A typed ChromeInsets value (logical UI points) would prevent invalid combinations if right/bottom safe areas are added; the browser host supplies CSS safe-area insets (zero on ordinary desktop web). Shared draw applies the inset once and does not branch on OS or duplicate the app shell.
- Must verify native geometry against ui.app.run's actual standard titlebar/client-area behavior: if the OS already reserves the titlebar, adding 36pt again may create a double gap; if the host draws under it, the inset is required. The current headless rectangle test checks padding math, not real macOS traffic-light placement. Keep zero/default insets in headless tests and verify a native screenshot plus a real-GPU web screenshot. Ensure ui.kit controls that still receive ui.tokens.Theme use the same violet accent instead of diverging from Pal.

Local data: Plan JSON is schema-versioned. Put repository semantics behind a PlanStore service/layer: native filesystem implementation, a future browser-local implementation, and an in-memory test implementation. Native currently writes atomically to a local JSON file with schema checks/migration warning/import preview. The current web build keeps the plan in memory and transfers nothing to a server; browser persistence is deferred in the implementation scope reported by the UI owner. This is a requirements exception, not the same as durable browser persistence: docs/features.md FR-150 and UC-15/UC-16 must either record that native-only persistence scope or M0 must add browser-local storage. Whichever adapter is used, writes must be atomic, migrations pure and rollback-safe, newer unsupported schemas rejected, imports previewed/validated with a 1 MiB cap, and preferences kept separate. Cross-tab conflicts matter if durable browser storage is introduced.

Locale/currency stays at the UI/reporting edge. The current model has USD/CAD country plus cents; format helpers may provide invariant dollar-string helpers, but labels, locale separators, dates and accessibility text belong in UI. Do not silently FX-convert on country change.

## CLI, package capabilities and CSV

planner.cli is a thin Blood adapter: read a JSON plan, validate/migrate, call the same planner.engine entry point, emit JSON/CSV and errors. Use the existing Blood csv package for RFC 4180 quoting/writing rather than hand-rolling a CSV parser; include headers/metadata and neutralize spreadsheet formulas at the export boundary. Its filesystem/stdin/stdout capabilities belong only to CLI. Native/web builds call the exact same engine functions as CLI.

## Verification and definition of done

- Core/engine/tax tests use original hand-checked fixtures, IRS/CRA primary-source year citations, tax bracket edges, money conservation, cash/basis accounting, RMD timing, convergence rollback, boundary ages, no-negative-account and zero/constant-return invariants. Test errors/warnings as well as successful balances.
- Each run’s golden metadata pins plan/schema, engine version, rules_id/tax year, provider, seed/RNG version and data checksums. Behavior parity is a report against independently authored requirements, not copied test/source files.
- RNG: raw-word golden vectors match across native/Wasm/CLI; trial outputs repeat for a fixed seed and are stable when simulation order/worker count changes.
- Results/reporting: chart/table extractors, real-dollar headline conversion, success definition, annual tax breakdown and each derivation reference are tested against projection rows.
- Storage/import: JSON roundtrip, old schema migration, unknown/new schema, bad country account types, duplicate IDs, size limit, atomic rollback and cross-tab conflict tests.
- UI: same messages produce the same state/results in headless/native/web. Native app and Wasm build smoke tests use their designated entries. Offline web smoke test covers edit → run → results with network disabled; test browser save/reload only if D-008/FR-150 is expanded to require durable browser persistence.
- Blood pre-alpha inner loop: run targeted blood test often; completion gate is blood check + blood lint and blood build for native plus the web target. At the latest M4 integration snapshot 6f26f86, blood check passes; blood test reports 236/237 with one stale UI test still expecting CA plans to be rejected after the engine integration landed. Update that test to assert the supported CA projection/validation contract before declaring M4 green; see docs/design-review-002.md.

### Slice 0 — design/scaffold gate

D-001 through D-008 are recorded; license/source provenance is reviewed; scaffold package graph and contract gaps are agreed; official IRS tax-table sources and a market-data policy are identified; M0 acceptance fixtures are independently authored. No reference code/tests/tables/CSV or unlicensed market history is imported.

### M0 — US fixed-return MVP-0

Done means: validated single-member US plan; nominal-cent month ledger and annual fixed returns; essential income/expense/SWR projection; federal ordinary + standard deduction + capital gains + SS tax rules per scoped FRs; US withdrawal order, cost basis/Roth basis, documented early-penalty scope, January RMD, shortfall and phase rows; annual tax convergence with cited 2026 rule tables; usable headline metrics (including real headline values), a year table/core charts and checklist; native local save/load with JSON schema checks/import preview; native and static web entry run the same Blood UI/engine. Browser persistence is deferred only if the feature/use-case specs explicitly record the native-only M0 exception; otherwise durable web local storage is part of the DoD. Tests cover source-year brackets and engine invariants. Scope out state taxes and M1-only features explicitly. Supported plans must not produce an empty/US-looking result for unsupported country/provider/rate inputs; use a visible validation error/warning. Resolve the spec's FR-072-in-M0-range inconsistency: Canadian withdrawal rules remain M4, because §4's M0 narrative is US-only.

### M1 — broader US + return analysis

Done means: added salary-percent/employer/waterfall rules, full prioritized income/debt/physical-asset cases, broader tax and RMD coverage, scenario/plan clone, stochastic MC (Philox/project_many now implemented) and historical backtest (only with D-007-licensed monthly data), worker progress/cancel and stable path identity, percentiles with representative-trial drilldown, fuller chart/table extractors, CSV/PDF export, offline PWA and static deployment. If D-007 remains unresolved, historical mode is explicitly deferred and delivery scope/release notes are updated; never substitute unlicensed reference data.

### M2/M3, M4 and roadmap

M2/M3 remain unassigned by features.md §4 and cannot be invented as gates. M4 is Canada: country validation/switching, federal + province rules, account minimums, CPP/OAS, jurisdiction fixtures and method disclosures. Boldin-style true scenario compare, net-worth tracker, AI/advisor, all-states tax and estate/healthcare planning remain D-009 P2/P3 unless product owner reprioritizes them.
