# BloodLoss — methodology

What every number in BloodLoss means and exactly how it is computed.

This page mirrors the code: `packages/engine` (the ledger and settlement loop), `packages/us`
(United States federal rules and tables) and `packages/ca` (Canada rules and tables), with the
plan and result shapes from `packages/core` (`model.blood`, `result.blood`). It is the reference
for the "Methodology" view in the app.

> **How to read the status marks.** Each section carries a status line:
> **[implemented]** = code exists and is covered by tests (the test file is named);
> **[contract]** = the interface/types exist but the behaviour is a stub or placeholder;
> **[planned]** = specified here and in `docs/features.md`, not yet in code.
> The document is updated when the owner's code lands. Last full review: commit `0dd2719`
> (nothing in `planner.engine`/`planner.us`/`planner.ca` is implemented yet — see
> `docs/features-status.md`).

---

## 1. Conventions

**[implemented in `planner.core`]** — units; the engine that applies them is **[contract]**.

- **Money is integer cents** (`i64`, `*_cents`). No floating-point money anywhere. Rates are
  decimal fractions (`0.05` = 5%). Fields whose names contain `percent` are 0..=100 numbers
  (`percent_bonds: 20.0`), except `MatchTier.up_to_salary_percent`, which is a percentage of
  salary stated as a number (0.05 = "5% of salary").
- **Time**: the plan is simulated **month by month** on calendar dates. "Today" is
  `plan.start_year`/`start_month`; the engine never reads the clock. The horizon runs from the
  start month to the primary member's life-expectancy month
  (`Member.age_at(member, year, month)` = `year − birth_year`, minus 1 before `birth_month`).
- **Dollar basis**: every amount is declared in one of two bases — *today's dollars* (real,
  base = plan start year) or *fixed nominal*. Inflation-adjusted inputs are real; fixed inputs
  are nominal. The ledger works in nominal dollars; display converts with the inflation index
  (§4). `YearRow.inflation_index` is the cumulative CPI factor with the start year = 1.0.
- **Rates**: annual nominal assumptions are converted to **effective monthly** rates:
  `r_monthly = (1 + r_annual)^(1/12) − 1` — not `r_annual / 12`. The same compounding applies
  to inflation. (DECISIONS D-005.)
- **Rounding**: one rule everywhere — **nearest cent, ties away from zero** — applied at posting
  boundaries (each monthly transaction or balance update), never after each intermediate
  tax-bracket calculation unless the tax rule requires it. (D-005; to be locked by engine tests.)
- **Tax year**: calendar year, January–December. Tax is settled once per year at year end; months
  inside a year use provisional withholding and settle up at year close.

---

## 2. The projection (`planner.engine`)

**[contract]** — `planner.engine.project_fixed(plan: planner.core.Plan) -> planner.core.Projection`
is a stub returning an empty `Projection` (commit `0dd2719`). Everything in this section is the
specification the implementation is written against.

### 2.1 What the engine is

A pure, deterministic function of `(plan, return stream, seed)`:

- no clock, file, network, OS randomness or UI state;
- providers return monthly rates only (asset returns, yields, inflation) — they never touch
  balances or taxes;
- jurisdiction packages compute legal facts (tax, limits, RMDs, benefit amounts) — they never own
  the cash-flow loop;
- the output is a `Projection { rows: [YearRow], context: RunContext }` or a structured error; the
  engine never silently repairs an invalid plan (validate with `planner.core.validate` first).

### 2.2 Order of operations within one simulated month

The order is fixed, documented and will be tested (FR-070; the same order is reproduced in
`ARCHITECTURE.md`):

1. **Advance the month** to the calendar month being processed.
2. **Required minimum distributions** in the first month of the tax year (§8).
3. **Market returns, yields and inflation** for the month (§3).
4. **Income**: salaries, Social Security/CPP/OAS and other income streams (§6).
5. **Expenses** (§7).
6. **Physical assets** (purchase/sale events, §11).
7. **Debts** (interest accrual, payments, §11).
8. **Contributions and withdrawals** — contribution rules (§5) then withdrawals (§8, §9) to cover
   spending, tax and shortfalls.
9. **At tax-year close** (December): settle the year's taxes, apply refunds/amounts due, and
   capture the year's `YearRow` (§2.3, §10).

The engine states exactly when balances earn the month's return and when new contributions enter
the market (an implementation note in `ARCHITECTURE.md`); the rule is that a step never depends
on an earlier step's rounding in a hidden way — each posting is rounded once per §1.

### 2.3 Annual row (`YearRow`)

One `YearRow` per simulated calendar year (`packages/core/result.blood`): `year`, `age` (primary
member at year end), `phase` (`Accumulation` | `Retirement` | `Bankrupt`),
`total_balance_cents`, `accounts` (`AccountYear` per account: `balance_cents`,
`contributions_cents`, `employer_cents`, `withdrawals_cents`, `growth_cents`,
`realized_gains_cents`), `income_cents`, `expenses_cents`, `contributions_cents`,
`withdrawals_cents`, `taxes` (`TaxYear`, §10), `shortfall_cents`, `spending_target_cents`,
`inflation_index`, and the annual rates actually applied (`stock_return`, `bond_return`,
`cash_return`, `inflation`).

`Projection.context` (`RunContext`): `start_year`, `end_year`, `start_age`, `retirement_age`,
`end_age`, `rules_id` (e.g. `"us-federal-2026.v1"`, from `planner.us.rules_id()`).

### 2.4 Retirement trigger (`plan.strategy`)

**[contract]**

- `FixedAge { age }` — the primary member's retirement month is their birthday month in the year
  they reach `age`; before that the plan is in **Accumulation**, after in **Retirement**.
- `SwrTarget { rate }` — retire at the first month the portfolio × `rate` covers the year's
  spending plus debt payments ("sticky": once entered, retirement is not undone). (FR-011.)

An already-retired plan works: if the retirement age is at or below the current age, withdrawals
start immediately and the year is labelled "this year". (FR-012.)

---

## 3. Returns and inflation

**[planned]** — providers not implemented; assumptions exist in the plan (`plan.market`).

`plan.market` (`MarketAssumptions`, all nominal annual): `stock_return` 7%, `stock_yield` 1.5%,
`bond_return` 4%, `bond_yield` 3.5%, `cash_return` 3%, `inflation` 2.5% (defaults).
Validation: yield ≤ total return; inflation 0..=20%.

**Account return from allocation.** An account invests `percent_bonds`% in bonds and the rest in
stocks (0..=100). Its nominal annual return is the allocation-weighted blend of the asset
returns; an account with `expected_return` set overrides the allocation during accumulation.
`Savings` accounts ignore `percent_bonds` and earn the cash return. Yields (dividend/interest
share) are the income component; the rest is price growth.

**Effective monthly conversion.** An annual nominal rate `r` is applied as
`(1 + r)^(1/12) − 1` per month (§1). Inflation compounds the same way; `inflation_index`
multiplies by `1 + inflation_monthly` each month (start year = 1.0).

**Providers** (one versioned contract; FR-121):

| Provider | Behaviour | Status |
|---|---|---|
| Fixed (`FixedReturns`) | Every month uses the plan's constant annual assumptions converted per above | planned |
| Stochastic (`StochasticReturns` / `MonteCarloStochastic`) | Seeded draws around the plan's assumptions (per-asset expected return, volatility, correlation); the user's assumptions stay the means | planned |
| Historical (`HistoricalReturns` / `MonteCarloHistorical`) | Actual monthly observations from a licensed, attributed, checksummed dataset: metric returns, inflation, yields. Contiguous windows only, never shuffled; the sampled window is recorded in provenance; `historical_start_year` / `historical_retirement_year` override the window | planned |

**Determinism (D-006).** Randomness is engine-independent and seeded from `simulation.seed`
(1..99999): a counter-based generator keyed by `(seed, trial, month, draw domain)`, versioned.
Path identity does not depend on worker scheduling; changing the generator or its transform
increments a version recorded in provenance. Monte Carlo defaults: `simulation.sims` runs
(500 default, 1..10000). **[planned]**

---

## 4. Inflation and real dollars

**[planned]** — the fields exist (`YearRow.inflation_index`), the engine is a stub.

- The ledger is in nominal dollars. Each row records `inflation_index` = cumulative factor from
  the plan start (start = 1.0).
- **Real (today's) dollars** = nominal ÷ `inflation_index` for that year. Real aggregates deflate
  each year's amount before summing (never deflate a nominal total).
- Inflation-adjusted inputs (income/expenses with `inflation_adjusted: true`, spending in Amount
  mode) are stated in start-year dollars and their nominal value is
  `amount × inflation_index × (1 + growth)^years`.
- Fixed nominal inputs (`inflation_adjusted: false`) stay at their stated amount.

---

## 5. Contributions and employer money

**[planned]** (FR-023, FR-024, FR-025, FR-027) — model present: `ContributionRule`,
`ContributionAmount`, `EmployerFormula`, `MatchTier`; `planner.us.contribution_limit` is a stub.

**Rule model.** Contribution rules are applied in ascending `rank` order every month, from the
month's remaining surplus (income available that month after expenses, debt payments and taxes):

| `ContributionAmount` | Meaning |
|---|---|
| `DollarAmount { cents }` | an annual dollar target, contributed in monthly increments (1/12 per month, adjusted for the months remaining) |
| `PercentRemaining { percent }` | that percentage (0..=100) of the month's surplus remaining after earlier rules |
| `Unlimited` | as much as statutory limits and account caps allow |

- **`max_balance_cents`**: the rule stops contributing once the account's balance reaches the cap.
- **`income_id`**: links the rule to an income stream — percent-of-salary contributions and
  employer formulas use that salary (`Member.salary_cents` is the primary salary).
- **`disabled`**: rule skipped.
- **Leftover rule** (`plan.leftover`): what happens to surplus not claimed by any rule —
  `Save` (into an auto "Extra savings" account) or `Spend` (discretionary expense). (FR-024.)
- **Statutory limits** (US, §12): `planner.us.contribution_limit(kind, age, year, inflation_index)`
  gives the annual limit in cents, indexed from `RULES_YEAR` by the plan's cumulative inflation
  factor. Behaviour: **warn** when exceeded and project inputs as entered (conflict C-4: warnings
  by default, optional cap later). Limits include catch-ups (age 50+ and 60–63 for 401(k)/403(b),
  50+ for IRA, 55+ for HSA), HSA self/family, §415(c) total additions, mega-backdoor Roth on Roth
  401(k)/403(b), shared-limit groups. **[contract]**

**Employer formula** (`EmployerFormula`, per rule):

- `flat_salary_percent` — non-elective share of salary paid regardless of employee contributions;
- `match_tiers: [MatchTier { rate, up_to_salary_percent }]` — tiered match: each tier matches
  `rate` × employee contribution on the portion of employee contributions up to
  `up_to_salary_percent` of salary. The bound is **cumulative** (a tier "50% of next 2% after the
  first 3%" is `{ rate: 0.5, up_to_salary_percent: 0.05 }`);
- `annual_cap_cents` — optional dollar cap on the match portion per year.

Example from `planner.core.demo_us()`: `[{rate 1.0, up_to 0.03}, {rate 0.5, up_to 0.05}]` on a
$120,000 salary = 100% of the first $3,600 contributed plus 50% of the next $2,400 = $4,800
maximum match when the employee contributes at least 5% ($6,000). The engine reports the match
in `AccountYear.employer_cents`. (FR-025.)

---

## 6. Income streams

**[planned]** (FR-030–FR-036) — model present (`IncomeStream`, `Frequency`, `TimePoint`).

An income stream has `amount_cents` per payment (pre-tax), a `frequency`, a `start` and an `end`
`TimePoint`, `inflation_adjusted`, `growth_rate`, `withholding_rate`, `kind`, `owner`.

**Time points** (resolved against the primary member / plan):

| `TimePoint` | Resolves to |
|---|---|
| `Start` | the plan start month |
| `Retirement` | the primary member's retirement month (§2.4) |
| `LifeExpectancy` | the plan's last month (primary member's life-expectancy birthday month) |
| `Date { year, month }` | that calendar month |
| `Age { age }` | the primary member's birthday month in the year they turn `age` |

**Frequency → monthly amount.** Payments per year (`Frequency.payments_per_year`): `OneTime` 1,
`Yearly` 1, `Quarterly` 4, `Monthly` 12, `Biweekly` 26, `Weekly` 52. Recurring streams are
prorated across the months they cover (annual amount ÷ 12 per month; quarterly ÷ 12 or paid in
its months; biweekly/annual = 26 × payment ÷ 12; weekly = 52 × payment ÷ 12). `OneTime` pays once
in its start month. Validation requires recurring streams to have an `end`; the last payment is
before `end`.

**Growth.** Inflation-adjusted: nominal amount each year = `amount_cents × inflation_index ×
(1 + growth_rate)^years` (real growth on top of inflation). Fixed nominal: `amount_cents` every
payment.

**Kinds and tax treatment** (`IncomeKind`): `Wage` (wages, W-2, withholding honoured), `SocialSecurity`
(provisional-income taxable share, §10.3; withholding 0/7/10/12/22%), `Pension`/`Annuity`
(ordinary income), `TaxFree` (gifts, inheritances — not taxed), `OtherIncome` (ordinary),
`Rental`, `SelfEmployment`. Payroll tax (FICA) applies to wages (§10.4). `Member.salary_cents > 0`
is treated as wage income (and drives salary-linked contribution rules).

**Withholding** (`withholding_rate`, 0..=0.5) is credited against the year's tax liability in the
annual settlement (it is not a separate tax).

**Income pays for spending first**: all income counts toward the year's spending need, reducing
withdrawals instead of stacking on top. (FR-036.)

---

## 7. Expenses and spending

**[planned]** (FR-040–FR-042) — model present (`Expense`, `SpendingSettings`, `SpendingStep`).

**Expenses** (`plan.expenses`) have the same frequency/time-point/growth model as income:
`amount_cents` per payment, `start`/`end` time points, `inflation_adjusted`, `growth_rate`,
`kind` (`Essential` | `Discretionary`). Recurring expenses must have an `end`.
`YearRow.expenses_cents` sums them for the year.

**Spending goal** (`plan.spending.mode`, for the retirement phase):

| Mode | Rule |
|---|---|
| `WithdrawalRate` | spend `withdrawal_rate` × portfolio at retirement (pre-tax). Default rate 4%, validation 0 < rate ≤ 20% |
| `Amount` | spend `annual_cents` in **today's dollars, after tax** (nominal amount `annual_cents × inflation_index`), with `steps: [SpendingStep { from_age, annual_cents }]`: when the primary member reaches `from_age`, annual spending becomes that step's amount (the highest applicable step wins; steps are in today's dollars too) |

`YearRow.spending_target_cents` is the year's goal in nominal cents.

**Gross-up for tax (Amount mode; also the pre-tax conversion in WithdrawalRate mode):** the
target is after tax, so withdrawals are grossed up iteratively until
`spending + tax settled` converges within a tolerance and a maximum number of passes, with the
convergence state recorded. The tax settlement and the withdrawal that pays it are a bounded
fixed point (§10.6). (FR-042.)

**Shortfall.** If available assets plus income cannot cover the year's spending and taxes, the
unpaid amount is recorded in `YearRow.shortfall_cents`; unfunded amounts carry forward. The
**portfolio depletion age** is the age at the first year with a shortfall — `Phase.Bankrupt`.
An empty portfolio fully covered by income is not a depletion. (FR-042.)

---

## 8. Withdrawals, RMDs, cost basis

**[planned]** (FR-070–FR-078) — model present; the engine and US rules functions are stubs.

### 8.1 Withdrawal order — United States

The default strategy expresses the specified order (C-3, FR-071):

1. **RMDs** from pre-tax accounts (§8.2);
2. **Fill the low bracket** — withdraw from pre-tax to the top of the 12% bracket (standard
   deduction + 12% bracket), never more than the year's remaining need (no silent conversions);
3. **Roth**;
4. **Taxable** (selling, realizing gains only — §8.3);
5. **HSA**;
6. **More pre-tax** (above the 12% bracket);
7. **Early-access fallback** for accounts under their withdrawal age (penalty-free ones first).

**Under age 59½ variant**: savings → taxable → Roth contributions (basis only) → 401(k) → 403(b)
→ IRA → Roth earnings → HSA.

**Withdrawal availability.** An account may be withdrawn from once the primary member reaches its
`withdrawal_start_age` (default by kind, `AccountKind.default_withdrawal_age`: 60 for
401(k)/403(b)/IRA, 65 for HSA, 71 for RRSP/LIRA; `withdrawal_start_age` overrides). An account
that owes a minimum distribution is always available from the minimum's start age. (FR-076.)

### 8.2 Required minimum distributions (US)

- **Start age** (`planner.us.rmd_start_age(birth_year)` — **[implemented]**): SECURE 2.0 —
  **73** for those born before 1960, **75** for those born in 1960 or later.
- **Divisor** (`planner.us.rmd_divisor(age)` — **[contract]**, stub returns 26.5): the IRS
  Uniform Lifetime Table (IRS Publication 590-B, Table III), applied per pre-tax account to the
  prior December 31 balance, taken in the first month of the tax year. Source and table version
  are cited in `packages/us/lib.blood`; update `rules_id` if the table changes.
- RMD proceeds are ordinary income; they count toward the year's spending need first and are
  still due from accounts configured to start later. (FR-074.)

### 8.3 Cost basis and realized gains

- **Taxable accounts** (`TaxableBrokerage`, `NonRegistered`): withdrawal realizes gain by the
  **pro-rata cost-basis ratio** — gain = amount × (1 − basis / balance); basis is reduced by the
  basis share sold. `cost_basis_cents` defaults to the balance (§2.4). New contributions add to
  basis; growth does not. Realized gain is reported in `AccountYear.realized_gains_cents` and
  taxed per §10.2. (FR-077.)
- **Roth accounts**: withdrawals draw **contribution basis first** (`contribution_basis_cents`),
  then earnings; earnings are flagged for penalty before 59½. (FR-077.)
- **Pre-tax accounts**: every dollar withdrawn is ordinary income.

### 8.4 Early-withdrawal penalties

**[contract]** — `planner.us.early_penalty_rate(kind, age)` is a stub returning 0.0.

- US: **10%** additional tax on pre-tax withdrawals before 59½ (wherever in the order), **10%**
  on Roth earnings before 59½, **20%** on HSA withdrawals not for qualified medical expenses
  before 65. Per-account penalty detail; total in `TaxYear.penalties_cents` and `total_tax_cents`.
- Canada: no early-withdrawal penalties. (FR-078, FR-072.)

### 8.5 Canadian minimum withdrawals

**[planned]** (FR-075, FR-113): RRSP/LIRA convert at 71, first minimum at 72, existing RRIF/LIF
every year; percentage by age on January 1 — `1/(90 − age)` below 71, the CRA prescribed factor
table for 71–95, 20% from 95; FHSA treated as registered. Sources and table version cited in
`packages/ca`.

---

## 9. Debts and physical assets

**[planned]** (FR-050–FR-053, FR-060–FR-061) — model present (`Debt`, `PhysicalAsset`,
`PaymentMethod`).

**Debt.** `balance_cents`, `apr` (0..=40%), `interest_type` (`Simple` = interest carried forward
in arrears; `Compound` = interest capitalised), `compounding` (`Daily` | `Monthly`, required for
compound), `monthly_payment_cents`, `start` time point. Each month: accrue interest at APR ÷
compounding periods; apply the payment; stop when paid off. Payments are outflows reducing the
surplus available to contribute; the payoff estimate ("X yrs Y mo" / never if payment ≤ interest)
is a presentation detail. Debt balance is included in net worth in the displays.

**Physical asset.** `purchase_price_cents`, optional `market_value_cents`, `appreciation_rate`
(real annual appreciation, 0.03 = 3% above inflation), `purchase` and optional `sale` time points,
`payment`: `Cash` or `Loan { down_payment_cents, loan_balance_cents, apr, monthly_payment_cents }`
(down payment + loan = price; APR 0..=25%). Purchase at `purchase` (with a loan: down payment
outflow plus a monthly payment like a debt); value appreciates with inflation + real
appreciation; a sale at `sale` turns proceeds into cash and taxes the gain (Section 121 exclusion
for primary residences when it lands). (FR-061.)

---

## 10. Taxes — United States (`planner.us`)

**[contract]** — `settle(facts: TaxFacts) -> TaxResult` is a stub that echoes withholding and
early penalty only. `rules_id()` = `"us-federal-2026.v1"`, `RULES_YEAR` = 2026. Every table must
cite its published source in `packages/us/lib.blood`; the values here are described by their
structure and filled in with source names as the rules land (the owner, thing2, cites the exact
revenue procedure/publication).

### 10.1 The year's facts (`TaxFacts`) → settlement (`TaxResult`)

Inputs: `year`, `filing_status`, `wages_cents`, `pre_tax_deferrals_cents`, `withholding_cents`,
`tax_deferred_withdrawals_cents`, `other_ordinary_income_cents`,
`interest_and_nonqualified_dividends_cents`, `qualified_dividends_cents`, `social_security_cents`,
`realized_ltcg_cents`, `realized_stcg_cents`, `capital_loss_carryover_in_cents`,
`early_penalty_cents`, `state_tax_rate`, `inflation_index`.

Outputs: `gross_income_cents`, `agi_cents`, `standard_deduction_cents`, `taxable_income_cents`,
`taxable_social_security_cents`, `ordinary_taxable_income_cents`, `federal_income_tax_cents`,
`capital_gains_tax_cents`, `niit_cents`, `state_tax_cents`, `payroll_tax_cents`,
`early_penalty_cents`, `total_tax_cents`, `withholding_cents`, `net_tax_due_cents`
(`total − withholding`; positive = owed, negative = refund), `marginal_rate`, `effective_rate`,
`capital_loss_carryover_out_cents`.

### 10.2 Income tax

- **Brackets and standard deduction** by filing status (`Single`, `MarriedFilingJointly`,
  `HeadOfHousehold`), from the IRS annual inflation-adjustment revenue procedure for the tax
  year. Tables are indexed from `RULES_YEAR` (2026) by `inflation_index`
  (`(1 + inflation)^(year − RULES_YEAR)`).
- **Ordinary income** = wages (after pre-tax deferrals) + taxable pre-tax withdrawals + pensions,
  annuities and other ordinary income + interest and non-qualified dividends + taxable Social
  Security + short-term gains; AGI = gross income; `taxable_income = AGI − standard deduction`
  (≥ 0).
- **Long-term capital gains and qualified dividends** are stacked on top of ordinary taxable
  income and taxed at the 0/15/20% LTCG rate thresholds for the year.
- **NIIT**: 3.8% on the lesser of net investment income and the excess of MAGI over the
  threshold for the filing status.
- **Social Security**: the taxable share comes from **provisional income** (AGI excluding Social
  Security + tax-exempt interest + half the benefits) against the year's thresholds; the result
  is `TaxYear.ss_taxable_cents`. (FR-033, §10.3.)
- **Capital losses**: the capital loss carryover is applied (`capital_loss_carryover_in_cents`);
  deductible loss limited to $3,000/yr against ordinary income ($1,500 MFS), remainder carried
  forward in `capital_loss_carryover_out_cents`. (FR-033.)

### 10.3 Payroll (FICA)

7.65% on wages: Social Security 6.2% up to the annual wage base (indexed) and Medicare 1.45%
(all wages), with the Additional Medicare 0.9% above the high-wage threshold as a later item.
Pre-tax retirement/HSA contributions deducted above the line do not bear income tax; employer
match is not deducted from the employee's wages. Reported in `payroll_tax_cents`. (FR-033.)

### 10.4 State

Flat placeholder state tax (`plan.tax.state_tax_rate`) on ordinary income after the federal
standard deduction, reported in `state_tax_cents`; full state modules are a later slice
(FR-099). (FR-003/FR-099.)

### 10.5 Penalties and total

`total_tax_cents = federal_income_tax + capital_gains_tax + niit + state_tax + payroll_tax +
early_penalty`. `effective_rate` = total tax ÷ gross income; `marginal_rate` = the rate on the
next dollar of ordinary taxable income. `withholding_cents` is credited in `net_tax_due_cents`.
(FR-078, FR-093.)

### 10.6 Settlement in the engine

Tax-driven withdrawals and refunds are part of the year-end settlement, not a UI adjustment: tax
paid by taxable withdrawals can itself create tax due, so the engine solves the settlement as a
bounded fixed point (convergence tolerance, maximum iterations, explicit unresolved-residual
warning) and keeps the jurisdiction calculation pure. (ARCHITECTURE "Engine API".)

---

## 11. Taxes and benefits — Canada (`planner.ca`)

**[planned]** — `packages/ca` is an empty namespace today. Specification (FR-110–FR-117):

- **Federal tax** (indexed brackets and basic personal amount as a non-refundable credit at the
  lowest rate) and **provincial/territorial tax** for all 13 jurisdictions (brackets, BPAs,
  Ontario surtax, Quebec federal abatement, per-province indexation rules), from the CRA and
  the province's published tables, versioned.
- **Capital gains inclusion** at 50%, stacked on ordinary income.
- **CPP**: annual amount at 65, start age 60–70 (−0.6%/mo early, +0.7%/mo late), 100% taxable.
- **OAS**: amount at 65, start 65–70 (+0.6%/mo deferral), +10% from 75, recovery tax (clawback)
  15% of prior-year income over the indexed threshold capped at OAS, reported gross with the
  clawback separately.
- **Couple/splitting**: "taxed as a couple" = twice the tax on half the household income (an
  explicit, disclosed simplification).
- **Withdrawal order (Canada)**: RRIF/LIF minimums → fill the top of the first federal bracket →
  TFSA → non-registered (50% inclusion) → more registered → early-access fallback; no
  early-withdrawal penalties.

Exact tables, years and sources are recorded in `packages/ca/lib.blood` and will be reproduced
here with citations when the owner lands them.

---

## 12. Metrics and multi-run analysis

**[planned]** — `planner.core.Metrics` exists as a shape; no function computes it yet.

**Single-run metrics** (nominal cents unless noted): `success` (the plan funds spending through
life expectancy without a shortfall), `retirement_age`, `years_to_retirement`,
`portfolio_at_retirement_cents`, `final_balance_cents`, `bankruptcy_age` (0 if none),
`lifelong_taxes_cents`, `lifelong_penalties_cents`, `lifetime_growth_cents`,
`lifetime_contributions_cents`, `lifetime_withdrawals_cents`, `total_shortfall_cents`,
`retirement_spending_cents`. (FR-130.)

**Monte Carlo** (FR-131): probability of success with the success definition and denominator
stated; means; chance of retiring / of bankruptcy; min/max retirement and bankruptcy ages;
per-year percentile bands (P10–P90); representative paths; results independent of worker
scheduling; selected paths drillable to their full `Projection`. Parallel execution runs chunks
in a worker pool and cancels superseded runs (FR-125). **[planned]**

**Historical backtest** (FR-121c, FR-122): each run maps to a contiguous window of the dataset;
the rows report the historical year each simulated year came from; provenance lists the window.

---

## 13. Sources and verification

| Ruleset | Year / version | Source (cited in code) | Status |
|---|---|---|---|
| US federal | 2026, `us-federal-2026.v1` | IRS annual inflation-adjustment revenue procedure (brackets, standard deduction, LTCG thresholds, NIIT, FICA wage base), IRS Pub. 590-B (Uniform Lifetime Table, RMDs); exact citations live above each table in `packages/us/lib.blood` | contract (stubs) |
| Canada | — | CRA and provincial tables; `packages/ca/lib.blood` | planned |
| Historical market data | — | To be selected; licensed, attributed, checksummed (D-007) | planned |

Verification (FR-183, QA-owned): independently authored hand-checked acceptance fixtures, tax
bracket-boundary tests pinned to the table year, invariant/property tests (no negative balances,
conservation, determinism, limits), RNG raw-word vectors, dataset checksums. See
`docs/features-status.md` for which FRs are verified.
