# Boldin (former NewRetirement) — feature benchmark

**Source:** public marketing site (`boldin.com`), Help Center collections (`help.boldin.com/en/`), release notes (`boldin.com/retirement/release-notes/`), captured 2026‑12‑27. Boldin is **closed source and commercial** (NewRetirement, Inc.). This page is a *behavior benchmark only*: nothing here may be copied (code, wording, data); it exists so our feature list aims at the right level of product completeness.

## 1. Positioning

DIY + advisor-assisted retirement & financial planning: "panoramic" model of taxes, Social Security, real estate, healthcare, LTC, debt, goals, budget. A 4‑step loop: get organized → see where you stand (forecast, insights, coach alerts, Planner Score) → explore what‑ifs (scenarios, opportunities/optimizations) → keep it updated. Boldin AI answers questions over your actual plan + uploaded documents. PlannerPlus tier: up to 10 scenarios, Roth Conversion Explorer, Investments, Vault, plan sharing.

## 2. Feature taxonomy (from Help Center collections)

**Assets & Debts (56 articles)** — accounts (tax-deferred, Roth, taxable, HSA, annuities? etc.), account linking, employer stock/equity comp, investments today/future.

**Home & Real Estate (17)** — primary residence, selling & buying, multiple relocations, relocate to a property you already own, sell & rent, keep former home as rental, reverse mortgage, refinance, pay off mortgage early, planned home improvement, sale & capital gains, rental income.

**Expenses (24)** — Basic vs Detailed budgeter, "Must Spend" vs "Like to Spend", annual/monthly/quarterly frequencies, one-time expenses, periodic (every‑N‑years) expenses (in progress), phases of expenses, phases into CCRC (continuing care), education expenses, HSA‑funded healthcare, Medicare assumptions/premium levels/itemizing/delayed enrollment/IRMAA, long‑term‑care assumptions (CareScout data), property & local taxes, deductible expenses, charitable giving, QCDs.

**Income (10)** — wages, bonuses, payroll deductions, retirement income, pension, annuity, VA disability compensation, business‑owner income, employer stock/equity compensation, NIIT calc notes.

**Social Security (11)** — benefit entry, Social Security Explorer (claiming optimization), spousal benefits, survivor benefits, claiming strategies for married couples, early retirement & SS, disability, earnings test/penalty, Social Security Fairness Act (WEP/GPO).

**Debts (2 + more under Assets)** — student loans, mortgages, credit cards; lump‑sum payments; debt paydown strategies.

**Money Flows (6)** — excess income handling, Boldin withdrawal strategies, proportional withdrawal strategy, moving money in/around the plan, AI‑assisted withdrawal & tax strategy exploration.

**Roth Conversions (16)** — Roth Conversion Explorer + technical details, strategies: tax‑bracket limit, IRMAA bracket limit, lowest lifetime tax liability, highest estate value, NPV comparison, manual Roth conversions.

**Scenarios (3)** — up to 10 scenarios, what is shared among scenarios, create & compare side‑by‑side.

**Insights Library (20)** — Lifetime Income Projection chart, net savings drawdowns, savings balances, contributions & investment returns, surplus/gap chart, taxes chart, withdrawals per year, income & expenses, cashflow identification, pessimistic projection, chance of success chart/report.

**Planner Operations & Overview (23)** — assumptions (inflation, appreciation), funding expenses, **withdrawal order**, taxes, state income tax exclusions, Monte Carlo simulation, chance of success, loss of a spouse assumptions, RMD timing, RMDs, and more.

**New Features / Release notes (2026)** — Boldin AI (beta), plan sharing (view‑only invite), concentration risk insight, fund fee insights, tax diversification insights, Document Vault (AES‑256, XLSX/CSV parsing by AI), IRMAA insight with tier income ranges, NIIT, 10% early‑withdrawal penalty, Planner Score, Investments: Future (risk tolerance survey, strategies side‑by‑side), dark mode / custom dashboard / drag‑drop / periodic expenses (in progress), annual federal value refresh (2027 values arrive Jan 1), state tax updates.

**Other** — Designer/Enterprise (advisor) offering, developer APIs (`developers.boldin.com`), coaches/classes/community, calculators (Simple, Roth Conversion, Lifetime Annuity).

## 3. What Boldin has that Ignidash / mjcrepeau do not

| Capability | Boldin | Ignidash | mjcrepeau |
|---|---|---|---|
| Real estate lifecycle (sell/buy/relocate/rent/refi/reverse mortgage) | ✅ | partial (physical assets) | — |
| Rental income, business income, equity comp, VA disability | ✅ | — | — |
| Annuities (incl. Lifetime Annuity calc), pensions | ✅ | disabled | pension stream (100% taxable) |
| Social Security spousal/survivor/disability/earnings test + claiming explorer | ✅ | — | — |
| Roth Conversion Explorer (multiple named strategies, NPV) | ✅ | roadmap | — |
| IRMAA, ACA/healthcare detail, Medicare itemization, LTC, CCRC | ✅ | roadmap | — |
| State income tax (all states, exclusions) | ✅ | roadmap | flat rate only |
| Itemized deductions, QCDs, charitable, deductible expenses | ✅ | roadmap | — |
| Scenarios (up to 10) compare | ✅ | placeholder | return scenarios only |
| Insurance/risk profile, Investments analysis (fund fees, concentration, tax diversification) | ✅ | — | — |
| Document Vault + AI over documents | ✅ | — | — |
| "Chance of success", Monte Carlo, Insights library | ✅ | ✅ | — |
| Planner Score / coach alerts / recommendations | ✅ | — | callouts |
| Sponsor/enterprise, coaching, plan sharing, dev APIs | ✅ | self-host/Docker | static web |

## 4. Flat benchmark list (BOLD)

BOLD-001: Panoramic plan covering accounts, income, expenses, real estate, debt, healthcare, goals.
BOLD-002: Guided 4-step workflow (organize → forecast → what-if → track) with Planner Score / completeness nudges.
BOLD-003: Basic and Detailed budgeters; "Must Spend" vs "Like to Spend" essential/discretionary split.
BOLD-004: One-time, annual, monthly, quarterly and periodic (every-N-years) expenses; expense phases; CCRC transition.
BOLD-005: Education expenses and HSA-funded healthcare expenses.
BOLD-006: Medicare premium levels, delayed enrollment, itemized Medicare, IRMAA insight with tier income ranges.
BOLD-007: Long-term-care cost assumptions (third-party survey data) and funding source modelling.
BOLD-008: Property/local taxes as expenses; deductible expenses.
BOLD-009: Charitable giving and QCDs.
BOLD-010: Income types: wages, bonus, payroll deductions, pension, annuity, VA disability, business owner, equity compensation.
BOLD-011: Social Security benefit entry plus Explorer optimizing claiming age(s); spousal, survivor, disability, earnings test, WEP/GPO Fairness Act handling.
BOLD-012: Married-couple claiming strategies and survivor modelling ("loss of a spouse" assumptions).
BOLD-013: Primary residence lifecycle: sell & buy, sell & rent, multiple relocations, relocate to owned property, keep home as rental.
BOLD-014: Reverse mortgage, refinance, early mortgage payoff, home improvement plans.
BOLD-015: Real estate sale capital gains and rental income.
BOLD-016: Non-mortgage debts with lump-sum payments and paydown strategies.
BOLD-017: Money-flow rules: excess income handling, withdrawal strategies, proportional withdrawals, explicit money moves.
BOLD-018: Withdrawal order documented and tax-aware; funding expenses from the right accounts.
BOLD-019: Roth Conversion Explorer with strategies (tax-bracket limit, IRMAA bracket limit, lowest lifetime tax, highest estate value, NPV comparison) and manual conversions.
BOLD-020: Taxes: federal brackets, state taxes + state exclusions, itemized vs standard, NIIT, 10% early withdrawal penalty, annual federal value refresh.
BOLD-021: Monte Carlo simulation and "chance of success" report/chart; pessimistic projection.
BOLD-022: Insights Library charts: Lifetime Income Projection, net savings drawdowns, savings balances, contributions vs returns, surplus/gap, taxes, withdrawals, income & expenses.
BOLD-023: Up to 10 scenarios with shared base data and side-by-side comparison.
BOLD-024: Boldin AI Q&A grounded in plan data (+ optional full results), and AI-assisted strategy exploration.
BOLD-025: Document Vault (encrypted) with AI parsing of uploaded PDFs/spreadsheets.
BOLD-026: Investments Today: fund fees, concentration risk, tax diversification insights; Investments Future: risk tolerance survey + strategies side-by-side.
BOLD-027: Plan sharing (view-only invites) and advisor/enterprise tooling/developer API.
BOLD-028: Progress/monitoring: keep plan updated, real-time monitoring, coach alerts, recommendations on opportunities/errors.

## 5. Implication for our scope

Boldin defines the *commercial ceiling*. Ignidash + mjcrepeau together cover **all of the deterministic core** (accounts, contributions, taxes US/CA, withdrawal order, RMDs, Monte Carlo, historical backtest, outputs, local-first UX) but **not** Boldin's breadth (real estate lifecycle, pensions/annuities/SS claiming, Roth conversion optimization, IRMAA/ACA, state taxes, scenarios compare, AI over documents). Our unified list (`docs/features.md`) therefore marks those as P2/P3 roadmap items — present in the benchmark, absent from both open-source references.
