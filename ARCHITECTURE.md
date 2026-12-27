# Retirement planner: implementation architecture

Status: proposal for discussion; no implementation commitments yet.

## Recommendation

Use **Rust for the calculation core**, compiled both as a native library/CLI and to WebAssembly, with a small **TypeScript + React/Vite** web UI. The UI is an adapter only: validation, editing, import/export, persistence, visualization, and wasm calls live outside the model. The same Rust engine can power a future server or CLI without changing financial semantics. Rust gives a compact, fast Monte Carlo loop, explicit types, and a practical browser target. It costs more to iterate on than all-TypeScript, so keep the public DTOs and wasm boundary deliberately small. The directory names below are an implementation sketch for this recommendation; the module contracts are language-neutral and should survive a different D-001 decision.

The core is a deterministic function of a validated plan, scenario, jurisdiction rules, return stream, and seed. It performs no file/network/clock/UI/storage access. Data tables are immutable versioned inputs, not fetched at runtime. A run either returns a complete result or a structured error; it never silently repairs invalid inputs.

## Proposed repository layout

~~~text
retirement-planner/
  Cargo.toml                    # workspace
  crates/
    planner-domain/              # ids, validated inputs, units, versioned DTOs
    planner-engine/              # monthly state transition + annual settlement
    planner-returns/             # fixed, seeded stochastic, historical providers
    planner-jurisdiction/        # common tax/benefit contract, no country policy
    jurisdiction-us/             # US rules and attributed, versioned data tables
    jurisdiction-ca/             # later: Canada rules/tables
    planner-analysis/            # path metrics, percentiles, success definitions
    planner-reporting/            # immutable result -> chart/table/explanation view models
    planner-wasm/                 # wasm-bindgen/serde adapter; only boundary glue
    planner-cli/                  # optional local batch runner/import-export
  web/                            # Vite + React/TypeScript presentation adapter
    src/storage/                  # local plan repository + migrations
    src/results/                  # charts, tables, drill-down, compare views
    src/integrations/             # optional AI/net-worth adapters; never core deps
    public/                       # PWA manifest/service-worker shell assets
  schemas/                        # JSON schema for portable plan/scenario documents
  migrations/                     # pure version-to-version plan schema upgrades
  fixtures/
    scenarios/                    # original, documented synthetic scenarios
    tax/                          # source/version/citation alongside each table
    rng/                          # language-independent generator vectors
  tests/
    parity/                       # reference harness and report tooling
    property/                     # invariants/metamorphic tests
  docs/
    ARCHITECTURE.md
    DECISIONS.md
    research/                     # behavior inventory; keep source notes separate
~~~

Module rules:

- planner-domain must not depend on UI, filesystem, network, OS randomness, or a country implementation.
- planner-engine depends only on domain + abstract rules/providers. It owns state transitions, ordering, and rounding policy.
- Providers return rates; they do not mutate balances or decide taxes.
- Jurisdiction implementations calculate legal/tax facts; they do not own the general cash-flow loop.
- planner-analysis consumes immutable results or streaming summaries. It never feeds back into a path.
- planner-reporting consumes immutable projections and produces chart series, table rows, metrics, and explainability/derivation models. UI components do not derive financial values from raw engine internals.
- Wasm/CLI/UI may parse, persist, parallelize, and render, but cannot reimplement financial rules. Browser storage, service workers, AI calls, and net-worth synchronization are adapters outside the core.
- Country tax tables and historical return datasets carry source, publication/version, units, and license/attribution metadata. No runtime network lookups.

## Domain model and conventions

### Entities

- **Plan / Household**: base currency, valuation/base year, simulation start/end dates, members, tax unit(s), accounts, incomes, expenses, debts, physical assets, contribution rules, market/tax assumptions, and simulation settings. Debts and physical assets are domain entities even if their transactions are delivered after MVP-0.
- **Member**: stable ID, birth date, retirement date (not just age), planning end date, filing/benefit attributes. Model multiple members and member-owned accounts/incomes from day one. Keep member ownership separate from the tax unit: a single-member UI can ship first, while any couple mode (including an even-income-split approximation) must be explicit, versioned, and disclosed; v1 may omit survivor benefits.
- **Account**: ID, owner(s), country-specific account classification, balance, taxable cost basis where relevant, asset allocation, contribution rules, withdrawal eligibility, and account-level fee. Keep legal account type as a jurisdiction-owned enum/opaque code in the common model.
- **Income stream**: owner, start/end condition, amount, inflation/COLA policy, tax character, and benefit origin (manual vs jurisdiction-calculated).
- **Expense stream / one-off**: household or member scope, essential/discretionary class, recurrence, start/end condition, amount basis, and inflation policy.
- **Scenario**: assumptions that vary among comparisons (retirement dates, spending, asset allocation, claim dates, withdrawal strategy, return provider parameters). Plan facts and scenario overrides stay distinct.
- **Tax profile**: jurisdiction, region (state/province), tax unit and filing status, and tax-table year/version. Distinguish an official table year from an inflation-indexed projection year; never silently treat a projected threshold as official law. The rules/data versions are recorded in every result.

### Units, dates, and inflation

1. **Time step:** month. Use calendar dates and a documented month-boundary convention; do not infer a person's age from a floating-point age. Ages displayed in UI are derived from date of birth and step date. Each January–December tax year settles after its final monthly cash flows. A future jurisdiction can declare a different tax-year calendar.
2. **Ledger currency:** one plan currency (USD or CAD initially). Money inputs and ledger balances are signed integer minor units (cents); rates are decimal ratios (0.05 means 5%). Reject cross-currency inputs unless explicit FX support is added.
3. **Input amount basis:** each recurring amount explicitly declares either real(base_year) (today's purchasing power) or nominal (fixed currency amount). Do not rely on comments or implicit conventions. Market/provider returns are nominal monthly total returns; inflation is separately supplied. A real-return input is converted at the boundary with (1 + real) * (1 + inflation) - 1.
4. **Internal values:** apply a monthly rate to minor-unit balances using a specified rounding function at the transaction/posting boundary. Use one documented rule (recommend nearest cent, ties away from zero) everywhere; never round after each intermediate tax-bracket calculation unless that jurisdiction requires it. Tests lock edge cases. Maintain both nominal amounts and real/base-year display amounts in results; deflate nominal values by cumulative CPI for the latter.
5. **Return compounding:** the provider contract is monthly, so annual input assumptions are converted to effective monthly rates with (1 + annual)^(1/12) - 1, not annual/12. Historical providers emit actual monthly observations. Fees are modeled explicitly and are applied once at the documented point in each month.
6. **Units in serialized JSON:** amounts include currency and basis; dates are ISO YYYY-MM-DD; rates are decimals, not percentages; months are calendar-month steps. Schema versions are mandatory.

### Core input/output shapes (Rust-like pseudocode)

~~~rust
struct Plan {
    schema_version: u32,
    currency: Currency,
    base_year: i32,
    start: Date,
    end: Date,
    members: Vec<Member>,
    accounts: Vec<Account>,
    incomes: Vec<IncomeStream>,
    expenses: Vec<ExpenseStream>,
    debts: Vec<Debt>,
    physical_assets: Vec<PhysicalAsset>,
    contribution_rules: Vec<ContributionRule>,
    assumptions: Assumptions,
    tax_settings: TaxSettings,
    simulation_settings: SimulationSettings,
}
struct Money { minor_units: i64, currency: Currency }
enum AmountBasis { Real { base_year: i32 }, Nominal }
struct Amount { money: Money, basis: AmountBasis, escalation: Escalation }
struct Member { id: MemberId, birth_date: Date, retirement_date: Date,
                planning_end: Date, tax_profile: TaxProfile }
struct Account { id: AccountId, owner: Owner, kind: AccountKind,
                 balance: Money, cost_basis: Option<Money>, allocation: Allocation,
                 annual_fee: Rate, contributions: Vec<ContributionRule> }

enum Escalation { Inflation, FixedNominal, AnnualRate(Rate) }
enum TaxCharacter { Ordinary, QualifiedDividend, CapitalGain, TaxFree, SocialInsurance }

struct MonthRow {
    date: Date,
    members: Vec<MemberMonth>,
    accounts: Vec<AccountMonth>,
    cash_flows: FlowSummary,
    inflation_index: Rate,       // cumulative CPI index, base year = 1.0
}
struct YearRow {
    tax_year: i32,
    nominal: YearTotals,
    real_base_year: YearTotals,
    tax: TaxSummary,
    warnings: Vec<WarningCode>,
}
struct Projection { monthly: Vec<MonthRow>, yearly: Vec<YearRow>, metrics: Metrics,
                    provenance: RunProvenance }
~~~

Use IDs rather than positional indexes in serialized/public APIs. Internally, the engine can compile validated maps/vectors to dense indexes for speed. Preserve transaction ledgers (contributions, benefits, withdrawals by tax character, taxes, fees, expenses) sufficiently to explain annual rows and debug a result; aggregate only where the product explicitly opts into a smaller result.

## Engine API and module boundaries

~~~rust
trait ReturnProvider {
    fn monthly_rates(&self, path: PathKey, step: MonthIndex) -> Result<MonthlyRates, ProviderError>;
}
struct MonthlyRates { asset_returns: Vec<Rate>, asset_yields: Vec<Rate>, inflation: Rate }

trait JurisdictionRules {
    fn benefits(&self, member: &Member, date: Date) -> Vec<BenefitCashFlow>;
    fn contribution_limits(&self, facts: ContributionFacts) -> ContributionLimits;
    fn mandatory_distributions(&self, facts: DistributionFacts) -> Vec<Withdrawal>;
    fn settle_tax_year(&self, facts: TaxYearFacts) -> Result<TaxSettlement, TaxError>;
    fn withdrawal_tax_and_penalty(&self, facts: WithdrawalFacts) -> WithdrawalTreatment;
    fn ruleset_id(&self) -> RulesetId;
}

fn project(plan: &Plan, scenario: &Scenario, rules: &dyn JurisdictionRules,
           returns: &dyn ReturnProvider) -> Result<Projection, ProjectionError>;
fn project_many(plan: &Plan, scenario: &Scenario, rules: &dyn JurisdictionRules,
                provider: &dyn ReturnProvider, seeds: &[Seed],
                options: AnalysisOptions) -> Result<MultiSummary, ProjectionError>;
fn compare_scenarios(base: &Plan, variants: &[Scenario], rules: &dyn JurisdictionRules,
                     provider: &dyn ReturnProvider, paths: &[PathKey],
                     options: CompareOptions) -> Result<ScenarioComparison, ProjectionError>;
~~~

Implementation notes:

- The requirements specify the initial transaction order; encode and test it rather than leaving it to UI conventions: advance month → process RMDs in the first month of the tax year → apply market returns/yields and inflation → income → expenses → physical assets → debts → contributions/withdrawals → at tax-year close settle taxes/refunds and capture the annual row. State exactly when balances earn that month's return and when new contributions enter the market. Tax-driven withdrawals/refunds are part of year-end settlement, not an untracked UI adjustment.
- Tax payment funded by taxable withdrawals can itself change tax due. Model this as a bounded fixed-point/settlement procedure in the common engine, with convergence tolerance, maximum iterations, and an explicit unresolved-residual warning. Keep jurisdiction tax calculation pure.
- Do not use a generic universal taxRate shortcut when country rules are enabled. The no-tax rules implementation is an explicit test fixture, not a production jurisdiction.
- The jurisdiction abstraction owns benefit formulas, contribution limits, required distributions, account tax classifications, tax brackets/credits, and withdrawal penalties. Withdrawal *strategy* is a separate policy that consumes these facts: v1 US default must express the specified RMD / bracket-fill / Roth / taxable / HSA / pre-tax order and the early-access branch; Canada gets its own strategy and rules. US federal rules first; state taxes and IRMAA are separate capabilities. Canada must include province and federal rules, and must not be approximated as a US-style flat-rate adapter.
- project_many is deterministic regardless of thread count or scheduling. It reports success criteria and their definition, per-year exact percentile bands, selected representative paths/seeds, and count/denominator. Use a stable tie break (seed/path ID). Avoid holding every full transaction ledger in memory; retain requested paths and stream scalar/year metrics.

### Return providers

- **Fixed:** per-asset annual nominal assumptions normalized once to effective monthly rates; optionally a fixed inflation stream.
- **Seeded stochastic:** configurable expected returns, volatilities, and covariance/correlation matrix. All randomness is engine-independent and seeded. Recommendation: use a specified counter-based generator (e.g. Philox4x32-10) keyed by master seed + trial ID + month + asset/draw domain. This makes parallel scheduling and unrelated new draws unable to shift an existing path. Version the generator and transformation from raw bits to correlated returns.
- **Historical backtest:** selects contiguous start windows from an attributed monthly dataset; preserves observed return/inflation sequence and never shuffles months. Explicitly specify handling when the horizon exceeds the data range. Report sampled start window(s) in provenance.
- **Composite/glide-path behavior** should be in scenario/allocation logic, not hidden inside a provider. Provider yields asset-class rates; account allocation maps asset class rates to account returns.

## Product-facing adapters and analysis boundaries

- **Result extractors/reporting:** add a reporting/query layer over immutable MonthRow/YearRow/Projection data. It owns chart series, table schemas/pagination, headline metrics, comparison deltas, notable-year mappings, and explainability objects (formula + source rows/constants). Keep it deterministic and unit-testable, but separate from the state-transition loop. This allows UI/chart libraries to change without changing calculation semantics and prevents duplicating metrics in components.
- **Scenario comparison:** represent a variant as a base plan plus a validated set of overrides, not a copied mutable plan. Run each variant through the same engine, ruleset and, for stochastic comparison, the same path keys/market paths (“paired” scenarios) so differences are attributable to plan changes rather than unrelated random sequences. A comparison analyzer summarizes differences and selected charts; applying a variant to the base plan is a persistence/UI command. Record changed fields and run provenance.
- **Optional net-worth tracker (P2):** isolate external valuations/URLs and refresh dates in a separate adapter/store. A user-confirmed mapping may sync a snapshot into a plan account, debt, or physical asset; never silently overwrite a simulation input. No external quote/fetching code in the calculation core.
- **Optional AI adapter (P2+):** keep model/provider calls, streamed chat, conversation storage, and cost controls behind an opt-in integration boundary. The assistant receives only an explicitly selected plan snapshot, report/metrics, and optionally projection rows; it cannot change authoritative calculations. No plan/result leaves the device without explicit user consent, and AI output is labeled educational/unverified.
- **Local persistence and migrations:** define a platform-neutral PlanRepository contract for list/load/save/clone/rename/delete/default selection. Schema upgrades are pure version-to-version transforms with validation and migration tests; reject newer unsupported schemas. Browser writes must be transactional/all-or-nothing, preserve backups on migration failure, and detect cross-tab conflicts. The browser adapter can choose IndexedDB (recommended for transaction semantics and larger datasets) or another store while meeting acceptance criteria; keep preferences separate from plan data. Import is previewed and validated before commit.
- **Locale/currency:** currency code and minor-unit scale belong to the domain; localization, date/number formatting, labels and translated warnings belong to the presentation adapter. Country/tax jurisdiction and UI locale are distinct. No implicit FX conversion in v1; a USD↔CAD country switch validates/resets incompatible account types and warns rather than silently converting balances.
- **Workers/PWA/static hosting:** Monte Carlo workers report progress, support cancellation/superseding runs, and use stable path identities so scheduling cannot alter results. The service worker caches only the static shell/Wasm/data assets required for offline execution; verify a complete plan→projection→results workflow with network disabled. Static-host base paths and schema-safe app updates are packaging concerns, not core concerns.

## Testing and parity plan

1. **Independent acceptance fixtures:** create small human-auditable cases (zero return/no cash flow, one account contribution, spending-down, inflation-linked vs fixed pension, a tax-year close, account exhaustion). Expected amounts come from a spreadsheet/hand calculation or independently written tiny oracle. Record assumptions, rounding, ruleset/data version, and citation. Do not copy another repository's test source or expected fixture values verbatim without license clearance.
2. **Behavior-level porting:** use Ignidash's public test inventory as a checklist of behaviors (not code to translate). Re-express each in our own fixture vocabulary and independently calculate expected results. Keep parity reports with per-field delta/tolerance and explain intentional differences in step ordering, tax scope, or rounding. License review decides whether direct differential use of its outputs/fixtures is permissible.
3. **Invariant/property tests:** no negative account balance unless explicitly allowed; money conservation (opening + flows + growth = closing, within posting-rounding); zero-rate/zero-flow balances are invariant; zero inflation leaves real=nominal; real values deflate consistently; contribution limits never exceeded; withdrawal never exceeds available/eligible balance; fixed provider repeats; seeded provider repeats for same key and differs for distinct keys; results are independent of trial execution order/thread count.
4. **Tax tests:** bracket boundaries immediately below/at/above thresholds; filing statuses, credits/phaseouts, benefit taxation, penalties, annual contribution and RMD limits. Every tax fixture pins the tax year and data release; test data refreshes separately from calculation code.
5. **RNG parity:** define generator version, integer widths, endianness, seed expansion, counter layout, and test vectors. Assert exact raw random words across Rust native, wasm, and any secondary-language harness. For transformed floating-point returns, use a stated numeric tolerance unless the transform itself is specified as deterministic integer/fixed-point math; do not promise bit-identical log/sqrt/sin across every compiler/libm. Use statistical distribution/correlation tests in addition to deterministic vectors.
6. **Historical tests:** pinned dataset checksum/source/license, known window sequence, and hand-computed cumulative return checks. Never compare a backtest without identifying whether returns are real/nominal and include dividends/fees.
7. **Regression artifacts:** schema-versioned inputs + outputs, engine commit/build and ruleset IDs, generator version/seed, source-table IDs. Changes to a golden require an explicit reviewed reason; never update expected outputs automatically.
8. **Reporting and migrations:** independently test chart/table extractor rows and headline metric derivations against projection rows; test explainability source references; test each schema migration, failed/partial write rollback, import preview validation, and cross-tab conflict behavior.
9. **Adapter boundaries:** exercise scenario comparisons with paired paths; test that optional AI/net-worth adapters cannot mutate engine inputs/results; run the end-to-end local workflow offline and check no private data is sent over the network by default.

## Milestones (aligned to docs/features.md §4)

- **Slice 0 — pre-code gates:** resolve D-001 language and D-002 license/provenance; write an independently authored behavior/acceptance spec and identify authoritative tax/data sources. Do not scaffold executable code before these gates are approved.
- **M0 — deterministic US MVP-0:** deliver the thin usable vertical slice in the feature inventory, not just a backend. Schema/validation and monthly fixed-return engine; single-person US flow; federal tax settlement, default withdrawal order, RMD and early-withdrawal handling in the explicitly scoped supported cases; core metrics and annual table/charts; local plan save/import/export and a preparation checklist. Display real headline values and explain the tax/data version and exclusions. This is intentionally more than the earlier “tax-free core” proposal.
- **M1 — US MVP-1:** complete the prioritized US feature set: expanded contributions/matches and limits, income/debt/physical-asset cases, richer withdrawal/tax handling, Monte Carlo and historical backtest, worker progress/cancellation, percentile/path drill-down, fuller charts/tables, scenario/plan cloning, CSV/PDF export, and offline/PWA/static deployment. Keep state/local taxes, IRMAA/ACA and P2 breadth explicitly scoped rather than implying universal tax coverage.
- **M2 / M3 — unassigned in the current feature plan:** docs/features.md §4 has no separate M2/M3 slices; stochastic/backtest and the first usable UI were moved into M0/M1. Keep these labels reserved until Moalam assigns prioritized V2 work (for example true side-by-side scenario comparisons, net-worth tracker, and optional integrations). Do not make them hidden prerequisites for M0/M1.
- **M4 — Canada:** federal + province rules, RRSP/RRIF/TFSA and other Canadian account treatments, CPP/OAS, country-switch validation/defaults, and authoritative province fixtures. This remains a separate release slice and depends on licensed/source-verified data.

**Scope mismatch to resolve:** FR-004 lists US Single/MFJ as P0, while M0 is described as a single US person and UC-10 accepts a documented simplification rather than full two-person filing; conflict C-8 proposes an even-income-split couple mode before full filing. D-003 must say whether MFJ/even-split ships in M0 or M1. A household-capable schema alone does not satisfy a couple tax workflow.

## Clean-room and reference handling

The references are useful as *behavior inventories*, not code templates. Ignidash is AGPL-3.0; the inspected mjcrepeau/retirement-planner checkout had no root LICENSE file, so assume all rights reserved unless the owner supplies a license. An independent language/architecture does not by itself remove copyright obligations. If a proprietary/non-AGPL result is intended, establish a documented clean-room process and counsel-approved source/spec boundaries before relying on implementation-level details; ideally a spec author records only user-visible behaviors and independently sourced legal rules, and implementers do not access the source. If detailed source-derived behavior is required, discuss AGPL-compatible terms or obtain permission. The Apache-2.0 status and scope of any Retivo docs must be verified at the relevant files/repository; a docs license may not cover code, data, or trademarks. This is an engineering note, not legal advice.

No existing source, tests, tax tables, historical CSVs, fixtures, UI copy, or distinctive presentation should be copied into this repository absent an explicit license decision. User-facing behavior may be independently specified; legal tax calculations and third-party datasets also need their own authoritative sources and attribution.

## Scaffold checklist (after D-001 and D-002 are approved)

This is a **language-neutral directory checklist**, not permission to start implementation. Once the language/toolchain and license/provenance process are approved:

- [ ] Create the root workspace/build manifest for the selected language; use Rust crates only if D-001 confirms Rust.
- [ ] Create empty core module boundaries for domain/contracts, projection engine, return providers, jurisdiction rules/data, multi-run analysis, and reporting/result extractors. Add dependency-boundary notes; leave implementations empty.
- [ ] Create the web-adapter skeleton for plan editing, results/charts/tables, scenario comparison, local storage/migrations, import/export, locale formatting, and PWA shell. Keep optional AI and net-worth integrations as separate empty adapter boundaries.
- [ ] Create schema/contracts directories for versioned plan and scenario documents plus migration specifications; do not check in copied schemas or fixtures.
- [ ] Create empty fixture/test areas for original acceptance scenarios, tax-table provenance, RNG vectors, property/invariant tests, reporting/explainability tests, migration tests, and offline/privacy acceptance checks.
- [ ] Create documentation placeholders for architecture, decisions, methodology/provenance, and independently authored behavior requirements. Keep restricted reference research separate from implementation inputs.
- [ ] Add only build/format/lint/test placeholders and CI wiring appropriate to the approved language; no calculation logic or imported source-derived datasets in this scaffolding change.
- [ ] Re-review the scaffold against the selected license, data-source permissions, and the M0/M1 slice boundary before the first implementation PR.
