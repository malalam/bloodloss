# Feature status — FR-001 … FR-187

Live status of every requirement in [`docs/features.md`](features.md): **where** it is implemented
(file / function) and **what verifies it** (test / fixture). Kept in sync with QA's
`docs/qa/feature-status.md` (thing4, authoritative for verification results when present).

**Status key**

| Mark | Meaning |
|---|---|
| ✅ works | implemented and covered by a passing test |
| ◐ partial | part exists (usually the model / validation in `planner.core`, or a single function) — the requirement is not complete |
| ⬜ not started | no code yet, or a stub that returns a placeholder |

Last updated: commit `248f482` (README + agent guide + methodology v0). `planner.core` works and
has 7 passing tests; `planner.engine`, `planner.us` (except `rmd_start_age`, `rules_id`,
`RULES_YEAR`), `planner.ca` are stubs or empty; `packages/ui`, `packages/cli`, `apps/*`, `fixtures/`
are under construction.

**What exists in code today (summary)**

- `planner.core` — `Plan` and every entity (docs/agent-guide.md §2.4), `std.Json` derived codec,
  validation (26 rules), demo plans (`demo_us`, `minimal_plan`), result shapes (`YearRow`,
  `AccountYear`, `TaxYear`, `Projection`, `RunContext`, `Metrics`, `Phase`), money formatting and
  dollar parsing, member age arithmetic, account-kind classification and default withdrawal ages.
- `planner.engine` — `engine_version()`; `project_fixed(plan)` **stub** (returns `Projection {}`).
- `planner.us` — `RULES_YEAR = 2026`, `rules_id() = "us-federal-2026.v1"`, `rmd_start_age(birth_year)`
  (73 / 75); stubs: `rmd_divisor`, `contribution_limit`, `early_penalty_rate`, `settle`.
- `planner.ca` — empty namespace.
- `planner.ui` — in progress (thing3, not on `main` when this file was generated).
- `planner.cli` — in progress (thing4, not on `main` when this file was generated).

Rows without an override are **⬜ not started**. Owner column = package owner from
`docs/working-agreement.md`.

| FR | Pri | Requirement (short) | Owner | Where | Verified by | Status |
|---|---|---|---|---|---|---|
| FR-001 | P0 | A plan is one self-contained, schema-versioned document: country, timeline/profile, accounts, inc... | core | planner.core.Plan in packages/core/model.blood; std.json codec | core_tests.blood: "plan json roundtrip", "demo plan is valid and json-roundtrips" | ◐ model + JSON work; no engine consumes it yet |
| FR-002 | P1 | Plan management: list with status badge (In progress / Success / Failed from a fixed-returns run)... | core + ui | — | — | ⬜ not started |
| FR-003 | P0 (model) / P1 (UI) | Household/couple data model from day one: members with own birth date, retirement, planning end; ... | core | Member in model.blood; Account.owner / IncomeStream.owner (member index) | core_tests.blood: "member age", "validation catches bad input" | ◐ model only; single-member flow; couple tax workflow not started |
| FR-004 | P0 (Single) / D-003 (MFJ) | Filing status: US Single / Married Filing Jointly / Head of Household; Canada single vs "taxed as... | core | FilingStatus enum (Single, MarriedFilingJointly, HeadOfHousehold) in model.blood | — | ◐ enum + JSON only; Single is the M0 scope |
| FR-005 | P1 | Country mode US (USD) / CA (CAD): switching country asks confirmation, resets country-specific en... | core | Country enum; planner.core.account_matches_country in validate.blood | core_tests.blood: "validation catches bad input" | ◐ model + validation; country switch/reset UI pending |
| FR-006 | P1 | Defaults & templates: per-country default profile/assumptions/accounts; demo templates ("Standard... | core + ui | — | — | ⬜ not started |
| FR-007 | P2 | Net-worth tracker (optional): list of assets (typed) and liabilities with value/balance, URL, upd... | core + ui | — | — | ⬜ not started |
| FR-008 | P0 | Validation: every input validated by typed schema with field ranges and cross-field rules (e.g. c... | core | planner.core.validate in packages/core/validate.blood (26 rules, see docs/agent-guide.md §2.5) | core_tests.blood: "validation catches bad input" | ◐ core rules implemented; not every FR-008 rule yet (duplicate expense/debt/asset ids, owner bounds); UI messages pending |
| FR-009 | P0 | Privacy / local-first: all data stays on the device by default; per-plan private flag; no telemet... | core/ui | no network or telemetry code anywhere; local-first by design | — | ◐ design constraint held so far; storage/UI pending |
| FR-010 | P0 | Timeline: birth month/year (age derived from dates, not floats), life expectancy / planning end d... | core | Member.birth_year/birth_month/life_expectancy/retirement_age; Member.age_at in plan.blood | core_tests.blood: "member age" | ◐ model + age helper; engine timeline pending |
| FR-011 | P1 | Retirement trigger: (a) fixed retirement age; (b) SWR target — retire when portfolio × SWR covers... | engine (+core) | — | — | ⬜ not started |
| FR-012 | P0 | Already-retired plans work: withdrawals start today, labels read "Portfolio today / this year"; a... | engine (+core) | — | — | ⬜ not started |
| FR-013 | P1 | Per-member contribution end age and retirement date support (spouse retires first; accounts stop ... | engine (+core) | — | — | ⬜ not started |
| FR-014 | P1 | Timeline visualisation: one line marking today, retirement, plan end, saving/retired spans, incom... | engine (+core) | — | — | ⬜ not started |
| FR-020 | P0 | US account types: 401(k), Roth 401(k), 403(b), Roth 403(b), Traditional IRA, Roth IRA, Taxable br... | core | AccountKind (Savings, TaxableBrokerage, Traditional401k/403b/Ira, Hsa, Roth401k/403b/Ira) + AccountKind.tax_treatment in plan.blood | core_tests.blood: "account classification" | ✅ model + classification; engine behaviour pending |
| FR-021 | P0 | Common account fields: name, type, balance, owner (self/spouse), withdrawal start age, expected r... | core | Account fields in model.blood | — | ◐ model only (owner, withdrawal_start_age, expected_return, percent_bonds, bases); UI/engine pending |
| FR-022 | P1 | Canadian account types: RRSP, Employer RRSP, TFSA, RRIF, LIRA, LIF, FHSA, Non-registered. | core | AccountKind Rrsp, EmployerRrsp, Tfsa, Rrif, Lira, Lif, Fhsa, NonRegistered + tax_treatment | core_tests.blood: "account classification" | ✅ model + classification; engine/CA rules pending |
| FR-023 | P0 (USD/yr) / P1 (rest) | Contributions: annual dollar amount with growth rate; % of salary mode; per-account salary + rais... | core | ContributionRule / ContributionAmount (DollarAmount, PercentRemaining, Unlimited) in model.blood | — | ◐ model only; engine pending |
| FR-024 | P1 | Contribution waterfall / rules (Ignidash model): ordered rules (integer rank, drag-reorder), type... | core | ContributionRule (rank, max_balance_cents, income_id, disabled), Plan.leftover (LeftoverRule), Plan.contribution_rules | — | ◐ model only; engine pending |
| FR-025 | P1 | Employer contributions: flat % of salary (non-elective) + stacked match tiers ("100% of first 3%,... | core | EmployerFormula(flat_salary_percent, match_tiers, annual_cap_cents), MatchTier in model.blood | — | ◐ model only; engine pending |
| FR-026 | P1 | Roth 401(k) employer money goes to a generated pre-tax sub-account by default ("‹name› – employer... | engine + us | — | — | ⬜ not started |
| FR-027 | P1 | Statutory contribution limits with catch-ups, indexed by the plan's inflation assumption from the... | engine + us | — | — | ⬜ not started |
| FR-028 | P0 | Accumulation projection: year-by-year balance × (1 + r) + contributions to the effective retireme... | engine + us | — | — | ⬜ not started |
| FR-029 | P2 | Glide path: enable toggle, end time point (date or age), target bond allocation; linear interpola... | engine + us | — | — | ⬜ not started |
| FR-030 | P0 | Income stream entity: name, amount (pre-tax), frequency (one-time, yearly, quarterly, monthly, bi... | core | IncomeStream, Frequency, TimePoint in model.blood | — | ◐ model only; engine pending |
| FR-031 | P0 (wages, SS, other, tax-free) / P2 (SE, pension, rental) | Income tax treatments: wages (W-2) with required withholding %, Social Security (withholding 0/7/... | core | IncomeKind enum in model.blood | — | ◐ model only; tax treatment pending (us) |
| FR-032 | P0 | Inflation-adjusted vs fixed nominal income streams; optional end age (inclusive, ≥ start); lifelo... | core | IncomeStream.inflation_adjusted, growth_rate, end in model.blood | — | ◐ model only; engine pending |
| FR-033 | P0 (basic) / P1 (caps) | Payroll: FICA 7.65% on wages (with SS wage-base cap and 0.9% Additional Medicare on high wages in... | engine | — | — | ⬜ not started |
| FR-034 | P2 | Pensions & annuities: pension with survivor fraction; annuity with exclusion-ratio partly tax-fre... | engine | — | — | ⬜ not started |
| FR-035 | P1 (CPP/OAS) / P2 (US claiming) | Jurisdiction-calculated benefits (see FR-100..115): US Social Security benefit estimate from earn... | engine | — | — | ⬜ not started |
| FR-036 | P0 | Income pays for spending first: income streams and benefits count toward the year's spending need... | engine | — | — | ⬜ not started |
| FR-037 | P2 | Social Security claiming explorer: compare claiming ages 62–70, breakeven, present-value estimate... | engine | — | — | ⬜ not started |
| FR-040 | P0 | Expense entity: name, amount, frequency, timeframe (same time points/frequencies as income), grow... | core | Expense in model.blood | core_tests.blood: "validation catches bad input" (recurring end) | ◐ model + validation only; engine pending |
| FR-041 | P0 (SWR) / P1 (amount+steps) | Spending modes: (a) SWR — spend SWR × portfolio at retirement (pre-tax); (b) target amount — annu... | core | SpendingSettings, SpendingMode, SpendingStep in model.blood | — | ◐ model only; engine pending |
| FR-042 | P0 | Spending gross-up & shortfall: in amount mode gross up withdrawals iteratively until spending + t... | engine | — | — | ⬜ not started |
| FR-043 | P2 | Expense categories & budgeting: essential vs discretionary ("must spend" / "like to spend"), Basi... | engine | — | — | ⬜ not started |
| FR-044 | P1 (one-time) / P2 (periodic, phases) | One-time & periodic expenses: one-time (inheritances, windfalls, big purchases) and every-N-years... | engine | — | — | ⬜ not started |
| FR-045 | P2 | Healthcare costs: Medicare premiums & tiering, IRMAA surcharge (2-year MAGI lookback), ACA premiu... | engine | — | — | ⬜ not started |
| FR-046 | P2 | Charitable giving & QCDs: QCDs from IRAs (≥70½) count toward RMD, excluded from income; deductibl... | engine | — | — | ⬜ not started |
| FR-047 | P2 | Property/local taxes and deductible expenses (SALT, mortgage interest, medical expense floor → it... | engine | — | — | ⬜ not started |
| FR-048 | P1 | Savings rate per year displayed (savings ÷ income) and withdrawal rate per year (withdrawals ÷ re... | engine | — | — | ⬜ not started |
| FR-050 | P1 | Debt entity: name, balance, APR (0–40%), interest type simple/compound, compounding frequency dai... | core | Debt, InterestType, Compounding in model.blood | core_tests.blood: "validation catches bad input" (APR) | ◐ model + validation only; engine pending |
| FR-051 | P1 | Amortisation: monthly interest accrual; simple = interest carried forward, compound = capitalised... | engine | — | — | ⬜ not started |
| FR-052 | P1 | Debt in cash flow: payments are outflows reducing surplus available to contribute; debt start bal... | engine | — | — | ⬜ not started |
| FR-053 | P2 | Link debt to net-worth liability and to a physical-asset loan (see FR-060). | engine | — | — | ⬜ not started |
| FR-060 | P1 (basic) | Physical asset entity: name, type (primary residence / other), purchase price, optional current m... | core | PhysicalAsset, AssetKind, PaymentMethod in model.blood | — | ◐ model only; engine pending |
| FR-061 | P1 | Sale & tax: sale proceeds become cash, gain taxed, Section 121 exclusion only for primary residen... | core | PhysicalAsset.sale, kind (PrimaryResidence) in model.blood | — | ◐ model only; engine pending |
| FR-062 | P2/P3 | Real-estate scenarios: sell primary residence and buy/rent a new one, multiple relocations, reloc... | engine | — | — | ⬜ not started |
| FR-063 | P2 | Rental income modelling (with depreciation/passive rules simplified at first). | engine | — | — | ⬜ not started |
| FR-070 | P0 | Month-by-month simulation loop with an explicit, documented, tested order of operations: advance ... | engine | planner.engine.project_fixed in packages/engine/lib.blood | — | ⬜ STUB (returns empty Projection); order of operations specified in docs/methodology.md §2.2 |
| FR-071 | P0 | Withdrawal ordering — US: RMDs → fill the low bracket (standard deduction + top of 12%) → Roth → ... | engine + us | — | — | ⬜ planned; specified in docs/methodology.md §8.1 |
| FR-072 | P1 | Withdrawal ordering — Canada: RRIF/LIF minimums → fill top of first federal bracket (14%) → TFSA ... | engine + ca | — | — | ⬜ planned |
| FR-073 | P1 (order) / P2 (guardrails) | Configurable drawdown order / strategy: user-defined account order, proportional withdrawals, tax... | engine + us | — | — | ⬜ not started |
| FR-074 | P0 (US) | RMDs: SECURE 2.0 start age 73 (born <1960) / 75 (born ≥1960), IRS Uniform Lifetime Table (73→26.5... | us | planner.us.rmd_start_age (73 born <1960, 75 born >=1960); planner.us.rmd_divisor (stub 26.5) in packages/us/lib.blood | — | ◐ start age works; divisor/table + engine consumption pending |
| FR-075 | P1 | Canadian minimum withdrawals: RRSP/LIRA convert at 71, first minimum at 72, existing RRIF/LIF eve... | engine + us | — | — | ⬜ not started |
| FR-076 | P1 | Withdrawal start ages: per-account start age (default per type, stored only when non-default, val... | core | AccountKind.default_withdrawal_age (60 401k/403b/IRA, 65 HSA, 71 RRSP/LIRA) in plan.blood; Account.withdrawal_start_age | — | ◐ defaults only; engine pending |
| FR-077 | P0 | Cost basis & basis ordering: taxable withdrawals realise gains by pro-rata cost basis ratio; Roth... | engine + us | — | — | ⬜ not started |
| FR-078 | P0 (US 10%) / P2 (SEPP) | Penalties: 10% early-withdrawal penalty on US pre-tax withdrawals before 59½ (wherever in the ord... | us | planner.us.early_penalty_rate (stub 0.0) | — | ⬜ stub |
| FR-079 | P2 | Roth conversions: user-entered conversions and strategy modes (bracket-fill to top of a chosen br... | engine + us | — | — | ⬜ not started |
| FR-080 | P1 | Portfolio sufficiency: (a) show "portfolio at retirement / portfolio today" with real equivalent ... | engine + us | — | — | ⬜ not started |
| FR-081 | P0 | Sequencing/ordering of phases: phase each year is Accumulation / Retirement / Bankrupt (sticky SW... | engine + us | — | — | ⬜ not started |
| FR-082 | P0 | Excess income / surplus handling: repay prior shortfall from surplus first, then contribute per c... | engine + us | — | — | ⬜ not started |
| FR-090 | P0 | Federal ordinary income tax from versioned, citable bracket tables by filing status (Single, MFJ,... | us | — | — | ⬜ not started |
| FR-091 | P0 | Standard deduction (by filing status, indexed) applied before brackets, greedily to ordinary inco... | us | — | — | ⬜ not started |
| FR-092 | P2 | Itemized deductions (P2): mortgage interest, SALT cap, charitable, medical above AGI floor; max(s... | us | — | — | ⬜ not started |
| FR-093 | P0 | Long-term capital gains 0/15/20% stacked on taxable ordinary income (US), with qualified vs non-q... | us | — | — | ⬜ not started |
| FR-094 | P1 | Net Investment Income Tax 3.8% on the lesser of net investment income or MAGI above $200k/$250k/$... | us | — | — | ⬜ not started |
| FR-095 | P0 | Taxable Social Security via provisional income: 0 / 50% / up to 85% tiers; thresholds frozen (Sin... | us | — | — | ⬜ not started |
| FR-096 | P1 (FICA), P2 (SE tax) | FICA & payroll (see FR-033): 7.65% wages; wage-base cap and Additional Medicare tax 0.9% over $20... | us | — | — | ⬜ not started |
| FR-097 | P1 | Capital loss deduction capped at $3,000/yr with unlimited carry-forward, carry-over restored each... | us | — | — | ⬜ not started |
| FR-098 | P1 | Section 121 exclusion on primary residence sale applied as adjustment (see FR-061). | us | — | — | ⬜ not started |
| FR-099 | P1 (flat placeholder) / P2 (50 states) | State & local income tax: state selection with state-specific bracket/retirement-income-exemption... | us | — | — | ⬜ not started |
| FR-100 | P3 | Tax credits (child, saver's, education) with refundable/non-refundable & phase-out; AMT; estate/g... | us | — | — | ⬜ not started |
| FR-101 | P0 | Annual tax settlement with iterative convergence: withdrawals used to pay tax can themselves crea... | us | — | — | ⬜ not started |
| FR-102 | P0 | Tax reporting aggregates: annual AGI, taxable income, ordinary income, capital gains, dividends, ... | us | — | — | ⬜ not started |
| FR-103 | P1 (stream) / P2 (claiming) | Social Security benefit modelling: benefit entered at claiming age or computed from earnings; ear... | us | — | — | ⬜ not started |
| FR-104 | P2 | IRMAA (2-year lookback MAGI surcharges, bracket/tier insight), ACA premium tax credits (MAGI vs F... | us | — | — | ⬜ not started |
| FR-110 | P1 | Federal tax: indexed brackets (14 / 20.5 / 26 / 29 / 33%) with the basic personal amount as a non... | ca | — | — | ⬜ not started |
| FR-111 | P1 | Provincial/territorial tax for all 13 jurisdictions: brackets, BPAs, Ontario surtax (20%/36% tier... | ca | — | — | ⬜ not started |
| FR-112 | P1 | Capital gains inclusion at 50%, stacked on ordinary income (no separate CG brackets). | ca | — | — | ⬜ not started |
| FR-113 | P1 | RRIF/LIRA/LIF/FHSA minimum withdrawals (see FR-075). | ca | — | — | ⬜ not started |
| FR-114 | P1 | CPP: annual amount at 65, start age 60–70 (clamped), −0.6%/mo early, +0.7%/mo late, 100% taxable. | ca | — | — | ⬜ not started |
| FR-115 | P1 | OAS: amount at 65, start 65–70 (+0.6%/mo deferral), +10% from 75, recovery tax (clawback) 15% of ... | ca | — | — | ⬜ not started |
| FR-116 | P1 | Couple/splitting: "taxed as a couple" = twice the tax on half the household income; double bracke... | ca | — | — | ⬜ not started |
| FR-117 | P1 | Tax-table indexation from the tables' own year; fixed (unindexed) thresholds exactly as law. | ca | — | — | ⬜ not started |
| FR-120 | P0 | Market assumptions: nominal stock return & dividend yield, bond return & yield, cash return, infl... | core | MarketAssumptions defaults + validate (yield <= return, inflation 0..20%) | core_tests.blood: "plan json roundtrip" (defaults), "validation catches bad input" | ◐ model + validation only; engine pending |
| FR-121 | P0 (fixed) / P1 (MC + historical) | Return providers (pluggable): (a) fixed/deterministic; (b) stochastic seeded — per-asset volatili... | engine | — | — | ⬜ not started |
| FR-122 | P1 | Simulation modes: fixed returns · single stochastic · single historical · Monte Carlo stochastic ... | engine | — | — | ⬜ not started |
| FR-123 | P1 | Deterministic RNG contract: engine-independent, seeded, versioned generator; path identity indepe... | engine | — | — | ⬜ not started |
| FR-124 | P1 | Return scenarios (Conservative / Expected / Optimistic): shift every return by configurable sprea... | engine | — | — | ⬜ not started |
| FR-125 | P1 | Parallel execution: run Monte Carlo chunks in a worker pool (cores − 1), merge in a worker, progr... | engine | — | — | ⬜ not started |
| FR-126 | P2 | Editable volatility/correlation assumptions (the references hard-code them). | engine | — | — | ⬜ not started |
| FR-130 | P0 | Single-run key metrics: success, retirement age, years to retirement, portfolio at retirement, fi... | core | Metrics shape in result.blood | — | ◐ shape only; no function computes it |
| FR-131 | P1 | Multi-run metrics: probability of success (success definition stated, denominator stated), means,... | engine + ui | — | — | ⬜ not started |
| FR-132 | P0 (core 3–4 charts) / P1 (rest) | Charts (selectable views, time range 10/20/30/full, reference lines): net worth/portfolio over ti... | engine + ui | — | — | ⬜ not started |
| FR-133 | P0 (single-run yearly) / P1 (rest) | Tables: single-run year-by-year tables by category (net worth, cash flow, taxes, returns, contrib... | engine + ui | — | — | ⬜ not started |
| FR-134 | P1 | Monte Carlo exploration: sort runs by final value / retirement age / bankruptcy age / mean stock ... | engine + ui | — | — | ⬜ not started |
| FR-135 | P0 (headline "today's dollars") / P1 (full) | Real vs nominal: every figure produced in nominal dollars; real ("today's dollars") equivalent fo... | core | YearRow.inflation_index in result.blood | — | ◐ shape only |
| FR-136 | P1 | Explainability: click a key figure/headline → formula + step-by-step derivation + context; method... | engine + ui | — | — | ⬜ not started |
| FR-137 | P0 (checklist) / P1 | Warnings & callouts: life expectancy ≤ current/retirement age; portfolio runs out early with fix ... | engine + ui | — | — | ⬜ not started |
| FR-138 | P1 | Results chrome: footer disclaimer; date/dollar-basis/currency/country stamps; state the active re... | engine + ui | — | — | ⬜ not started |
| FR-140 | P1 (clone plan) / P2 (true compare) | Scenarios: create scenario variants of a plan (override facts like retirement date, spending, all... | ui + engine | — | — | ⬜ not started |
| FR-141 | P2 | Undo history: full-plan snapshot before each mutation (max ~10), undo with ⌘Z/Ctrl+Z, restore new... | ui + engine | — | — | ⬜ not started |
| FR-142 | P2 | Onboarding: first-run tour explaining dashboard / simulator / insights / resources; demo plan sho... | ui + engine | — | — | ⬜ not started |
| FR-150 | P0 | Local persistence with autosave on change, schema version + migrations, all-or-nothing multi-key ... | ui | — | — | ⬜ planned |
| FR-151 | P0 | JSON save/load: dated pretty-printed file of the whole plan + schema version + timestamp; load va... | core | std.json encode/decode of Plan; missing defaulted fields fill defaults, unknown fields ignored, required-field errors reported (docs/agent-guide.md §2.1); planner.core.validate | core_tests.blood: "plan json roundtrip", "demo plan is valid and json-roundtrips" | ◐ JSON codec + validation in core; file save/load, preview modal pending |
| FR-152 | P1 | CSV export of the active table view: RFC 4180, UTF-8 BOM, CRLF, header first, raw numbers (curren... | ui + cli | — | — | ⬜ not started |
| FR-153 | P1 | Print / Save-as-PDF report: cover, plan inputs, summary with charts, accumulation, retirement, ta... | ui + cli | — | — | ⬜ not started |
| FR-154 | P3 | Sync / sharing (not local-first): accounts, multi-device sync, view-only plan sharing with spouse... | ui + cli | — | — | ⬜ not started |
| FR-160 | P0 (planner) / P2 (rest) | Navigation & screens: dashboard/plans, planner/simulator (inputs | ui | — | — | ⬜ not started |
| FR-161 | P0 | Input editing: accordion sections with summary readouts (accounts, profile, income streams, assum... | core/ui | format_money, format_compact, format_rate, round_decimals, parse_dollars in packages/core/format.blood | core_tests.blood: "money formatting", "parse dollars" | ◐ formatting/parsing helpers work; UI pending |
| FR-162 | P0 (responsive) / P1 (polish) | Results presentation: tabs/category selector, collapsible regions, chart tooltips, responsive (st... | ui | — | — | ⬜ not started |
| FR-163 | P1 | Theme: System / Light / Dark following OS live, applied before first paint and persisted; theme-c... | ui | — | — | ⬜ not started |
| FR-164 | P1 | Accessibility: focus-trapped modals with restore, keyboard operable controls, screen-reader value... | ui | — | — | ⬜ not started |
| FR-165 | P1 | PWA / offline: installable manifest, service worker caching the app shell, network-first pages, s... | ui | — | — | ⬜ not started |
| FR-166 | P2 | Keyboard shortcuts (undo, leave drill-down), feedback drawer, help centre. | ui | — | — | ⬜ not started |
| FR-167 | P0 (static) / P1 (Docker) | Deployment: static hosting (GitHub Pages / any host with base path) and/or Docker; optional self-... | ui | — | — | ⬜ planned |
| FR-170 | P2 | AI chat per plan: streamed markdown answers grounded in plan data, key metrics and (toggleable) f... | later (not core) | — | — | ⬜ not started |
| FR-171 | P2 | AI insights: generate a streamed analysis with an optional supplemental prompt (≤250 chars) and a... | later (not core) | — | — | ⬜ not started |
| FR-172 | P2 | Cost controls: AI usage limits (daily cost, weekly/monthly budget, max insights per day), self-ho... | later (not core) | — | — | ⬜ not started |
| FR-173 | P3 | Programmatic access: local MCP server / JSON API so an external assistant can read the plan, run ... | later (not core) | — | — | ⬜ not started |
| FR-180 | P0 | Pure core: project(plan, scenario, rules, returns) and project_many(...) are deterministic and fr... | engine | core is pure (no I/O/clock/randomness); planner.engine.project_fixed stub | blood check/test; core_tests.blood | ◐ core pure; engine not implemented |
| FR-181 | P0 | Units & conventions: integer minor-unit ledger; rates as decimals; every amount declares real(bas... | core | cents/decimals/months documented in model.blood and docs/agent-guide.md §2.2 | — | ◐ conventions in model; engine rounding rules pending |
| FR-182 | P0 | Versioned rules & data provenance: jurisdiction tables carry source, year/version, units, attribu... | us | planner.us.RULES_YEAR = 2026, planner.us.rules_id() -> "us-federal-2026.v1"; RunContext.rules_id in result.blood | — | ◐ ids exist; tables + provenance per result pending |
| FR-183 | P0 | Testing: independently authored hand-checked acceptance fixtures; behavior-level parity report ag... | qa | packages/core/core_tests.blood (7 tests) | blood test packages/core -> 7 passed | ◐ core unit tests exist; fixtures/parity/invariants/rng vectors pending |
| FR-184 | P1 | Performance: a single-life monthly projection fast enough to run on every input change; 500-run M... | all | — | — | ⬜ not started |
| FR-185 | P0 | Extensibility: new jurisdiction (Canada) without touching the engine loop; new account type, inco... | lead/core | planner.us / planner.ca packages scaffolded; Plan JSON portable; AccountKind shared | blood check | ◐ scaffolding only |
| FR-186 | P0 (before code) | Clean-room / licensing gate: no copied code, tests, tables, CSVs, fixtures, copy or presentation ... | lead | LICENSE = AGPL-3.0 (commit 0dd2719); clean-room rule in docs/working-agreement.md | — | ✅ licence in repo; no copied code/tables/fixtures |
| FR-187 | P1 | UX quality bar: modern, calm, "results typeset on the page, controls float above" aesthetic; mobi... | all | — | — | ⬜ not started |
