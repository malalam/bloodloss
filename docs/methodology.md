# BloodLoss — methodology

What every number in BloodLoss means and exactly how it is computed.

This page mirrors the code: `packages/engine` (the monthly ledger and settlement loop, fixed-return
provider, metrics), `packages/us` (United States federal rules and tables) and `packages/ca`
(Canada rules and tables), with the plan and result shapes from `packages/core` (`model.blood`,
`result.blood`). It is the reference for the "Methodology" view in the app.

> **How to read the status marks.** Each section carries a status line:
> **[implemented]** = code exists and is covered by passing tests (the test file is named);
> **[contract]** = the interface/types exist but the behaviour is a stub or placeholder;
> **[planned]** = specified here and in `docs/features.md`, not yet in code.
> Last review: commit `98bb41a` (engine: opt-in Medicare/IRMAA + ACA credit, MultiSummary
> country/province) on QA `e1d7e94`; `us-federal-2026.v1`, `ca-2026.v1`. `blood check` ok;
> `blood test` → **396 picked: 396 passed, 0 failed, 0 skipped** at `eb86ee2` (household: core 15, engine 104, us 56, ca 35, qa 86, cli 36, ui 64).
> Engine version **0.0.1**. CSV export labels are country-aware (Canada `Net Income (cents)` /
> `Provincial Tax (cents)`).
> Implemented: `planner.core` (Province + Canada member fields incl. `ss_*`, `GlidePath`,
> `WithdrawalStrategy`, `RothConversion`, `Account.contribution_end_age` /
> `employer_contributions_roth`, `TaxSettings.prior_year_income_cents` / `income_splitting` /
> `aca_benchmark_premium_cents` / `aca_family_size`, `Plan.include_medicare` /
> `include_aca_credit`, YearRow `savings_rate`/`withdrawal_rate`/`cpp_cents`/`oas_cents`/
> `roth_conversion_cents`/`limit_breaches`/`medicare_premium_cents`, `TaxYear.aca_credit_cents`,
> `RunContext.province`), `planner.us` (US federal + age-65+ add-on, NIIT, Roth conversion
> field, US SS benefit formulas, IRMAA + ACA helpers), `planner.ca`, `planner.engine` (US +
> Canada, FixedAge + SwrTarget, glide path, strategies, Roth employer sub-account, Roth
> conversions, limit breaches, US SS benefits, opt-in Medicare/ACA, tax reserve,
> fixed/stochastic/Monte Carlo, scenarios, settlement notes, `preprocess_plan`, `analyze`),
> `planner.cli`, `planner.ui` + `apps/native` + `apps/web`, QA fixtures + oracles (all green).
> Not implemented: historical provider (rejected), physical assets, `withdrawal_start_age`
> enforcement, multi-member households (spouse_65_plus always false), LTC costs, UI toggles for
> Medicare/ACA, worker pool/progress — see §2.6 and `docs/features-status.md`.

---

## 1. Conventions

**[implemented in `planner.core` and `planner.engine`]** — `money.blood` holds the rounding and
rate helpers.

- **Money is integer cents** (`i64`, `*_cents`). No floating-point money anywhere; rates are
  floating-point decimals (`0.05` = 5%). Fields whose names contain `percent` are 0..=100 numbers
  (`percent_bonds: 20.0`), **including** `MatchTier.up_to_salary_percent` and
  `EmployerFormula.flat_salary_percent` (see §5 — the engine divides them by 100).
- **Time**: the plan is simulated **month by month** on calendar months. "Today" is
  `plan.start_year`/`start_month`; the engine never reads the clock. A calendar month is the
  absolute index `year × 12 + (month − 1)` (`money.abs_month`).
- **Dollar basis**: every amount is declared in one of two bases — *today's dollars* (real, base =
  plan start year) or *fixed nominal*. Inflation-adjusted inputs are real; fixed inputs are
  nominal. The ledger works in nominal dollars; display converts with the inflation index (§4).
- **Rates**: annual nominal assumptions are converted to **effective monthly** rates
  `r_monthly = (1 + r_annual)^(1/12) − 1` (`money.to_monthly`) — not `r_annual / 12`. The same
  compounding applies to inflation.
- **Rounding**: nearest cent, ties away from zero (`money.round_cents`), applied at posting
  boundaries: each account's monthly growth posting, each stream's monthly amount, each tax
  calculation's total. (D-005.)
- **Tax year**: calendar year, January–December. Tax is settled on the last simulated month of the
  calendar year (December, or the plan's final month) — §10.12.

---

## 2. The projection engine (`planner.engine`)

**[implemented — M0 + M1]** — `packages/engine/lib.blood`, `sim.blood`, `returns.blood`,
`money.blood`, `rng.blood`, `mc.blood`; `engine_tests.blood`, `mc_tests.blood` (hand-computed
tests + RNG raw-word vectors). Deterministic; US federal rules via `planner.us`.

### 2.1 What the engine is and its API

A pure, deterministic function of `(plan, return path)` (plus `seed`/`trial` for the stochastic
path):

- no clock, file, network, OS randomness or UI state;
- providers emit monthly `MonthReturns` (annualised nominal assumptions per asset class and
  inflation) only — they never touch balances or taxes; the stochastic draw comes from a
  versioned counter-based RNG (§12.1);
- jurisdiction rules (`planner.us.settle` and the limit/RMD/penalty functions) compute legal facts
  only — they never own the cash-flow loop;
- the output is a `Projection { rows: [YearRow], context: RunContext }` (or a rejected empty one,
  below); nothing is silently repaired or silently empty.

| Function | Behaviour |
|---|---|
| `engine_version() -> str` | `"0.2.0"` |
| `project_fixed(plan) -> Projection` | Flat path of the plan's own `plan.market` assumptions for `plan_months(plan)` months. **Fixed-provider gate**: only `simulation.mode == FixedReturns` runs (plus historical modes, which are then rejected); `StochasticReturns` / `MonteCarloStochastic` are rejected as `mode-mismatch:use-stochastic-entry` (call `project_single` / `project_many` instead) — never silently shown as fixed. A rejected plan returns an empty projection whose `context.rules_id` names the rejection (below) |
| `project_single(plan) -> Projection` | Dispatches on `plan.simulation.mode`: `FixedReturns` → `project_fixed`; `StochasticReturns` → one seeded stochastic trial (trial 0, `plan.simulation.seed`); `MonteCarloStochastic` / `MonteCarloHistorical` → rejected `mode-mismatch:use-project-many`; `HistoricalReturns` → rejected `unsupported-simulation-mode:historical` |
| `project_fixed_detailed(plan) -> DetailedProjection` | The same, plus one `SettlementNote { year, passes, residual_cents }` per tax year (FR-101 diagnostics, §10.12) |
| `project_with_rates(plan, rates: Vec<MonthReturns>) -> Projection fails { EngineError }` | The same loop over any prepared monthly path; fails with `UnsupportedCountry`, `UnsupportedMode` or `ShortRatePath { need, got }` |
| `project_with_rates_detailed(plan, rates) -> DetailedProjection fails { EngineError }` | Same + settlement notes |
| `project_stochastic(plan, seed, trial) -> Projection` | One stochastic trial (§12.1) |
| `project_stochastic_detailed(plan, seed, trial) -> DetailedProjection` | One stochastic trial + settlement notes |
| `project_many(plan, sims, seed) -> MultiSummary` | Monte Carlo batch summary (§12.2) |
| `analyze(plan, projection) -> Metrics` | Key numbers for one projection (§2.5) |
| `plan_months(plan) -> u64` | Number of simulated months (§2.2) |
| `unsupported_reason(plan) -> Option<str>` / `unsupported_mode(plan) -> Option<str>` | Why the plan cannot be projected (Canada, historical mode) before projecting |
| `rejection_tag(plan) -> str`, `rejected_projection(plan, why)` | The tag and empty projection used for rejected plans |
| `RNG_VERSION: u32` | `1` (in `rng.blood`) |

**Both countries are implemented** (engine `a20c746`): `country = Us` settles with `planner.us`
(`rules_id = "us-federal-2026.v1"`) and `country = Ca` with `planner.ca` (`rules_id =
"ca-2026.v1"`). `unsupported_reason(plan)` now equals `unsupported_mode(plan)` — only the
simulation modes without a provider are rejected.

**Rejected plans (never a plausible empty run):** a plan with `simulation.mode`
`HistoricalReturns` or `MonteCarloHistorical` is rejected until a licensed dataset exists.
`project_fixed` / `project_single` / `project_stochastic` return an empty projection whose
`context.rules_id` is the rejection tag: `"unsupported-simulation-mode:historical"`,
`"mode-mismatch:use-stochastic-entry"` (stochastic plan passed to `project_fixed`),
`"mode-mismatch:use-project-many"` (Monte Carlo plan passed to `project_single`), or
`"rejected:short-rate-path"`. `project_with_rates` fails with the typed `EngineError`
(`UnsupportedMode` / `ShortRatePath { need, got }`; the `UnsupportedCountry` variant remains in
the enum but is no longer raised); `project_many` returns `runs = 0` with `provider =
"rejected:<rejection_tag>"`. (Note: `project_fixed`'s mode gate currently runs only when
`country == .Us` — a CA plan carrying a stochastic mode is not gated there; reported to the
engine owner.)

### 2.2 Timeline and retirement trigger **[implemented]**

- Birth month of the primary member (`members[0]`): `birth_abs`. Plan start: `start_abs`.
  `end_abs = birth_abs + life_expectancy × 12` (the member's life-expectancy birthday month).
- `n_months = max(0, end_abs − start_abs)` — the plan starts at the plan start month and ends
  **before** the life-expectancy month. A plan starting at/after life expectancy simulates 0
  months (empty projection).
- Ages are whole years: `age = (abs − birth_abs) / 12` (0 before birth). The annual row's `age`
  is the age at December of that calendar year. `RunContext` carries `start_age`, `end_age` (age
  at `end_abs − 1`) and `retirement_age` = `max(start_age, FixedAge age)` (so an already-retired
  plan reports its current age).
- **Retirement is sticky once entered** (commit `c1c9299`):
  - `FixedAge { age }`: the month the primary member's age reaches `age` (`retire_abs = birth_abs
    + age × 12`, used by the `Retirement` time point and by spending steps);
  - `SwrTarget { rate }` (FR-011): the **first month** `swr_trigger` holds — `portfolio × rate ≥
    annual need`, where `annual need` = the `SpendingSettings` target for that age (Amount mode:
    `step_amount(age) × cpi`; WithdrawalRate mode: `withdrawal_rate × current portfolio`) +
    active expense entities annualised (monthly slice × 12; a `OneTime` expense counts its single
    payment in its month) + 12 × monthly payment of every active debt with balance > 0. Rate ≤ 0
    never triggers.
  - On the trigger the engine records the `retired_age` (the age attained in that month) and the
    retirement-year opening portfolio/CPI. `RunContext.retirement_age` = the actual retirement
    age for `SwrTarget` — and `end_age + 1` when the trigger was never met (so the run does not
    count as retired and `analyze.success` is false); for `FixedAge` it is the effective fixed
    age (`max(start_age, age)`).
- Only `members[0]` is simulated; `owner` fields are carried but not interpreted (M0).

### 2.2a Multi-member households (`af9344d`, `b590ae9`, `72da1f6`) **[implemented]**

A plan holds up to **two** modelled household members: `members[0]` the primary and
`members[1]` the spouse / partner. `validate` rejects more (`members`: "At most two members are
supported (primary and spouse)") and the engine ignores any further entries. Each `Member`
carries `name`, `birth_year`, `birth_month`, `retirement_age`, `life_expectancy`, `salary_cents`,
`salary_growth_rate`, plus the per-country benefit fields (`province` — household-level, read
from `members[0]` — `cpp_amount_at_65_cents` / `cpp_start_age`,
`oas_amount_at_65_cents` / `oas_start_age`; `ss_amount_at_fra_cents` / `ss_claim_age` /
`ss_benefit_kind`).

- **Ages and horizon**: each member's age at an absolute month is measured from their own birth
  year/month (`member_age_at_abs`). The simulation runs to the **latest modelled member's life
  expectancy** (`end_abs = max(primary_end_abs, spouse_end_abs)`); rows continue past the
  primary's life expectancy, and `YearRow.age` stays the **primary's** age. `TimePoint.LifeExpectancy`
  / `.Retirement` / `.Age` refer to the **primary**; the retirement phase and the spending target
  start at the primary's retirement; the withdrawal order and age checks (59½ early-penalty
  convention, 60+ retirement order) use the primary's age. `Lifelong` income streams (no end)
  run to the household horizon — `IncomeStream.owner` does not change lifetime logic.
- **Work and salary**: the primary works until the strategy retires (`st.retired`, §2.2); a
  spouse works until their **own `retirement_age`** and while alive (`abs < member_end_abs`), so a
  working spouse keeps earning — and their accounts keep attracting contributions — after the
  primary has retired. Each member's salary uses the same monthly proration, year inflation and
  real-raise rule (§5.1). Each member's **salary and benefits stop at that member's
  `life_expectancy`**.
- **Benefits**: US Social Security and Canada CPP/OAS are computed **per member** from that
  member's own fields (claim-age adjustment, monthly proration, indexation; CPP/OAS 75+ bump and
  OAS clawback inputs unchanged), each stopping at that member's own life expectancy. A `Spouse`
  Social Security benefit is entered as the gross spousal amount; a dual-entitlement offset
  against the member's own worker benefit is **not** modelled.
- **RMDs / RRIF minimums** use the **account owner's** age: `Account.owner == 1` (spouse) uses
  `members[1]`'s age and birth year when a second member exists; everything else (owner 0,
  unknown owners, the auto Extra savings bucket and generated employer sub-accounts) belongs to
  the primary (§8.3, §8.5).
- **US taxes**: `TaxFacts.spouse_wages_cents` is the spouse's gross wages (before pre-tax
  deferrals) and counts **only on a joint return** (MFJ; ignored for Single/HOH). `settle` taxes
  the **combined** wages and income on the filing status's brackets and standard deduction —
  including `spouse_65_plus` in the age-65+ additional deduction when `members[1]` is 65+ that
  year (MFJ 2026: $1,650 each for `filer_65_plus` and `spouse_65_plus`, $3,300 when both are 65+;
  `filer_65_plus` = primary 65+ in the tax year). Canada's age amounts likewise use the members'
  65+ flags (couple even-split still `TaxSettings.income_splitting`; no payroll tax in `planner.ca`). `pre_tax_deferrals_cents` is the **household total** (both spouses) reducing combined
  taxable wages. Payroll tax (`payroll_tax_household_cents(wages, spouse_wages, status, idx)`)
  applies 6.2% Social Security up to the wage base **per person** (IRC 3121(a)(1)), 1.45%
  Medicare on all wages, and 0.9% Additional Medicare on the **combined** Medicare wages above
  the filing-status threshold ($250k MFJ, $200k Single/HOH; IRC 3101(b)(2)(A), Form 8959 Part II).
- **Contribution rules**: a rule runs while the **owner of its account is working** — `Account.owner`
  1 = spouse → until the spouse's `retirement_age`; 0 = primary → until the strategy retirement.
  Employer flat % / match formulas use the **owner's** salary; limits are checked against the
  **account owner's** annualized wages (`owner_wages_ytd`: primary wages for owner 0, spouse wages
  for owner 1); catch-up limits and the Canada 18% earned-income cap use the **owner's** age/wages.
  `Account.contribution_end_age` remains the **primary's** age (§5.2).
- **Chart parts**: a spouse's salary is reported as its own income part `salary_spouse`
  (`income:salary_spouse`, label "Spouse salary") next to the primary's `salary`.
- **Simplifications (documented, by design)**: **no automatic survivor benefit step-up** — the
  survivor keeps only their own benefit (model extra streams for more); retirement **spending is
  unchanged after a death**; the **filing status is unchanged** (a surviving spouse keeps the
  plan's filing status); no dual-entitlement offset; one shared household spending target;
  `IncomeStream.owner` is not used for lifetime logic (streams run to the household horizon);
  `TimePoint.LifeExpectancy`/`.Retirement`/`.Age` and age-based withdrawal checks refer to the
  primary.
- **Income presets (`72da1f6`)**: **Add inheritance / windfall** = one-time `TaxFree` stream at
  `Age 65`, $50,000 (5,000,000 cents), inflation-adjusted; **Add supportive income** = yearly
  `TaxFree` stream from `Start`, $12,000/yr (1,200,000 cents), inflation-adjusted. Both are
  ordinary editable income streams afterwards (§6).

### 2.3 Order of operations within one simulated month **[implemented]**

Fixed, documented and tested (FR-070):

1. **Calendar month** — `abs = start_abs + t`, `year`, `month`, `age`. In the first month of a
   calendar year (January, or the plan's first month) snapshot the opening portfolio
   (`year_start_bal`), the CPI (`year_start_cpi`) and, when `Plan.include_medicare` is on, the
   year's Medicare premium (computed from the 2-year-prior AGI).
2. **Retirement transition** — if not yet retired and `age >= ret_age`: set retired, record
   `port_ret = year_start_bal` (portfolio at the start of the retirement year) and
   `cpi_ret = year_start_cpi`.
3. **RMDs** — in the first month of a tax year (`first_of_year`), if the member's age in that
   calendar year (`year − birth_year`) reaches `planner.us.rmd_start_age(birth_year)`: for every
   enabled **pre-tax** account with a balance, `rmd = round(balance / rmd_divisor(age_year))`,
   withdrawn and added to the month's cash. (The RMD is a withdrawal: ordinary income, counts
   toward spending first; leftover goes through the leftover rule.)
4. **Market returns and yields** — every enabled account grows (`apply_returns`, §3).
5. **Income** — salary while working (§5.1), then every enabled income stream (§6).
6. **Expenses** — enabled expense streams, the retirement spending target while retired (§7),
   and (US opt-in) the monthly Medicare premium when `Plan.include_medicare` is on.
7. **Debts** — monthly interest accrual and payment (§9).
8. **Surplus or deficit** — if cash > 0: first repay carried shortfall (`shortfall_carry`); then
   (not retired) run the contribution waterfall in rank order, and the remaining surplus is held
   in the year's **tax reserve**; if retired, all post-spending cash goes into the tax reserve.
   The reserve earns **no return** and is not an account balance. If cash < 0: raise the need
   through the withdrawal order (§8); anything not raised is recorded as the year's shortfall and
   carried forward (`shortfall_carry`).
9. **Annual return products** — multiply the year-to-date return products (`yr_stock`,
   `yr_bond`, `yr_cash`, `yr_infl`). On the last month of the tax year (December or the plan's
   final month): **Roth conversions** first (US, `Plan.roth_conversions` — moved pre-tax → Roth
   at the start of settlement), then tax settlement (the reserve pays the year's tax first —
   §10.12), leftover routing of whatever reserve remains, row capture, **the inflation step**
   (`cpi *= 1 + that year's inflation`) and the yearly resets (§2.4, §10.12).

Contribution rules run **only while not retired**; withdrawals during a pre-retirement deficit
use the early-access order (§8).

### 2.4 Annual row capture (`YearRow`) **[implemented]**

At the last month of each tax year (after settlement) one `YearRow` is recorded:

| Field | Meaning (exact definition in `packages/core/result.blood`) |
|---|---|
| `year` | calendar year |
| `age` | primary member's age at December of that year |
| `phase` | `Bankrupt` when the year ends with total balance ≤ 0 **and** a shortfall > 0 (sticky); else `Retirement` if retired by the end of the year; else `Accumulation` |
| `total_balance_cents` | sum of every enabled account's ending balance (incl. the auto "Extra savings" bucket when used); nominal cents |
| `accounts` | one `AccountYear` per enabled account (`account` follows `preprocess_plan(plan).accounts` — plan accounts then generated Roth-employer sub-accounts; the auto Extra savings bucket, if used, has `account == preprocess_plan(plan).accounts.len()`, last — `92579ef`): `balance_cents`, `contributions_cents`, `employer_cents`, `withdrawals_cents`, `growth_cents`, `realized_gains_cents` |
| `income_cents` | cash income received in the year = salary while working + income streams (gross, before withholding). **Excludes RMDs and portfolio withdrawals** |
| `expenses_cents` | outflows = expense entities + the retirement spending target + debt payments + leftover money spent under the `Spend` leftover rule |
| `contributions_cents` | money added to accounts = employee contributions + employer contributions + leftover saved (`Save` leftover, including RMD proceeds routed there) + converted-in Roth amounts (FR-079) — D5 |
| `withdrawals_cents` | all portfolio withdrawals = spending / RMD / RRIF-minimum / tax-payment withdrawals and Roth conversions out of pre-tax (accumulation years show ~0 withdrawals when income covers the tax, because the tax reserve pays first — §10.12) |
| `taxes` | the settled tax year (`TaxYear`, §10.10; includes `aca_credit_cents` — the refundable ACA premium tax credit, `98bb41a`) |
| `medicare_premium_cents` | US: Medicare Part B + Part D premiums charged this year when `Plan.include_medicare` is on (`98bb41a`); charged monthly as an expense (in `expenses_cents`) |
| `shortfall_cents` | spending (and unpaid tax beyond the $1 settlement tolerance) that no income or portfolio could fund this year |
| `spending_target_cents` | the `SpendingSettings` target accrued in the year (nominal; 0 during accumulation) |
| `cpp_cents`, `oas_cents` | Canada: CPP and OAS benefits received this year (before recovery tax), included in `income_cents` (`91dd617`) |
| `roth_conversion_cents` | US: amount moved pre-tax → Roth this year (FR-079, `bcc843b`); also included in the source account's withdrawals and the destination account's contributions |
| `limit_breaches` | `Vec<LimitBreach { account_id, limit_kind, limit_cents, contributed_cents }>` — contribution-limit overages per statutory group this year (FR-027/137, `87c30fd`); empty when all within limits. `LimitKind`: US `ElectiveDeferral` (402(g)), `Ira`, `Hsa`; CA `Rrsp`, `Tfsa`, `Fhsa`. Employee contributions only (employer money excluded); the plan's inputs are never truncated (warn only) |
| `cpp_cents`, `oas_cents` | Canada: CPP and OAS benefits received this year (before recovery tax), included in `income_cents` (`91dd617`) |
| `roth_conversion_cents` | US: amount moved pre-tax → Roth this year (FR-079, `bcc843b`); also included in the source account's withdrawals and the destination account's contributions |
| `limit_breaches` | `Vec<LimitBreach { account_id, limit_kind, limit_cents, contributed_cents }>` — contribution-limit overages per statutory group this year (FR-027/137, `87c30fd`); empty when all within limits. `LimitKind`: US `ElectiveDeferral` (402(g)), `Ira`, `Hsa`; CA `Rrsp`, `Tfsa`, `Fhsa`. Employee contributions only (employer money excluded); the plan's inputs are never truncated (warn only) |
| `cpp_cents`, `oas_cents` | Canada: CPP and OAS benefits received this year (before recovery tax), included in `income_cents` (`91dd617`) |
| `roth_conversion_cents` | US: amount moved pre-tax → Roth this year (FR-079, `bcc843b`); also included in the source account's withdrawals and the destination account's contributions |
| `limit_breaches` | `Vec<LimitBreach { account_id, limit_kind, limit_cents, contributed_cents }>` — contribution-limit overages per statutory group this year (FR-027/137, `87c30fd`); empty when all within limits. `LimitKind`: US `ElectiveDeferral` (402(g)), `Ira`, `Hsa`; CA `Rrsp`, `Tfsa`, `Fhsa`. Employee contributions only (employer money excluded); the plan's inputs are never truncated (warn only) |
| `savings_rate` | `contributions_cents / income_cents` (0 when income is 0) — FR-048 |
| `withdrawal_rate` | `withdrawals_cents / reconstructed opening portfolio` where opening = closing − contributions − growth + withdrawals; 0 when that opening ≤ 0 — FR-048 |
| `cpp_cents`, `oas_cents` | Canada: CPP and OAS benefits received this year (before recovery tax), included in `income_cents` (`91dd617`) |
| `roth_conversion_cents` | US: amount moved pre-tax → Roth this year (FR-079, `bcc843b`); also included in the source account's withdrawals and the destination account's contributions |
| `limit_breaches` | `Vec<LimitBreach { account_id, limit_kind, limit_cents, contributed_cents }>` — contribution-limit overages per statutory group this year (FR-027/137, `87c30fd`); empty when all within limits. `LimitKind`: US `ElectiveDeferral` (402(g)), `Ira`, `Hsa`; CA `Rrsp`, `Tfsa`, `Fhsa`. Employee contributions only (employer money excluded); the plan's inputs are never truncated (warn only) |
| `cpp_cents`, `oas_cents` | Canada: CPP and OAS benefits received this year (before recovery tax), included in `income_cents` (`91dd617`) |
| `roth_conversion_cents` | US: amount moved pre-tax → Roth this year (FR-079, `bcc843b`); also included in the source account's withdrawals and the destination account's contributions |
| `limit_breaches` | `Vec<LimitBreach { account_id, limit_kind, limit_cents, contributed_cents }>` — contribution-limit overages per statutory group this year (FR-027/137, `87c30fd`); empty when all within limits. `LimitKind`: US `ElectiveDeferral` (402(g)), `Ira`, `Hsa`; CA `Rrsp`, `Tfsa`, `Fhsa`. Employee contributions only (employer money excluded); the plan's inputs are never truncated (warn only) |
| `cpp_cents`, `oas_cents` | Canada: CPP and OAS benefits received this year (before recovery tax), included in `income_cents` (`91dd617`) |
| `roth_conversion_cents` | US: amount moved pre-tax → Roth this year (FR-079, `bcc843b`); also included in the source account's withdrawals and the destination account's contributions |
| `limit_breaches` | `Vec<LimitBreach { account_id, limit_kind, limit_cents, contributed_cents }>` — contribution-limit overages per statutory group this year (FR-027/137, `87c30fd`); empty when all within limits. `LimitKind`: US `ElectiveDeferral` (402(g)), `Ira`, `Hsa`; CA `Rrsp`, `Tfsa`, `Fhsa`. Employee contributions only (employer money excluded); the plan's inputs are never truncated (warn only) |
| `savings_rate` | `contributions_cents / income_cents` (0 when income is 0) — FR-048 |
| `withdrawal_rate` | `withdrawals_cents / reconstructed opening portfolio` where opening = closing − contributions − growth + withdrawals; 0 when that opening ≤ 0 — FR-048 |
| `inflation_index` | cumulative CPI factor since the plan start (1.0 at the start year, `(1 + inflation)^years` at each year end) |
| `stock_return`, `bond_return`, `cash_return`, `inflation` | realised annual rates for the year (compounded from the monthly path) |

`Projection.context` (`RunContext`): `start_year`, `end_year` (last row's year), `start_age`,
`retirement_age` (effective), `end_age`, `rules_id` (`planner.us.rules_id()` for US; for a
rejected plan the rejection tag: `"unsupported-country:ca"`, `"unsupported-simulation-mode"`,
`"rejected:short-rate-path"`; all-zero ages, no rows).

### 2.5 Key metrics: `analyze(plan, projection) -> Metrics` **[implemented]**

| Metric | Definition |
|---|---|
| `success` | the plan reaches the retirement age (`retirement_age <= end_age`) and `total_shortfall == 0` — every year's spending was funded. Spending the portfolio down to exactly zero by the end of the horizon is still a success (a `Bankrupt` row implies a shortfall, so it fails) |
| `retirement_age` | `context.retirement_age` |
| `years_to_retirement` | `max(0, retirement_age − start_age)` |
| `portfolio_at_retirement_cents` | total balance at the **start** of the calendar year in which retirement begins — i.e. the year-end balance of the last `Accumulation` row, or (when the plan starts already retired) the sum of opening balances of the non-disabled accounts. The same baseline `WithdrawalRate` spending uses |
| `final_balance_cents` | last row's `total_balance_cents` |
| `bankruptcy_age` | age of the first `Bankrupt` row (0 = none) |
| `lifelong_taxes_cents` | Σ `taxes.total_tax_cents` |
| `lifelong_penalties_cents` | Σ `taxes.penalties_cents` |
| `lifetime_growth_cents` | Σ `AccountYear.growth_cents` |
| `lifetime_contributions_cents` | Σ `contributions_cents` |
| `lifetime_withdrawals_cents` | Σ `withdrawals_cents` |
| `total_shortfall_cents` | Σ `shortfall_cents` |
| `retirement_spending_cents` | Σ `spending_target_cents` over every **non-`Accumulation`** row (retirement and bankrupt years alike — funded or not; unfunded amounts show up in `shortfall_cents`) |

> **CLI metrics:** `planner.cli.metrics_of(plan, projection)` now delegates to
> `planner.engine.analyze` (commit `66044eb`), so the CLI and the UI report the same metric
> definitions. Two CLI tests were still red at `7f5d656` ("metrics_of agrees with the hand-worked
> sample", "validate: broken JSON and broken fields give clear errors") — see §13.

### 2.6 Scope and known limitations

True as of commit `db99a8e` (documented in the code):

- **Returns**: fixed (`project_fixed`), single stochastic (`project_single` /
  `project_stochastic`) and Monte Carlo (`project_many`, CLI `planner.cli mc`) are implemented.
  **Historical modes are rejected** (no licensed dataset). `project_fixed` rejects stochastic
  modes (mode gate, §2.1); the UI routes Fixed returns → `project_fixed`, Stochastic →
  `project_stochastic` trial 0, Monte Carlo → `project_many` with the plan's `simulation.sims` /
  `simulation.seed`; the CLI `mc` defaults to the same plan values (`project_many` takes them as
  arguments).
- **Countries**: United States (`planner.us`) **and Canada (`planner.ca`)** are wired into the
  engine (`a20c746`, §11.2). The shipped UI still offers the US only (badge "US federal rules
  only in this build", no country switch/reset) — a Canada plan runs through the engine/CLI.
- **Rejected plans**: historical modes only ([`#`] above).
- **Physical assets are not simulated** (purchases, sales, appreciation, loans on property, §121).
- **Debts**: monthly interest is capitalised for both `Simple` and `Compound` interest types
  (§9).
- **Self-employment income** is ordinary income without self-employment tax; rental income is
  ordinary income (no depreciation).
- **Roth 401(k)/403(b) employer money** goes to a generated pre-tax sub-account (FR-026,
  `6f26f86`) unless `employer_contributions_roth = true`.
- **`withdrawal_start_age` is not enforced** — all accounts are available to the withdrawal order
  at any age (only tax character/penalties depend on age); note `contribution_end_age` (FR-013)
  and `withdrawal_strategy` (FR-073) are implemented.
- **`SwrTarget`** is implemented (sticky trigger, §2.2). **Multiple members** are modelled up to
  two (§2.2a): per-member salary until own retirement, per-member SS/CPP/OAS stopping at life
  expectancy, account-owner RMD/RRIF ages, US `spouse_wages_cents` (MFJ) and `spouse_65_plus`,
  horizon = later life expectancy. Simplifications: no survivor benefit step-up, spending
  unchanged after a death, filing status unchanged, no dual-entitlement offset.
- **Yields**: the plan's `stock_yield` is taxed as qualified dividends on taxable accounts;
  `bond_yield` and cash interest are interest / non-qualified dividends. The balance still grows
  by the full total return and reinvested dividends do not increase `cost_basis_cents`.
- **Monte Carlo** is sequential (no worker pool / progress / cancellation), keeps no per-run
  ledgers for drill-down, and uses fixed volatility/correlation constants (§12.1; FR-126).

---

## 3. Returns and inflation

**[implemented — fixed provider]** — `apply_returns` in `sim.blood`, `returns.blood`.

`plan.market` (`MarketAssumptions`, nominal annual, defaults): `stock_return` 7%, `stock_yield`
1.5%, `bond_return` 4%, `bond_yield` 3.5%, `cash_return` 3%, `inflation` 2.5%. Validation: yield ≤
total return; inflation 0..=20%.

**Glide path (FR-029, commit `9801865`)** — `Plan.glide_path: Option<GlidePath { target_bond_percent,
end_age }>` (validate: target 0..=100, end_age 18..=110). When set, each account's bond share for
calendar year `age_year` is **linearly interpolated from the account's `percent_bonds` at the plan
start age to `target_bond_percent` at `end_age`** (`t = clamp((age_year − start_age)/(end_age −
start_age), 0, 1)`; the target holds from `end_age` on; an `end_age` at or before the start age
applies the target from the first year). `Savings` accounts ignore it and earn the cash return.
(The commit notes it was held locally pending lead OK; D-010 lists glide path as V2/P2.)

**Glide path (FR-029, commit `9801865`)** — `Plan.glide_path: Option<GlidePath { target_bond_percent,
end_age }>` (validate: target 0..=100, end_age 18..=110). When set, each account's bond share for
calendar year `age_year` is **linearly interpolated from the account's `percent_bonds` at the plan
start age to `target_bond_percent` at `end_age`** (`t = clamp((age_year − start_age)/(end_age −
start_age), 0, 1)`; the target holds from `end_age` on; an `end_age` at or before the start age
applies the target from the first year). `Savings` accounts ignore it and earn the cash return.
(The commit notes it was held locally pending lead OK; D-010 lists glide path as V2/P2.)

Each month every enabled account's balance `bal` grows as follows:

- **Cash (`Savings`)**: earns the cash return: `growth = round(bal × monthly(cash_return))`; the
  same amount is recorded as taxable **interest** (`interest_and_nonqualified_dividends_cents`).
- **Other accounts**: bond share `pb = clamp(percent_bonds / 100, 0, 1)`, stock share `1 − pb`.
  Annual return `r = pb × bond_return + (1 − pb) × stock_return`; if the account has
  `expected_return = Some(e)` **and** the household is in accumulation, `r = e` instead (the
  override is ignored in retirement). `growth = round(bal × monthly(r))`, added to the balance and
  recorded in `AccountYear.growth_cents`.
- **Taxable accounts** also recognise taxable yield income each month: `interest +=
  round(bal × pb × monthly(bond_yield))` and `qualified_dividends += round(bal × (1 − pb) ×
  monthly(stock_yield))`. Yields inside pre-tax, Roth and HSA accounts are not taxed until
  withdrawn. (The balance still grows by the full return — see §2.6.)

**Inflation**: `cpi` starts at 1.0 and is stepped **once per calendar year** at year end
(`cpi *= 1 + rs.inflation`, where `rs.inflation` is that year's annual inflation; for the fixed
provider this gives `cpi = (1 + inflation)^(years since start)`). Within a year every payment
uses the year-start `cpi`. The row's `inflation_index` is `cpi` after the step. Monthly returns
still compound monthly (`(1 + r)^(1/12) − 1`); the row's realised annual return is the product
of the year's monthly factors minus 1.

**Providers.** A provider emits one `MonthReturns` per simulated month (annualised nominal
assumptions for stock return/yield, bond return/yield, cash return, inflation); the engine
converts each to monthly rates and blends by account allocation.

| Provider | Behaviour | Status |
|---|---|---|
| Fixed (`FixedReturns`) | One `MonthReturns` from `plan.market` repeated for every month (`fixed_rate_path`) | **implemented** |
| Stochastic (`StochasticReturns` / `MonteCarloStochastic`) | Per calendar year, one correlated lognormal draw around the plan's assumptions from the Philox4x32-10 RNG (§12.1); the drawn annual assumptions are repeated for that year's months | **implemented** (`project_stochastic`, `project_many`) |
| Historical (`HistoricalReturns` / `MonteCarloHistorical`) | Actual monthly observations from a licensed, attributed, checksummed dataset; contiguous windows only, never shuffled; window recorded in provenance; `historical_start_year` / `historical_retirement_year` overrides | **rejected** until a dataset is licensed (`unsupported_mode`, §2.1) |

**Determinism (D-006)** — the engine is deterministic for the same `(plan, path)` and for the
same `(plan, seed, trial)`: tested ("determinism", "stochastic projection determinism",
"project_many summary", QA invariants "seeded Monte Carlo is repeatable for the same seed and
differs across seeds"). The generator is counter-based and versioned (§12.1); path identity does
not depend on scheduling order.

**Return scenarios — Conservative / Expected / Optimistic (FR-124) [implemented, commit
`998f328`]** (`packages/engine/returns.blood`): a **view-only** shift of the plan's return
assumptions — nothing is stored in the plan; the caller applies it to a copy before projecting
(fixed, stochastic and Monte Carlo alike; not yet a UI switch).

- `ReturnScenario { Conservative, Expected, Optimistic }`; `DEFAULT_SCENARIO_SPREAD = 0.02`
  (2 percentage points).
- `scenario_shift(scenario, conservative_spread, optimistic_spread)` = `−conservative_spread` /
  `0` / `+optimistic_spread` (separate spreads for the two directions, both defaulting to 2 pts).
- `with_return_scenario(plan, scenario, conservative_spread, optimistic_spread) -> Plan` (a
  copy): `stock_return`, `bond_return`, `cash_return` each move by the shift, **floored at
  −99%**; `stock_yield` / `bond_yield` are capped at `max(shifted return, 0)` and floored at 0
  (a yield stays a share of the total return); `inflation` is unchanged.
- `with_default_scenario(plan, scenario)` uses the default spreads; `project_scenario(plan,
  scenario)` = `project_single(with_default_scenario(plan, scenario))`; `scenario_label(scenario)`
  gives the label for exports/provenance ("Conservative" / "Expected" / "Optimistic").
  **Exports (FR-124, `3e993b1`):** the UI switch shows the scenario in its caption and footer;
  the CLI applies `--scenario conservative|expected|optimistic` to `run` (text, `--json`,
  `--csv`) and `export-csv` via `with_default_scenario`, the `run` text header shows `scenario
  <label>`, and the CSV metadata block carries `# scenario: <label>` directly after `# rules_id`.
  (The spread itself, ±2.0 pts default, is documented, not stamped as a number.)

**Return scenarios — Conservative / Expected / Optimistic (FR-124) [implemented, commit
`998f328`]** (`packages/engine/returns.blood`): a **view-only** shift of the plan's return
assumptions — nothing is stored in the plan; the caller applies it to a copy before projecting
(fixed, stochastic and Monte Carlo alike; not yet a UI switch).

- `ReturnScenario { Conservative, Expected, Optimistic }`; `DEFAULT_SCENARIO_SPREAD = 0.02`
  (2 percentage points).
- `scenario_shift(scenario, conservative_spread, optimistic_spread)` = `−conservative_spread` /
  `0` / `+optimistic_spread` (separate spreads for the two directions, both defaulting to 2 pts).
- `with_return_scenario(plan, scenario, conservative_spread, optimistic_spread) -> Plan` (a
  copy): `stock_return`, `bond_return`, `cash_return` each move by the shift, **floored at
  −99%**; `stock_yield` / `bond_yield` are capped at `max(shifted return, 0)` and floored at 0
  (a yield stays a share of the total return); `inflation` is unchanged.
- `with_default_scenario(plan, scenario)` uses the default spreads; `project_scenario(plan,
  scenario)` = `project_single(with_default_scenario(plan, scenario))`; `scenario_label(scenario)`
  gives the label for exports/provenance ("Conservative" / "Expected" / "Optimistic").

**Return scenarios — Conservative / Expected / Optimistic (FR-124) [implemented, commit
`998f328`]** (`packages/engine/returns.blood`): a **view-only** shift of the plan's return
assumptions — nothing is stored in the plan; the caller applies it to a copy before projecting
(fixed, stochastic and Monte Carlo alike; not yet a UI switch).

- `ReturnScenario { Conservative, Expected, Optimistic }`; `DEFAULT_SCENARIO_SPREAD = 0.02`
  (2 percentage points).
- `scenario_shift(scenario, conservative_spread, optimistic_spread)` = `−conservative_spread` /
  `0` / `+optimistic_spread` (separate spreads for the two directions, both defaulting to 2 pts).
- `with_return_scenario(plan, scenario, conservative_spread, optimistic_spread) -> Plan` (a
  copy): `stock_return`, `bond_return`, `cash_return` each move by the shift, **floored at
  −99%**; `stock_yield` / `bond_yield` are capped at `max(shifted return, 0)` and floored at 0
  (a yield stays a share of the total return); `inflation` is unchanged.
- `with_default_scenario(plan, scenario)` uses the default spreads; `project_scenario(plan,
  scenario)` = `project_single(with_default_scenario(plan, scenario))`; `scenario_label(scenario)`
  gives the label for exports/provenance ("Conservative" / "Expected" / "Optimistic").

---

## 4. Inflation and real dollars

**[implemented]** — fields and deflation helper exist; the ledger is nominal.

- The ledger is in nominal dollars. Each row records `inflation_index` = cumulative CPI factor
  from the plan start (start = 1.0), stepped yearly: `(1 + inflation)^(years since start)`.
- **Real (today's) dollars** = nominal ÷ that year's `inflation_index` (`planner.cli.real_cents`;
  the CLI report shows today's-dollar lines for portfolio at retirement and final balance).
- Today's-dollar amounts (salary, `inflation_adjusted` streams, Amount-mode spending, `DollarAmount`
  contributions) are inflated **once per calendar year** by the year's CPI factor
  `(1 + inflation)^(year − start_year)` and compounded real `growth_rate` by the same
  `year − start_year` power — not month-by-month.
- Fixed nominal inputs (`inflation_adjusted: false`) stay at their stated amount.

---

## 5. Contributions and employer money

**[implemented — M0]** — `run_contributions`, `apply_leftover`, `monthly_salary` in `sim.blood`
(FR-023/024/025 basic; limits only as below).

### 5.1 Salary

The primary member's **salary for calendar month `month` of `year`** (0 when retired, no member,
or `salary_cents <= 0`): annual nominal `A = round(salary_cents × cpi × (1 + salary_growth_rate)^(year − start_year))`,
paid as the annual-exact slice `monthly_slice(A, month − 1) = round(A×(m)/12) − round(A×(m−1)/12)`
(so a full calendar year sums to exactly `A`). It is added to cash, to `wages_cents` (taxed as
wages, §10) and to `income_cents`.

### 5.2 Rule model

Contribution rules run each month in ascending `rank` order (ties: declaration order) against
`cash` — the month's remaining surplus after expenses, debt payments and carried-shortfall
repayment — **only while not retired**. Each rule targets the first enabled account whose id
equals `account_id`. Disabled rules and rules whose account is missing are skipped.

| `ContributionAmount` | Monthly employee target |
|---|---|
| `DollarAmount { cents }` | `monthly_slice(round(cents × cpi), month − 1)` — an annual target in today's dollars, inflated by the year's CPI and paid as annual-exact monthly slices (a full calendar year sums to exactly the annual target) |
| `PercentRemaining { percent }` | `round(remaining surplus × percent / 100)` (percent clamped 0..=100) |
| `Unlimited` | `max(0, contribution_limit(kind, age, year, tax_infl) − contributions so far this year in the kind's shared-limit group)` — `planner.us.contribution_limit` for US, `planner.ca.contribution_limit` for CA (`limit_group(country, kind)`). US groups: 1 = 402(g) elective deferrals (Traditional/Roth 401(k) and 403(b)); 2 = IRA (Traditional + Roth); 3 = HSA. **CA groups**: 1 = RRSP/Employer RRSP, 2 = TFSA, 3 = FHSA. Kinds with no statutory limit (taxable, cash, …) are bounded only by the remaining surplus. *Only this mode respects statutory limits.* **Canada RRSP**: the room is also capped at **18% of earned income** — approximated by the year-to-date wages annualised from the months elapsed: `min(limit, round(0.18 × YTD wages × 12 / months))` |

Then capped: by the remaining cash, by `max_balance_cents` (`desired ≤ max(0, cap − balance)`),
and by `income_id` when set — the rule's cumulative contributions this year may not exceed the
cumulative amount received this year from that income stream (`incomes_ytd[income] − rules_ytd[rule]`).
**Contribution end age (FR-013, `6f26f86`)**: `Account.contribution_end_age` — once the primary
member's whole-year age at the contribution month reaches this age, employee and employer
contributions to that account stop together (validated 18..=110; default null = continue while
employed).

The employee amount is added to the account balance, `contributions_cents`, and the rule's YTD
total. For pre-tax and HSA accounts the contribution is also added to
`TaxFacts.pre_tax_deferrals_cents` (reduces income tax, **not** FICA — §10.4). For Roth and
taxable accounts the contribution increases the account's basis (Roth contribution basis /
taxable cost basis).

### 5.3 Employer formula

Paid only while not retired and monthly salary > 0, on a rule with `employer: Some(f)`:

- **Non-elective**: `flat_salary_percent`% of the monthly salary — `round(salary_month ×
  flat_salary_percent / 100)`.
- **Tiered match** on the month's employee contribution: with `er = employee contribution ÷
  monthly salary`, for each tier `MatchTier { rate, up_to_salary_percent }` the matched fraction
  is `(clamp(er, prev_bound, bound) − prev_bound) × rate`, where `bound = up_to_salary_percent /
  100` and bounds are cumulative in list order. Employer match = `round(salary_month × Σ
  fractions)`.
- **`annual_cap_cents`**: the match portion is limited to `cap − employer_ytd[rule]` per calendar
  year.

**Roth 401(k)/403(b) employer money (FR-026, `6f26f86`)**: unless
`Account.employer_contributions_roth = true`, employer contributions to a Roth 401(k)/Roth 403(b)
land in a **generated pre-tax sub-account** — id `<account id>~employer`, name `<name> - employer
(pre-tax)` — appended in the expanded plan **after** the original accounts and the auto Extra
savings bucket (`plan.accounts.len()`); the sub-account is taxed on withdrawal and is
**RMD-eligible**; `planner.engine.preprocess_plan(plan)` exposes the expanded account list.
Row account indices: `preprocess_plan(plan).accounts` first (plan accounts, then generated
Roth-employer sub-accounts), then the auto Extra savings bucket last (`account ==
preprocess_plan(plan).accounts.len()`; clarified `92579ef`). With `employer_contributions_roth = true` the employer money stays in the Roth
account. Otherwise employer money is added to the same account as the employee's (balance,
`AccountYear.employer_cents`, `YearRow.contributions_cents`); it adds to the cost basis only for
taxable accounts.

> **Units:** `up_to_salary_percent` and `flat_salary_percent` are **percent points** — 6.0 means
> "6% of salary" — because the engine divides them by 100. `planner.core.demo_us()` and the UI
> demo use this convention (3.0/5.0 and 6.0).

### 5.4 Leftover rule

Cash not claimed by any rule (or all cash when retired) goes through `plan.leftover`:

- `Save`: into the first enabled `Savings` account, or — if there is none — into an automatic
  **"Extra savings" bucket** (last slot — `account == preprocess_plan(plan).accounts.len()`; a `Savings`-like account that appears in
  `YearRow.accounts` with `account = accounts.len()` only once it has been used). Saved leftover
  counts in `YearRow.contributions_cents` (employee + employer + leftover saved — D5, resolved in
  engine `16da60e`; e.g. the employer-match fixture pins 8,838,000c/yr = 10,000 deferral + 7,000
  match + 71,380 net leftover).
- `Spend`: counted as discretionary spending (`expenses_cents`).

Statutory limit warnings (FR-027 "warn when exceeded") and `§415(c)`/shared-limit checks are
**not implemented in the engine**; the limit functions exist in `planner.us` (§10.8).

---

## 6. Income streams

**[implemented — M0]** — `step_month` steps 5, `stream_month_amount`, `resolve_tp` in `sim.blood`.

An income stream is active from `start_abs = resolve_tp(start)` (inclusive) to the first month
**at or after** its end: `end_abs = resolve_tp(end)` if `end` is set, otherwise `end_abs =
plan end + 1` (lifelong). The last payment is before `end`. Disabled streams are skipped.

**Time points** (`resolve_tp`):

| `TimePoint` | Absolute month |
|---|---|
| `Start` | plan start month |
| `Retirement` | `birth_abs + retirement_age × 12` (the strategy's fixed age) |
| `LifeExpectancy` | `birth_abs + life_expectancy × 12` (plan end; payments stop there) |
| `Date { year, month }` | that calendar month |
| `Age { age }` | `birth_abs + age × 12` (primary member's birthday month in the year they turn that age) |

**Monthly amount** (`stream_month_amount`): periodic streams are **annual-exact**: the annual
nominal amount `A = round(amount_cents × payments_per_year × factor)` is sliced across the
calendar year's months by `monthly_slice(A, month − 1) = round(A×m/12) − round(A×(m−1)/12)`, so
a full calendar year of payments sums to exactly `A` and a stream that starts or stops mid-year
is paid only for its active months.

- `OneTime`: the full `amount_cents × factor` once, only in the stream's first active month; 0
  otherwise.
- Other frequencies: `payments_per_year` is Yearly 1, Quarterly 4, Monthly 12, Biweekly 26,
  Weekly 52 (a weekly payment is 52/12 of it per month, sliced annually).
- **Growth** `factor`: if `inflation_adjusted`, `cpi × (1 + growth_rate)^(year − start_year)`
  (inflated once per year; real growth compounded yearly); if false, `1.0` (never changes).

Every amount is added to cash, `income_cents` and the stream's YTD total (used by the `income_id`
cap on contribution rules, §5.2), and classified for tax by `kind`:

| `IncomeKind` | Tax classification (M0) |
|---|---|
| `Wage` | `wages_cents` (income tax + FICA) |
| `SocialSecurity` | `social_security_cents` (gross; taxable share via provisional income, §10.2) |
| `TaxFree` | not taxed |
| `Pension`, `Annuity`, `OtherIncome`, `Rental`, `SelfEmployment` | `other_ordinary_income_cents` (fully ordinary; no SE tax, no depreciation) |

**Withholding**: each payment credits `withholding += round(amount × withholding_rate)` when
`withholding_rate > 0`. Withholding is credited against the year's tax at settlement (it is not
a separate tax).

**Income pays for spending first**: all income enters the month's cash, so it reduces the need to
withdraw (FR-036).

---

## 7. Expenses and spending

**[implemented — M0]** — `step_month` step 6, `spending_monthly`, `step_amount` in `sim.blood`.

**Expense streams** (`plan.expenses`) use the same time points, active window, frequency
proration and growth formula as income (§6): annual-exact monthly slices of
`amount × payments_per_year × factor` (or once for `OneTime`), with `factor = cpi ×
(1 + growth)^(year − start_year)` when `inflation_adjusted` (else 1.0). Total added to
`expenses_cents` and subtracted from cash.

**Retirement spending target** (`plan.spending`, only while retired; 0 in accumulation) — the
annual target `A` is prorated across the year's months with `monthly_slice(A, month − 1)`:

| Mode | Annual target `A` (nominal) |
|---|---|
| `WithdrawalRate` | `round(withdrawal_rate × port_ret × (cpi / cpi_ret))` — `port_ret` is the portfolio at the **start of the calendar year retirement begins**, `cpi_ret` that year's opening CPI, so the target is fixed in real terms and grows with CPI |
| `Amount` | `round(real_annual × cpi)` where `real_annual` comes from `step_amount` |

**Spending steps** (`step_amount`): steps with `from_age <= retirement_age` are ignored. Among
the remaining steps, the one with the greatest `from_age <= current age` wins (ties: the later
step in the list); with none reached the base `annual_cents` applies. Amounts are today's
dollars (after tax).

The target is added to `expenses_cents` and to `spending_target_cents` and subtracted from
cash. If cash goes negative, withdrawals fund the shortfall (§8); anything still unfunded becomes
`shortfall_cents` and is carried forward (`shortfall_carry`), repaid from the next month's
surplus. **Gross-up for tax**: the target is after tax, so the annual tax settlement withdraws
more when tax is due, iterating until it converges (§10.12). **Bankruptcy**: when, after
settlement, total balance ≤ 0 and there is a shortfall (this year's or carried), the plan is
marked bankrupt (`Phase.Bankrupt`, sticky); `bankruptcy_age` is the age of the first
`Bankrupt` row. An empty portfolio covered by income with no shortfall is not bankrupt.

---

## 8. Withdrawals, RMDs, cost basis, penalties

**[implemented — M0 US]** — `take`, `take_group`, `take_kind`, `take_roth_basis`,
`take_everything`, `fund_need`, `bracket_fill_room` in `sim.blood`; limits/RMD/penalty rates from
`planner.us`.

### 8.1 Which order applies

*(Bracket-fill note, `c1d45a1`: the room is now solved to the cent with a cent-exact bisection on
the country's `settle`.)*

**Configurable strategy (FR-073, commit `6f26f86`)**: `plan.withdrawal_strategy`
(`WithdrawalStrategy`, default `Default` = the country order below). Mandatory minimums (RMDs /
RRIF minimums) are always taken first whatever the strategy. The alternatives for discretionary
needs:
- `TaxDeferredFirst`: pre-tax/registered → tax-free → taxable → cash → HSA → rest;
- `TaxableFirst`: cash → taxable (pro-rata gains) → pre-tax/registered → tax-free → HSA → rest;
- `RothFirst`: tax-free (Roth/TFSA) → pre-tax/registered → taxable → cash → HSA → rest;
- `Proportional`: every enabled account contributes `round(need × balance / total)` by balance
  (any rounding remainder is drawn in account order);
- `Custom { order: Vec<str> }`: the listed account ids in order first, then any remaining account
  in account order (validated: ids must exist, no duplicates).
**Only `Default` bracket-fills** — the other strategies draw in their fixed order without the
low-bracket fill. RMD / RRIF minimums always come first whatever the strategy. The UI has a
"Withdrawal order in retirement" selector (§ user guide).

**Canada (`country = Ca`, FR-072, commit `a20c746`)** — `Default` order used for every deficit
(no early penalties anywhere): RRIF/LIF minimums and RRSP minimums were taken at the start of the tax year
(§8.3); then **fill the top of the first federal bracket (14%)** with registered withdrawals
(bracket-fill bisection on `planner.ca.settle`'s federal bracket rate ≤ 14%, never more than the
need) → **TFSA** → **non-registered and cash** → **remaining registered** → anything left.

**United States** — `order_for(age, retired)`: **Retirement order** when `retired && age >= 60`
(integer age 60+ stands for "59½ passed"); otherwise the **Early-access order** (also used for
pre-retirement deficits). "Age" is the member's whole-year age in that month.

**Retirement order** (FR-071):

1. **Bracket fill** from pre-tax — the largest pre-tax withdrawal (up to the need) that keeps the
   top ordinary marginal rate at or below 12% as reported by `planner.us.settle`. Solved by
   bisection on `settle` with $1 resolution (≤ 60 iterations), adding the candidate to the
   year-to-date tax-deferred withdrawals. Never withdraws more than the need (no conversions).
2. **Roth** (contribution basis first, then earnings — see `take`, §8.3)
3. **Cash (`Savings`)**
4. **Taxable**
5. **HSA**
6. **Remaining pre-tax**
7. **Everything else left**, in account order

**Early-access order** (FR-071 under 59½, and pre-retirement deficits):

1. **Cash (`Savings`)**
2. **Taxable**
3. **Roth contribution basis only** (never earnings)
4. **Traditional 401(k)**
5. **Traditional 403(b)**
6. **Traditional IRA**
7. **Other pre-tax kinds**
8. **Roth** (remaining — earnings; ordinary + 10% penalty while age < 60)
9. **HSA**
10. **Everything else left**, in account order

Within a group or kind, accounts are drawn in plan order. A withdrawal never exceeds an account's
balance. **`withdrawal_start_age` is not checked** in M0 — the order above is the only ordering,
and age only affects tax character/penalties.

### 8.2 Tax character of a withdrawal (`take`)

| Account treatment | What a withdrawal does |
|---|---|
| **Pre-tax** (Traditional 401(k)/403(b)/IRA, RRSP/LIRA/RRIF/LIF/FHSA — the Canadian kinds are never drawn differently in M0) | the full amount is added to `tax_deferred_withdrawals_cents`; if `planner.us.early_penalty_rate(kind, age) > 0`, a penalty of `round(amount × rate)` is added to `early_penalty` |
| **Taxable** (Taxable brokerage, Non-registered) | **pro-rata cost basis**: basis share `bt = round(amount × basis / balance)` clamped to `[0, basis]`; `gain = amount − bt` is realized long-term capital gain (`realized_ltcg` and `AccountYear.realized_gains_cents`); `basis −= bt`. When the holding is **underwater** (`basis > balance`, e.g. after a market fall) the basis slice exceeds the amount and the difference is a realized capital **loss** (`realized_ltcg` becomes negative; `planner.us` applies the capital-loss rules and returns the carryover, §10.6) |
| **Roth** (Roth 401(k)/403(b)/IRA, TFSA) | **contribution basis first** (`min(basis, amount)` is tax-free, basis reduced), then **earnings**: while age < 60 earnings are ordinary income (`other_ordinary`) plus the penalty rate; at age 60+ earnings are withdrawn tax-free (M0 simplification: qualified distributions assumed) |
| **HSA** | age < 65: ordinary income + penalty rate; age ≥ 65: tax-free (qualified-medical assumption) |
| **Cash** (`Savings`) | nothing — interest is taxed as it accrues (§3) |

### 8.3 Required minimum distributions **[implemented]**

In the first month of each tax year, if the member's age in that calendar year
(`year − birth_year`) is ≥ `planner.us.rmd_start_age(birth_year)` (73 for birth years before
1960, 75 from 1960 — SECURE 2.0), then for **every enabled pre-tax account** with a positive
balance at that point: `rmd = round(balance / planner.us.rmd_divisor(age_year))` and that amount is
withdrawn (§8.2: ordinary income + penalty if under 59½). The RMD cash joins the month's cash
and funds spending first; any remainder follows the normal surplus path (in retirement: leftover
rule). The divisor is the IRS Uniform Lifetime Table (Pub 590-B (2025) App. B Table III;
73 → 26.5 … 120+ → 2.0), 0 below 73. `planner.us.rmd_cents` is the same computation as a helper.
An RMD is taken even if the plan does not need the cash. **Not** modelled: RMDs being due from
accounts configured to start later (all pre-tax accounts are always available, §8.1).

**Canada (`a20c746`, FR-075/FR-113)**: in the first month of each tax year, per account slot
(`mandatory_minimum`): **RRIF / LIRA / LIF** owe `planner.ca.rrif_minimum_cents(balance,
age_year)` = `balance × rrif_minimum_factor(age)` at any age; **RRSP / Employer RRSP / FHSA**
owe `planner.ca.rmd_cents(balance, age_year)` from `planner.ca.rmd_start_age` = age **72** (plans
convert at 71, first minimum at 72; divisor 0 below 72). Proceeds go to cash as registered
withdrawals (ordinary income, no penalty).

### 8.4 Early-withdrawal penalties **[implemented]**

Country-dispatched (`e2adc76`): `penalty_rate(plan, kind, age)` routes every `take()` penalty
site to `planner.us.early_penalty_rate` (US) or `planner.ca.early_penalty_rate` (CA, always 0).
US: 10% for
Traditional/Roth 401(k)/403(b)/IRA at integer age < 60; 20% for HSA at age < 65; 0 otherwise.
Canada — always 0 (no early-withdrawal penalty). The engine applies the US rate to US
withdrawals including tax-funded withdrawals; it
applies the rate when a withdrawal happens (§8.2; for Roth to earnings only) and adds it to
`TaxFacts.early_penalty_cents`, which `settle` carries into `total_tax_cents`;
`TaxYear.penalties_cents` records it. Rule of 55 / 72(t) SEPP / qualified HSA exceptions: not
modelled (P2).

### 8.5 Canadian minimum withdrawals

**[planned]** (FR-075, FR-113): RRSP/LIRA convert at 71, first minimum at 72, existing RRIF/LIF
every year; percentage by age on January 1 — `1/(90 − age)` below 71, the CRA prescribed factor
table for 71–95, 20% from 95; FHSA treated as registered. Sources and table version cited in
`packages/ca` when it lands. In M0 Canadian accounts use the US engine rules (no Canadian
withdrawal order or minimums).

---

## 9. Debts and physical assets

**Debt — [implemented — M0]**: `step_month` step 7. Each month from `start`, while the balance
is > 0: `interest = round(balance × ((1 + apr)^(1/12) − 1))`; the interest is added to the
balance (capitalised) for **both** `Simple` and `Compound` interest types (M0 simplification);
`payment = min(monthly_payment_cents, balance + interest)`; `balance = balance + interest −
payment`; the payment reduces cash and is counted in `expenses_cents`. A payment that would
overpay is clipped to the remaining balance.

**Physical assets — [planned]**: `plan.physical_assets` is read by nothing in the engine yet
(no purchases, sales, appreciation, loans on property or §121 exclusion — FR-060/061). The model
(`PhysicalAsset`, `PaymentMethod.Cash | Loan { down_payment_cents, loan_balance_cents, apr,
monthly_payment_cents }`) and its validation exist. Specification when implemented: purchase at
`purchase` (cash outflow, or down payment plus a monthly loan payment); value appreciates with
inflation + `appreciation_rate`; a sale at `sale` turns proceeds into cash and taxes the gain
(Section 121 exclusion for primary residences, $250k/$500k).

---

## 10. Taxes — United States (`planner.us`)

**[implemented; engine calls it]** — `packages/us/lib.blood`, covered by
`packages/us/us_tests.blood` (30 tests: bracket boundaries for all three filing statuses, Social
Security tiers, LTCG stacking, NIIT, capital-loss netting and carryover, FICA, indexing, RMDs,
limits, penalty rates, rules id). `rules_id()` = `"us-federal-2026.v1"`; `RULES_YEAR` = 2026.
The engine builds `TaxFacts` from the year's accumulators and calls `settle` at each year end
(§10.12).

### 10.0 Source of the table set (US federal, tax year 2026)

Every citation below is reproduced in the header comment of `packages/us/lib.blood`:

| Item | Source (2026) |
|---|---|
| Ordinary brackets, LTCG 0/15/20% thresholds, standard deduction | IRS Rev. Proc. 2025-32 (Oct 9, 2025), § 4.01, 4.03, 4.14 (2026 inflation adjustments, incl. OBBBA changes) |
| Capital loss limit $3,000/yr, unlimited carryover | IRC 1211(b), 1212(b) |
| Social Security taxation tiers | IRC 86; IRS Pub 915 (for use in 2026) Worksheet 1; base amounts $25k/$34k (Single, HOH), $32k/$44k (MFJ) — statutory, **not indexed** |
| Net Investment Income Tax 3.8% | IRC 1411; thresholds $200k (Single/HOH), $250k (MFJ) — not indexed |
| Payroll | IRC 3101(a) 6.2% OASDI up to the wage base, 3101(b)(1) 1.45% Medicare, 3101(b)(2) 0.9% Additional Medicare over $200k/$250k; wage base **$184,500** for 2026 (SSA; IRS Pub 15 (2026)) |
| RMD ages and table | SECURE 2.0 Act § 107, IRC 401(a)(9)(C); IRS Pub 590-B (2025) Appendix B Table III (Uniform Lifetime) |
| Contribution limits | IRS Notice 2025-67 (2026): 402(g) $24,500; age 50+ catch-up $8,000; ages 60–63 catch-up $11,250 (SECURE 2.0); IRA $7,500 (+$1,100 age 50+); 415(c) $72,000. HSA: Rev. Proc. 2025-19, self-only $4,400 / family $8,750, plus statutory $1,000 age 55+ catch-up (IRC 223(b)(3), not indexed) |
| Early-withdrawal additional taxes | IRC 72(t) 10% before 59½ (modeled as **integer age < 60**, convention agreed with the engine); HSA 20% before 65 (IRC 223(f)(4)); Roth earnings 10% before 59½ (IRC 408A(d)(2); the engine applies the rate to earnings only) |

**Indexing convention.** Indexed table amounts = `base_2026 × inflation_index`, rounded to the
nearest whole **dollar**, ties away from zero. Statutory fixed amounts (Social Security tier
thresholds, NIIT and Additional Medicare thresholds, HSA catch-up) are never indexed.
`inflation_index ≤ 0` falls back to 1.0. The engine passes
`inflation_index = (1 + plan.market.inflation)^(year − 2026)` (`build_facts`).

### 10.1 What `settle(facts: TaxFacts) -> TaxResult` does, step by step

Inputs (`TaxFacts`): `year`, `filing_status`, `wages_cents` (gross, before deferrals),
`pre_tax_deferrals_cents`, `withholding_cents`, `tax_deferred_withdrawals_cents`,
`other_ordinary_income_cents`, `interest_and_nonqualified_dividends_cents`,
`qualified_dividends_cents`, `social_security_cents` (gross), `realized_ltcg_cents`,
`realized_stcg_cents`, `capital_loss_carryover_in_cents`, `early_penalty_cents` (computed by
the engine from `early_penalty_rate`), `state_tax_rate`, `inflation_index`.

How the engine fills them each year (`build_facts`): wages = salary + `Wage` streams; pre-tax
deferrals = employee contributions to pre-tax and HSA accounts; withholding = stream
withholding; tax-deferred withdrawals, other ordinary income, interest, qualified dividends,
Social Security, realized LTCG, early penalty = year-to-date accumulators; short-term gains 0
(no STCG source in M0); capital loss carryover = `capital_loss_carryover_out_cents` of the
previous year.

1. **Capital gain/loss netting** (§10.6) produces net `st_net`, `lt_net`, the capital-loss
   deduction and `carry_out`.
2. **Ordinary income and AGI excluding Social Security**:
   `taxable_wages = wages − clamp(pre_tax_deferrals, 0, wages)`;
   `net_capital_in_agi = st_net + lt_net − capital_loss_deduction`;
   `other_agi = taxable_wages + withdrawals + other_ordinary + interest + qualified_dividends + net_capital_in_agi`.
   Negative inputs for withdrawals/other/interest/dividends/Social Security are treated as 0.
3. **Taxable Social Security** from provisional income (§10.2).
4. **AGI** = `other_agi + taxable_ss`; **standard deduction** by status (indexed);
   **total taxable** = `max(0, AGI − standard_deduction)`.
5. **Split taxable income**: preferential income = `qualified_dividends + lt_net`
   (floored at 0), `pref_taxable = min(preferential, total_taxable)`,
   `ordinary_taxable = total_taxable − pref_taxable`. The standard deduction offsets ordinary
   income first.
6. **Federal ordinary tax** = progressive brackets over `ordinary_taxable`.
7. **Preferential tax** = 0/15/20% LTCG brackets stacked on `ordinary_taxable`.
8. **NIIT** (§10.3), **flat state placeholder** (§10.5), **payroll** (§10.4),
   **early penalty** (`early_penalty_cents` as given).
9. **Totals**: `total_tax = federal_income_tax + capital_gains_tax + niit + state_tax +
   payroll_tax + early_penalty`; `net_tax_due = total_tax − withholding`;
   `effective_rate = total_tax / gross_income` (0 if gross income ≤ 0), where
   `gross_income = wages + withdrawals + other_ordinary + interest + qualified_dividends +
   social_security + st_net + lt_net` (wages **before** pre-tax deferrals; net capital gain/loss
   before the $3,000 deduction).
   `marginal_rate = marginal_bracket_rate(status, ordinary_taxable, inflation_index)` — the
   ordinary bracket of the last dollar, the **lower** bracket at an exact boundary, 0.0 when
   ordinary taxable income is 0.

Conventions for `marginal_rate` / `effective_rate` (in `planner.us`): `marginal_rate` is the
ordinary bracket rate of the last dollar of ordinary taxable income only — not combined with
NIIT, state tax or payroll; 0.0 when ordinary taxable income is 0. `effective_rate` =
`total_tax_cents / gross_income_cents` (0 if gross ≤ 0). The standard deduction offsets ordinary
income first, then preferential income (Qualified Dividends and Capital Gain Tax Worksheet
stacking). There is no tax-exempt-interest field (`TaxFacts` has none: treated as 0). The
`RULES_YEAR` 2026 tables are used for every simulated year via `inflation_index`; `TaxFacts.year`
is reserved for future multi-year table sets.

**2026 ordinary bracket upper bounds (taxable income, dollars)** — Rev. Proc. 2025-32 § 4.01
Tables 1–3 (rates 10, 12, 22, 24, 32, 35, 37% over the seven slices):

| Status | Bracket upper bounds ($) |
|---|---|
| Single | 12,400 · 50,400 · 105,700 · 201,775 · 256,225 · 640,600 · above |
| Married filing jointly | 24,800 · 100,800 · 211,400 · 403,550 · 512,450 · 768,700 · above |
| Head of household | 17,700 · 67,450 · 105,700 · 201,750 · 256,200 · 640,600 · above |

**Standard deduction 2026** (Rev. Proc. 2025-32 § 4.14): Single $16,100; MFJ $32,200;
HOH $24,150 — `standard_deduction(status, inflation_index)` = the basic amount.

**Additional standard deduction for the aged** (IRC 63(f); Rev. Proc. 2025-32 § 4.14(3), 2026;
commit `8a0e2a2`): `additional_standard_deduction(status, filer_65_plus, spouse_65_plus,
inflation_index)` — **$1,650 per qualifying person for MFJ** (filer and/or spouse 65+, spouse
counts only for MFJ) and **$2,050** for Single/HOH when the filer is 65+ (spouse flag ignored),
indexed to the nearest dollar. Blindness is **not** modelled. `TaxFacts` carries the flags
`filer_65_plus`, `spouse_65_plus` (default false); `TaxResult.standard_deduction_cents` = basic +
additional and `TaxResult.additional_standard_deduction_cents` is the additional part. **Engine
wired (`c1d45a1`)**: `filer_65_plus` = the primary member's age attained in the tax year ≥ 65
(both countries); `spouse_65_plus` is still always false (MFJ spouse senior flag not populated
yet).

**LTCG / qualified-dividend breakpoints 2026** (Rev. Proc. 2025-32 § 4.03) — maximum amount
taxed at 0% / maximum taxed at 15%:

| Status | 0% up to | 15% up to |
|---|---|---|
| Single | $49,450 | $545,500 |
| Married filing jointly | $98,900 | $613,700 |
| Head of household | $66,200 | $579,600 |

Preferential income fills the 0% band first from `ordinary_taxable` upward, then 15%, then 20%.

### 10.2 Social Security taxation (IRC 86; Pub 915 Worksheet 1)

`provisional = other_agi + 50% × benefits`. Base amounts (not indexed): $25,000 and $34,000
(Single, HOH); $32,000 and $44,000 (MFJ).

- `provisional ≤ base1` → 0.
- Between the bases: `min(50% × benefits, 50% × (min(provisional, base2) − base1))`.
- Above `base2`: add `85% × (provisional − base2)`; the result is capped at `85% × benefits`.

The result is `TaxResult.taxable_social_security_cents` (also `TaxYear.ss_taxable_cents`).
Functions: `taxable_social_security(status, other_agi_cents, social_security_cents)`,
`ss_thresholds(status)`.

### 10.3 Net Investment Income Tax (IRC 1411)

`nii = max(0, interest + non-qualified dividends + qualified dividends + net capital gain/loss
AFTER the $3,000 capital-loss deduction)` — Form 8960 line 5a enters Form 1040 line 7, floored
at 0 (accuracy review `81db749`: the $3,000 deduction reduces NII; this only matters when NII,
not the MAGI excess, is the binding lesser amount) — e.g. $50,000 NII with a $3,000 loss
deduction → $47,000 → NIIT 3.8% = $1,786. `niit = 3.8% × min(nii, max(0, AGI − threshold))`,
threshold $200,000 Single/HOH, $250,000 MFJ (not indexed). Drives `TaxYear.niit_cents`.

### 10.4 Payroll taxes (FICA; IRC 3101)

On **gross wages**:
`6.2% × min(wages, wage_base)` + `1.45% × wages` + `0.9% × max(0, wages − additional_medicare_threshold)`,
where `wage_base = $184,500 × inflation_index` (indexed) and the Additional Medicare threshold
is $200,000 Single/HOH, $250,000 MFJ (not indexed). **Pre-tax deferrals are not removed from
FICA wages** (401(k)/403(b) deferrals are FICA-taxed, IRC 3121(v); HSA cafeteria-plan
contributions would be exempt but this model treats every pre-tax deferral as FICA-taxed — a
documented simplification). Result in `TaxResult.payroll_tax_cents` / `TaxYear.payroll_tax_cents`.

### 10.5 State (placeholder) and withholding

Flat `state_tax_rate` applied to `max(0, total_taxable − taxable_social_security)` (taxable
income excluding taxable Social Security); negative rates treated as 0. Result in
`state_tax_cents`. Withholding is **not** subtracted from AGI; it is credited only in
`net_tax_due_cents = total_tax − withholding` (negative = refund), reported in
`TaxYear.withholding_cents`. Effective rate = total tax ÷ gross income.

### 10.6 Capital gain/loss netting (IRC 1211(b), 1212(b))

The carryover from prior years has long-term character: it first reduces long-term gains, then
any net loss nets against the other character (short-term losses reduce long-term gains and
vice versa). A remaining net capital loss deducts at most **$3,000** against ordinary income
and the rest carries forward to `capital_loss_carryover_out_cents`; the engine stores it in
`carry_loss` and supplies it to the next year's settlement (FR-097).

### 10.7 Required minimum distributions

See §8.3 for how the engine applies them. Rules:
`rmd_start_age(birth_year)`: **73** for birth years before 1960, **75** from 1960 (SECURE 2.0
§ 107). `rmd_divisor(age)`: IRS Uniform Lifetime Table (Pub 590-B (2025) App. B Table III),
ages 73–120+: 73 → 26.5, 74 → 25.5, 75 → 24.6, … 90 → 12.2, 100 → 6.4, 110 → 3.5, 115 → 2.9,
120+ → 2.0; 0.0 below 73. `rmd_cents(balance_cents, age)` = `balance / divisor` (nearest cent).

### 10.8 Contribution limits (IRS Notice 2025-67; HSA Rev. Proc. 2025-19)

`contribution_limit(kind, age, year, inflation_index)` — annual limit in cents for a member's
age at the end of the tax year (attaining age N during the year counts for catch-ups). Indexed
amounts scale by `inflation_index` to the nearest dollar:

| Account kind | 2026 limit | Catch-up |
|---|---|---|
| Traditional/Roth 401(k), Traditional/Roth 403(b) (share the 402(g) limit) | $24,500 | +$8,000 age 50+; +$11,250 ages 60–63 (SECURE 2.0, replaces the 50+ amount) |
| Traditional/Roth IRA (share the 219(b)(5)(A) limit) | $7,500 | +$1,100 age 50+ |
| HSA (self-only via `contribution_limit`; `hsa_limit(age, family_coverage, idx)` exposes family $8,750) | $4,400 | +$1,000 age 55+ (statutory, not indexed) |
| Other kinds | 0 | — |

Also exported: `catch_up_limit(age, idx)`, `hsa_limit(age, family_coverage, idx)`,
`section_415c_limit(idx)` = $72,000 (IRC 415(c)(1)(A) total additions per person, employee +
employer, excluding catch-ups). In the engine, only `Unlimited` rules use
`contribution_limit` (§5.2); shared-limit groups and "warn when exceeded" are **not** enforced
yet (C-4). (FR-027.)

### 10.9 Early-withdrawal penalties

See §8.4. `early_penalty_rate(kind, age)` — 10% Traditional/Roth 401(k)/403(b)/IRA at age < 60;
20% HSA at age < 65; 0 otherwise and for all Canadian kinds.

### 10.10 `TaxResult` → `TaxYear` field mapping

| `TaxResult` (`planner.us`) | `TaxYear` (`planner.core`, in `YearRow.taxes`) |
|---|---|
| `gross_income_cents` | `gross_income_cents` |
| `agi_cents` | `agi_cents` |
| `taxable_income_cents` | `taxable_income_cents` |
| `federal_income_tax_cents` | `federal_tax_cents` |
| `capital_gains_tax_cents` | `capital_gains_tax_cents` |
| `niit_cents` | `niit_cents` |
| `state_tax_cents` | `state_tax_cents` |
| `payroll_tax_cents` | `payroll_tax_cents` |
| `early_penalty_cents` | `penalties_cents` |
| `total_tax_cents` | `total_tax_cents` |
| `effective_rate`, `marginal_rate` | same names |
| `taxable_social_security_cents` | `ss_taxable_cents` |
| `withholding_cents` | `withholding_cents` |
| `net_tax_due_cents`, `standard_deduction_cents`, `ordinary_taxable_income_cents`, `preferential_taxable_income_cents`, `capital_loss_carryover_out_cents` | not stored in `TaxYear` (used inside settlement / carried in engine state) |

### 10.11 Roth conversions (rules level) and P2 benefit helpers

- **Roth conversions (FR-079, rules `73d2cbb`, engine `bcc843b`) — US plans only**:
  `Plan.roth_conversions: Vec<RothConversion { id, from_account_id, to_account_id, from_age,
  to_age, amount, enabled }>` — `from_account_id` empty = first enabled pre-tax account,
  `to_account_id` empty = first enabled Roth account; the rule runs for each tax year where the
  primary member's age attained in the year is in `from_age..=to_age`. `ConversionAmount`:
  `FixedAmount { cents }` (annual, today's dollars inflated by the year CPI factor) or
  `FillBracket { rate }` (as much as keeps the year's top ordinary marginal rate at or below
  `rate` — US marginal bracket rate — capped by the source balance). At the **year-end
  settlement, before the final tax passes**, the engine moves the amount pre-tax → Roth; it is
  ordinary income (`TaxFacts.roth_conversion_cents` → AGI, provisional income, NIIT MAGI; counted
  in `gross_income_cents` like a distribution and taxed by the flat state placeholder), **no
  FICA**, **no early penalty at any age** (IRC 408A(d)(3)), **not NII**; `FillBracket` fills to
  the top of the given US bracket rate, solved to the cent. `YearRow.roth_conversion_cents` records it (also
  included in the source account's withdrawals and the destination account's contributions, so
  conservation holds). The 5-year rule is simplified: the converted amount becomes Roth
  contribution basis immediately. Canadian plans ignore these rules (no RRSP→TFSA transfers).
- **US Social Security benefit formulas (FR-035/103, helpers `7ca789b`; engine `87c30fd`,
  noted there as held pending lead OK)**: `Member.ss_amount_at_fra_cents` (annual benefit at full
  retirement age in today's dollars: the worker's PIA for `RetiredWorker`, the spousal benefit
  for `Spouse`, the deceased worker's benefit base for `Survivor`; 0 = none),
  `ss_claim_age` (62..=70, default 67), `ss_benefit_kind` (`SsBenefitKind`: `RetiredWorker` |
  `Spouse` | `Survivor`). The engine pays `planner.us.benefit_cents(kind, amount_at_fra,
  claim_age, birth_year)` from the month the member reaches `ss_claim_age`, monthly, indexed
  from the plan start, as Social Security income (provisional-income taxation). Formulas: early
  worker reduction 5/9 of 1% per month for the first 36 months before FRA then 5/12 of 1% per
  month (max 30% at 62 when FRA 67); delayed credits 2/3 of 1% per month (8%/yr, born 1943+) to
  70; FRA 66 (1943–1954) +2 months/yr (1955–1959) 66/2 → 67 (1960+); spousal 50% of the worker
  PIA at spouse FRA, early 25/36 of 1% per month for 36 months then 5/12% (32.5% at 62, FRA 67),
  no delayed credits; survivor 100% at survivor FRA, 71.5% at 60, linear between (SSA POMS RS
  00615.301; survivor FRA 66 for 1945–1956, +2/yr 1957–1961, 67 for 1962+). API: `fra_months`,
  `survivor_fra_months`, `retirement_benefit_factor/cents`, `annual_benefit_cents`,
  `spousal_benefit_factor/cents`, `survivor_benefit_factor/cents`, `BenefitKind` +
  `benefit_cents`. Simplifications: claim age taken as the month of that birthday; birth-month /
  Jan-1 rule not modelled; disability/child/family-maximum and dual-entitlement offsets not
  modelled. Sources: SSA "Early or delayed retirement", "Benefits By Year Of Birth". The engine pays
  `planner.us.benefit_cents(kind, amount_at_fra, claim_age, birth_year) × that year's CPI factor`
  monthly (annual-exact slices) from the month the member reaches `ss_claim_age`, lifelong, into
  the Social Security tax facts (Pub 915 provisional-income taxation); `Spouse` is the gross
  spousal amount (no dual-entitlement offset modelled); `IncomeKind.SocialSecurity` streams
  remain for direct entries. No UI field for these member fields yet.
- **Opt-in health costs in the engine (FR-104/045, commit `98bb41a`)** — both flags default
  false:
  - **Medicare / IRMAA** (`Plan.include_medicare = true`): US plans, from the year the primary
    member's age attained reaches 65: annual premium = `12 × (planner.us.medicare_part_b_premium_cents
    + planner.us.medicare_part_d_premium_cents)` at the **IRMAA lookback MAGI** = AGI of the tax
    year two years earlier (`agi_history`; the first two plan years use
    `TaxSettings.prior_year_income_cents` when set, else 0 → standard premiums only). 2026
    standard single: `12 × (20,290 + 3,899) = 290,268/yr`. Charged **monthly as an expense**
    (included in `expenses_cents`) and reported in `YearRow.medicare_premium_cents`. Premiums
    are not deductible in this model.
  - **ACA premium tax credit** (`Plan.include_aca_credit = true`, with
    `TaxSettings.aca_benchmark_premium_cents` — annual benchmark silver premium in today's dollars,
    0 = no credit — and `TaxSettings.aca_family_size`, default 1): US plans, primary under 65.
    ACA household income = AGI + non-taxable Social Security; credit =
    `planner.us.aca_premium_tax_credit_cents(household income, family size, inflated benchmark,
    inflation_index)`. **Refundable**: it reduces the year's net tax due inside the settlement
    (an excess refunds through the tax reserve / leftover rule); `TaxYear.aca_credit_cents`
    records it; `total_tax_cents` stays the gross tax; 0 below 100% FPL and above 400% FPL (the
    2026 cliff).
- **US ACA premium tax credit helpers (FR-104/045, `015dbdb`)**: coverage year
  2026. **Poverty line**: HHS 2025 guidelines (48 contiguous states + DC) — $15,650 for a family
  of 1 + $5,500 per additional person (`FPL_2025_FIRST_2026_CENTS`,
  `FPL_2025_ADDITIONAL_2026_CENTS`; the 2025 guidelines apply to the 2026 coverage year per
  26 CFR 1.36B-1(h), guidelines in effect on the first day of the preceding open-enrollment
  period); Alaska/Hawaii FPL not modelled (TODO). Functions `fpl_100_cents`, `fpl_percent`.
  **Applicable percentage** (IRS Rev. Proc. 2025-25 §3.01; the ARPA/IRA enhanced schedule expired
  after 2025, so 2026 uses the pre-ARPA indexed table with the 400% FPL cliff): <133% FPL 2.10%
  flat; 133%→<150% 3.14%→4.19%; 150%→<200% 4.19%→6.60%; 200%→<250% 6.60%→8.44%;
  250%→<300% 8.44%→9.96%; 300%→400% 9.96% flat; linear interpolation inside each band
  (IRC 36B(b)(3)(A)(i)) — `aca_applicable_percentage(fpl_pct)`. **Credit** = annual benchmark
  (second-lowest-cost silver) premium − applicable percentage × household income, floored at 0
  (`aca_required_contribution_cents`, `aca_premium_tax_credit_cents(household_income,
  family_size, benchmark_premium_cents, idx)`); zero below 100% FPL (Medicaid assumed) and above
  400% FPL. Household income = MAGI (AGI + tax-exempt interest + non-taxable Social Security +
  foreign income exclusion), supplied by the engine (not wired). **Not modelled**: Alaska/Hawaii
  FPL, employer-coverage affordability test (9.96% share), MFS ineligibility, below-100% PTC
  exceptions, dependents' coverage, reconciliation/repayment caps, partial-year coverage.
- **US Medicare IRMAA helpers (FR-104, `7ca789b`; wired opt-in in `98bb41a` above)**: 2026 CMS
  figures — Part B
  standard monthly premium $202.90, Part D base $38.99, Part B annual deductible $283. IRMAA
  brackets keyed on MAGI from 2 years prior: Single/HOH 109,000 / 137,000 / 171,000 / 205,000 /
  500,000; MFJ 218,000 / 274,000 / 342,000 / 410,000 / 750,000; Part B monthly surcharge 0 /
  81.20 / 202.90 / 324.60 / 446.30 / 487.00; Part D monthly surcharge 0 / 14.50 / 37.50 / 60.40 /
  83.30 / 91.00. API: `irmaa_part_b_cents`, `irmaa_part_d_cents`,
  `medicare_part_b_premium_cents`, `medicare_part_d_premium_cents`,
  `medicare_part_b_standard_cents`, `medicare_part_d_base_cents`, constants
  `MEDICARE_PART_B_STANDARD_2026_CENTS` / `MEDICARE_PART_D_BASE_2026_CENTS` /
  `MEDICARE_PART_B_DEDUCTIBLE_2026_CENTS`. MAGI = AGI (tax-exempt interest not modelled); MFS
  rows documented but not exposed (no MFS filing status); thresholds/premiums scale with
  `inflation_index`. Sources: CMS fact sheet "2026 Medicare Parts A & B Premiums and
  Deductibles" (Nov 14 2025), CMS 2026 Part D bid information.

### 10.12 Not yet implemented (later slices)

Itemized deductions (FR-092), credits/AMT/estate (FR-100), IRMAA/ACA (FR-104), blindness
add-ons (age-65+ additional standard deduction is implemented at rule level, engine flag wiring
pending), HSA family coverage through `TaxFacts`, SEPP/72(t) and Rule of 55 (FR-078 P2), Social
Security benefit calculation/claiming and WEP/GPO (FR-103), short-term gains, the 50-state
modules (FR-099 P2 — flat placeholder only).

### 10.12 Annual settlement inside the engine **[implemented]**

**Convergence contract (from `planner.us`/`planner.ca`):** `settle()` is a pure function of
`TaxFacts`. Every gross-up pass must pass the **same opening** `capital_loss_carryover_in_cents`
snapshot (taken before iterating) and read `capital_loss_carryover_out_cents` once from the
converged result — never feed the carryover back into the same year's iterations. The engine owns
the iteration limit, tolerance and residual warning.

At the last month of the tax year (Roth conversions run first at the start of settlement —
§10.11; then `settle_and_capture` in `sim.blood`; the tax call is country-dispatched — `planner.us.settle` for US, `planner.ca.settle` for Canada, §11.2 — and normalised
to a `TaxOutcome`):

1. **Tax reserve (lead request, commit `16da60e`)**: during the year, the post-contribution
   surplus (retired: all post-spending surplus) was held in `tax_reserve` — no return, not an
   account balance. At settlement the reserve pays the year's tax first; only what it cannot
   cover is withdrawn from the portfolio.
2. `res = planner.us.settle(build_facts(...))`. `due = res.net_tax_due_cents` (total tax −
   withholding).
3. **Iterative payment**: while `pass < 10` and `due > raised + $1`: take `min(reserve_left,
   due − raised)` from the reserve; if tax is still owed, raise the rest through `fund_need`
   (the withdrawal order of §8.1; each withdrawal can itself add taxable income), withdraw it,
   re-settle on the updated year-to-date facts and recompute `due`. Stops at 10 passes or when
   the remaining due is within $1 (or when nothing is left to withdraw).
4. **Diagnostics (FR-101)**: every year pushes a `SettlementNote { year, passes, residual_cents }`
   — `passes` = withdrawal passes executed after the first `settle` call (0..=10),
   `residual_cents` = tax still unpaid beyond the $1 tolerance (`0` when converged).
   `project_fixed_detailed` / `project_with_rates_detailed` / `project_stochastic_detailed`
   return the notes in `DetailedProjection { projection, settlements }`; `project_many` reports
   `runs_with_tax_residual` and `max_tax_residual_cents`.
5. **Leftover**: what remains of the reserve, plus a refund (`due < 0`) or the excess withdrawn
   (`raised > due`), goes through the leftover rule (`Save` → first Savings account or the auto
   Extra savings bucket; `Spend` → counted in `expenses_cents`). Any tax still unpaid beyond $1
   (`unpaid_total = due − raised`) is added to this year's `shortfall_cents` and to
   `shortfall_carry` (repaid from later surplus). The reserve resets to 0.
6. `carry_loss = res.capital_loss_carryover_out_cents` for the next year.
7. Bankruptcy/phase determination and the annual `YearRow` (§2.4); yearly accumulators reset.

---

## 11. Taxes and benefits — Canada (`planner.ca`)

**[implemented in `planner.ca` and wired into the engine — `a20c746`]** — `packages/ca/lib.blood`
(866 lines, 24 owner tests in `ca_tests.blood`; QA has 8 independent rule oracles in
`fixtures/ca-tax/cases.json`), `packages/engine/country.blood` (dispatch), 8 Canada engine tests
in `engine_tests.blood` (savings-only drawdown, RRSP bracket fill + federal/provincial tax,
TFSA withdrawals tax-free, CPP claiming-age adjustment, OAS deferral + age-75 increase, OAS
recovery tax, RRIF/RRSP minimum withdrawals, RRSP 18% + TFSA limits). `rules_id()` =
`"ca-2026.v1"`, `RULES_YEAR` = 2026. Everything below is the implemented rule set (FR-110–FR-117),
with sources as cited in the package header; §11.2 describes the engine wiring.

### 11.0 Source of the table set (Canada, tax year 2026)

| Item | Source (2026) |
|---|---|
| Federal brackets and BPA | CRA "Current year tax rates and income brackets (2026)"; CRA T4032 Section A (Jan 2026) Chart 1 (indexing 2.0%) |
| Provincial / territorial brackets (13 jurisdictions) | CRA "Current year tax rates and income brackets (2026)" (mod 2026-06-25); Quebec: Revenu Québec "Income Tax Rates" |
| Provincial BPAs / credits | CRA T4032 Section A, January 2026 editions (BC, NL and PE from the July 2026 editions: BC lowest rate 5.60% and tax reduction $690; NL BPA $13,094; PE 6th bracket $200,000 at 20%); Quebec BPA $18,952: Revenu Québec "Principal Changes for 2026" |
| Ontario surtax, health premium, tax reduction | CRA T4032ON (Jan 2026) sections "Surtax", "Ontario health premium", "Tax reduction" |
| British Columbia tax reduction | CRA T4032BC (July 2026 revision) |
| Quebec federal abatement 16.5% | Income Tax Act s.120(2) |
| Capital gains 50% inclusion; loss carryforward | ITA s.38(a), s.111(1)(b) |
| OAS recovery tax (clawback) 15% over threshold, capped at OAS | ITA s.180.2; ESDC — threshold $93,454 for the 2026 tax year (based on 2025 income) |
| CPP retirement pension | ESDC — maximum at 65 for January 2026 $1,507.65/month; −0.6%/month before 65 (earliest 60), +0.7%/month after 65 (latest 70) |
| OAS pension | ESDC — Oct–Dec 2026 maximum $762.50/month (65–74), $838.75/month (75+, i.e. +10%); +0.6%/month deferral 65→70 |
| RRIF/LIRA/LIF minimum factors | CRA "Chart — Prescribed factors" ("All other RRIFs": 71 5.28% … 94 18.79%, 95+ 20.00%); 1/(90 − age) for age ≤ 70 (Income Tax Regulations s.7308) |
| Contribution limits | CRA "MP, DB, RRSP, DPSP, ALDA, TFSA limits, YMPE and YAMPE" — RRSP dollar limit $33,810, TFSA $7,000, FHSA $8,000/year and $40,000 lifetime (ITA s.146.6); RRSP deduction 18% of earned income up to the dollar limit |

Other sources: ESDC CPP payment amounts (January 2026 maximum at 65 $1,507.65/month =
$18,091.80/yr); ESDC OAS payments (Oct–Dec 2026 maximum $762.50/month 65–74, $838.75/month 75+);
CRA T4032ON Jan 2026 for the Ontario health premium schedule and tax reduction; CRA T4032BC July
2026 for the BC tax reduction; CRA "MP, DB, RRSP, DPSP, ALDA, TFSA limits, YMPE and the YAMPE"
(YMPE 2026 $74,600).

Indexing convention: indexed amounts = 2026 base × `inflation_index`, rounded to the nearest
whole dollar (ties away from zero); RRSP limit rounded to the nearest $10, TFSA limit to the
nearest $500, FHSA not indexed, CPP/OAS benefits scaled to exact cents. Statutory fixed schedules
(Ontario health premium brackets are not indexed; Ontario surtax thresholds scaled; OAS recovery
threshold scaled) are documented at each function; non-positive `inflation_index` falls back to
1.0.

### 11.1 Rules implemented in `planner.ca`

- **Federal tax**: brackets 14% to $58,523; 20.5% to $117,045; 26% to $181,440; 29% to $258,482;
  33% above. Enhanced basic personal amount $16,452 max / $14,829 min as a 14% non-refundable
  credit, phased out between $181,440 and $258,482: **CRA T4127 (Jan 2026) BPAF formula**
  `16,452 − (NI − 181,440) × 1,623 / 77,042` for `181,440 < NI < 258,482` (rounded to cents),
  $14,829 at NI ≥ $258,482 — verified in accuracy review `81db749` (TODO removed). Further
  citations: T4127 122nd ed. Table 8.1 (all 12 non-Quebec bracket sets) and Table 8.2 (BPAs, ON
  surtax thresholds 5,818/7,446 at 20%/36%, ON reduction $300, QC abatement 0.165), Ontario
  formulas V1 surtax / V2 health premium / S reduction = lesser of (T4+V1) and
  `2 × ($300 + Y) − (T4+V1)` with Y = 0 (health premium is not reduced by S), 123rd ed. Option 2
  BC reduction ($690, phased out at 3.56% over $25,570, nil at $44,952) and the 2026 revisions
  (BC 5.60%, NL BPA $13,094, PE 6th bracket $200,000 at 20%). CPP −0.6%/+0.7% per month
  (36%/42% caps), OAS +0.6%/month to 70 (36% at 70) and +10% from the month after 75, and the
  SSA 2026 wage base $184,500 were re-verified on canada.ca / SSA.
- **Provincial / territorial tax** for all 13 jurisdictions: brackets (Quebec 14% to $54,345; 19%
  to $108,680; 24% to $132,245; 25.75% above), BPAs and credits from CRA T4032 Section A (Jan
  2026, with the July 2026 revisions: BC lowest rate 5.60% and tax reduction $690 max, phased out
  at 3.56% of net income over $25,570, nil at $44,952; NL BPA $13,094; PE 6th bracket $200,000 at
  20%); **Ontario** surtax 20% over $5,818 + 36% over $7,446, health premium schedule ($0 up to
  $20,000, then min(300, 6% over 20,000), min(450, 300 + 6% over 36,000), min(600, 450 + 25% over
  48,000), min(750, 600 + 25% over 72,000), min(900, 750 + 25% over 200,000)), Ontario tax
  reduction = lesser of provincial tax and (2 × $300 − provincial tax, floored at 0); **Quebec**
  federal abatement 16.5% of federal tax payable (ITA s.120(2)) — `provincial_tax`,
  `ontario_surtax_cents`, `ontario_health_premium_cents`, `provincial_brackets` helpers.
  Manitoba (accuracy review `81db749`) follows **CRA T4127** 122nd ed. (Jan 1 2026) and 123rd
  ed. (July 1 2026) Table 8.1 + T4032MB Jan 2026: brackets **47,000 / 100,000** (10.8% / 12.75% /
  17.4%, not indexed; CRA's "Current year tax rates (2026)" page lists 47,564/101,200 — a
  conflicting CRA source, flagged TODO in code, T4127 followed). Manitoba's BPA (BPAMB) is
  **not flat**: $15,780 up to net income $200,000, then reduced by `(NI − 200,000) ×
  (15,780 / 200,000)` to 0 at $400,000 (`planner.ca.manitoba_bpa_cents`; `provincial_bpa_cents`
  applies it). (One TODO remains in the code: confirm Manitoba with the T1 2026.)
- **Capital gains inclusion at 50%**, stacked on ordinary income; net capital losses carry
  forward and offset capital gains only (ITA s.111(1)(b)) — there is no $3,000 deduction against
  ordinary income in Canada.
- **RRSP deduction** reduces taxable income (18% of earned income up to the dollar limit).
- **CPP**: `cpp_max_at_65_cents(idx)`, `cpp_benefit_cents(amount_at_65, claim_age)` — −0.6%/month
  before 65 (earliest 60), +0.7%/month after 65 (latest 70), 100% taxable.
- **OAS**: `oas_max_at_65_cents(idx)`, `oas_benefit_cents(amount_at_65, claim_age, age)` — +0.6%/mo
  deferral 65→70, +10% from 75; **OAS recovery tax** (`oas_recovery_tax_cents`) 15% of prior-year
  income over the 2026 threshold $93,454, capped at the OAS pension, reported separately (the
  engine supplies prior-year income; it falls back to current-year net income when unavailable).
- **Minimum withdrawals**: `rrif_minimum_factor(age)`, `rrif_minimum_cents(balance, age)`,
  `rmd_divisor(age)` (reciprocal of the prescribed factor, 0 below 72), `rmd_start_age(birth_year)`
  = 72 (RRSP converts at 71, first minimum at 72). Factor: `1/(90 − age)` for age ≤ 70; CRA
  prescribed factors 71 5.28%, 72 5.40%, 73 5.53%, 74 5.67%, 75 5.82%, 76 5.98%, 77 6.17%,
  78 6.36%, 79 6.58%, 80 6.82%, 81 7.08%, 82 7.38%, 83 7.71%, 84 8.08%, 85 8.51%, 86 8.99%,
  87 9.55%, 88 10.21%, 89 10.99%, 90 11.92%, 91 13.06%, 92 14.49%, 93 16.34%, 94 18.79%, 95+ 20.00%.
- **Contribution limits**: `contribution_limit(kind, age, year, inflation_index)` — RRSP dollar
  limit $33,810, TFSA $7,000, FHSA $8,000/year ($40,000 lifetime tracked by the engine);
  `early_penalty_rate` is always 0.0 (no early-withdrawal penalty in Canada).
- **Age amount credits (65+) — 2026** (commit `8a0e2a2`; non-refundable, at the lowest rate;
  combined with the BPA credit before Ontario surtax / BC reduction per CRA T4127 TCP = BPA + age
  amount): **federal $9,208**, net-income threshold **$46,432**, reduced by 15% of net income
  over the threshold (canada.ca "Indexation adjustment amounts" 2026; ITA s.118(2)), credit at
  14%. **Provincial/territorial** 2026 age amounts / thresholds from the official CRA 2026 TD1
  forms (line 2/3, all reduce at 15% of net income over the threshold): AB 6,345/47,234 · BC
  5,927/44,119 · MB 3,728/27,749 · NB 6,158/45,844 · NL 7,142/39,138 · NS 5,826/30,828 · NT
  8,902/46,432 · NU 12,550/46,432 · ON 6,342/47,210 · PE 6,510/36,600 · SK 5,901/43,927 · YT
  9,208/46,432 · QC 3,986/42,955 (Revenu Québec "Principal Changes for 2026"; the 15% reduction
  rate is flagged TODO to confirm against RQ Schedule B 2026). `TaxFacts.filer_65_plus` /
  `spouse_65_plus`; `TaxResult.federal_age_credit_cents` / `provincial_age_credit_cents` /
  `ProvincialTax.age_credit_cents`; functions `federal_age_amount_cents`,
  `federal_age_credit_cents`, `provincial_age_amount_cents`, `provincial_age_credit_cents`,
  `provincial_tax_with_age` (`provincial_tax` unchanged, no age). In couple split, each senior
  half gets its own age credit (0/1/2 seniors). **Engine wired (`c1d45a1`)**: `filer_65_plus`
  from the primary member's age attained in the tax year (CA couple split: 1 senior half when
  primary 65+); `spouse_65_plus` still false. No spouse/common-law age-amount transfer is
  modelled.
- **Couple / splitting**: "taxed as a couple" is the even-split approximation (FR-116): household
  income halved, each half taxed as a single filer, total = 2 × tax(half); the OAS means-test
  prior-year income is halved too; carryover is computed on the full household amounts.
- **Rates**: `marginal_rate` = combined federal bracket (net of the 16.5% Quebec abatement for
  QC) + provincial bracket on the last dollar of taxable income, excluding surtax, health
  premium, reductions and credit phase-outs; `effective_rate` = `total_tax_cents /
  gross_income_cents`.
- **Convergence contract (engine)**: `settle()` is pure; every gross-up pass must pass the SAME
  opening `capital_loss_carryover_in_cents` (one snapshot before iterating) and read
  `capital_loss_carryover_out_cents` once from the converged result — never feed the carryover
  back into the same year's iterations (see §10.12).

**Documented scope limits (v1, in `packages/ca/lib.blood`)**: only the basic personal credit
(federal and provincial) **and the age amount credit (65+)** are modelled — CPP/QPP base and EI
premiums paid, the Canada employment amount, pension income credit, disability, medical
expenses, dividend gross-up and dividend tax credits are **not** modelled (dividends are treated
as ordinary income); age amounts are never transferred between spouses; eligible
pension income splitting, Quebec's own tax reduction/abatement details beyond brackets + BPA and
territorial cost-of-living items are not modelled. Ontario's health premium is included in
provincial tax. Accuracy review `81db749`: federal BPAF verified via T4127; Manitoba brackets
47,000 / 100,000 per T4127 (one TODO left: confirm with T1 2026).

### 11.2 Engine-side Canadian behaviour **[implemented — `a20c746`]**

`packages/engine/country.blood` (+ `sim.blood`) dispatches on `plan.country`:

- **Residence**: the primary member's `province` (`planner.core.Province`, default Ontario — 13
  variants; `planner.ca` now uses `planner.core.Province` directly, duplicate enum removed
  `fa9c77b`; `RunContext.province` reports the province used, null for US plans). "Taxed as a
  couple" (even-split approximation, FR-116) = `tax.income_splitting` (`91dd617`, default false)
  — wired in `bcc843b`: `filing_status == MarriedFilingJointly` no longer implies the Canadian
  split (US MFJ still drives US brackets). One province per Canadian tax unit (the primary
  member's, shared across the couple split until a full two-person model exists); `planner.ca`
  uses `planner.core.Province` directly (single enum, `fa9c77b`).
- **Tax facts** (`build_ca_facts`): wages (gross), pre-tax deferrals, withholding, registered
  withdrawals (RRSP/RRIF/LIRA/LIF/HFSA-type `Pretax` withdrawals) → `rrsp_withdrawals_cents`,
  other ordinary income, **interest = accrued interest + the stock yield** (dividends are taxed
  as ordinary income in this model; no dividend tax credit, per `planner.ca`), realized capital
  gains (planner.ca includes 50%), capital-loss carryover from the previous year, CPP and OAS
  benefits (`cpp_cents`, `oas_cents`), **prior-year net income** for the OAS recovery tax (the
  previous settled year's net income; in the first simulated year `plan.tax.prior_year_income_cents`
  when set — commit `6f26f86` — otherwise planner.ca falls back to the current year's net
  income), `inflation_index = (1 + inflation)^(year − 2026)`.
- **Settlement** (`settle_tax` → `planner.ca.settle`, normalised to `TaxOutcome`): gross →
  `gross_income_cents`; `agi_cents` = **net income** (T1 line 236); `federal_tax_cents` =
  federal tax after the BPA credit and the Quebec abatement; `state_tax_cents` =
  provincial/territorial tax (incl. Ontario surtax + health premium); **total = federal +
  provincial + OAS recovery tax**, and the OAS recovery part is reported separately in
  `TaxYear.oas_clawback_cents` (`c1d45a1`); payroll, capital-gains-tax, NIIT, penalties and
  Social-Security-taxable fields are 0; effective and marginal rate from `planner.ca`;
  `net_income_cents` is stored as next year's prior-year income for the OAS recovery test (year 1
  falls back to the current year inside `planner.ca`); capital-loss carryover out is fed back
  next year (losses offset gains only, §11.1).
- **Withdrawal order**: §8.1 (bracket fill to the top of the first federal bracket — 14% — via
  `planner.ca.federal_bracket_rate(taxable)`, never more than the need → TFSA → non-registered
  and cash → remaining registered → anything left); no early-withdrawal penalties anywhere.
- **Tax character of withdrawals** (`take`): registered accounts (RRSP/RRIF/LIRA/LIF — `Pretax`)
  are ordinary income with **no** early penalty; **TFSA** withdrawals are tax-free at any age
  (no basis/earnings split, no penalty); non-registered (`Taxable`) realizes pro-rata capital
  gains (50% included by planner.ca); savings interest is taxed as it accrues.
- **Minimum withdrawals**: §8.3 (RRIF/LIRA/LIF any age; RRSP/Employer RRSP/FHSA from age 72).
- **CPP and OAS benefits** (FR-035): paid monthly from the month the member reaches the claiming
  age (`Member.cpp_start_age` / `oas_start_age`), lifelong, 100% taxable, indexed from the plan
  start (today's dollars × year CPI factor): `planner.ca.cpp_benefit_cents(cpp_amount_at_65,
  cpp_start_age)` and `oas_benefit_cents(oas_amount_at_65, oas_start_age, age_year)`; paid through
  the annual-exact `monthly_slice` into cash, `income_cents` and the `cpp`/`oas` tax YTD buckets.
- **Contribution limits**: `planner.ca.contribution_limit` for `Unlimited` rules; RRSP room also
  capped at 18% of earned income (annualised YTD wages — §5.2).
- **Tax-table year**: `rules_year(plan)` = 2026 for both countries (tables indexed by
  `inflation_index`).
- **Tax settlement**: same annual loop as §10.12 (tax reserve pays first, ≤10 passes, $1
  tolerance, `SettlementNote` per year, convergence contract — same opening carryover snapshot
  per pass).

---

## 12. Metrics and multi-run analysis

**Single-run metrics — [implemented]** in `planner.engine.analyze` (§2.5; `planner.core.Metrics`).
`planner.cli.metrics_of` is a separate legacy implementation with differing definitions — see
the note in §2.5.

### 12.1 Stochastic provider and RNG contract **[implemented — M1]**

`packages/engine/rng.blood` (tests in `mc_tests.blood` include Philox raw-word vectors,
stream-layout vectors, Box–Muller, distribution/correlation and lognormal checks).

- **Generator**: Philox4x32-10 (Salmon, Moraes, Dror, Shaw, SC'11) — 128-bit counter, 64-bit
  key, 10 rounds, 4 × u32 output words; raw words are bit-exact across platforms (wrapping
  32-bit integer arithmetic only). `RNG_VERSION = 1`.
- **Key**: the 64-bit seed (low word, high word). **Counter** = `(trial, year_index, domain,
  block)`: `trial` = simulation index (0-based), `year_index` = calendar year − plan start
  year, `domain` 0 = annual market draws, `block` selects a 4-word block. Adding a draw for one
  purpose, or running trials in any order/on any worker, never shifts another draw.
- **Domain 0, block 0 → Box–Muller**: `(w0, w1)` give two standard normals `z_stock`, `z_bond`;
  `(w2, w3)` give `z_inflation`. Uniforms are `(w + 0.5) / 2^32`; Box–Muller
  `r = sqrt(−2 ln u1)`, `θ = 2π u2`.
- **Correlation** (Cholesky factor `L` of the matrix stock–bond +0.10, stock–inflation −0.10,
  bond–inflation +0.20): `e_stock = z_stock`, `e_bond = 0.1·z_stock + 0.994987…·z_bond`,
  `e_inflation = −0.1·z_stock + 0.211058…·z_bond + 0.972345…·z_inflation`.
- **Lognormal transform**: `1 + r = (1 + μ) · exp(−σ²/2 + σ·e)` with μ = the plan's
  `stock_return` / `bond_return` / `inflation` and σ = **0.17** (stock), **0.06** (bond),
  **0.015** (inflation). Cash return and the yields stay at the plan's assumptions. These
  constants are fixed (the plan model has no volatility/correlation inputs yet — FR-126, P2).
- **Path**: one annual draw per simulated calendar year, repeated for that year's months
  (`stochastic_rate_path`); the engine converts annual to effective monthly with
  `(1+r)^(1/12) − 1`, so a year's realised annual return is exactly the draw. Transformed
  floats are compared with a tolerance, never bit-for-bit.
- `project_stochastic(plan, seed, trial)` → one `Projection`;
  `project_stochastic_detailed(plan, seed, trial)` adds settlement notes. Changing the
  generator, stream layout, transform or Cholesky factor increments `RNG_VERSION` and is
  recorded in results.

### 12.2 Monte Carlo summary: `project_many(plan, sims, seed) -> MultiSummary` **[implemented — M1]**

`packages/engine/mc.blood`. Runs `sims` stochastic trials sequentially and streams them into a
bounded summary (no per-run ledgers); 500 runs on a 33-year plan take about a second. The summary
depends only on `(plan, sims, seed)` — never on scheduling order. A rejected plan returns
`runs = 0` with `provider = "rejected:<rejection_tag>"`.

**Definitions (stated for FR-131)**:

- **Denominator**: `runs` = every requested simulation; none are dropped.
  `probability_of_success = successes / runs`, where a run succeeds when its single-run
  `analyze` metrics say success: the retirement age is reached and no year has a spending
  shortfall (spending the portfolio down to exactly zero is still a success; a `Bankrupt` row
  implies a shortfall).
- `chance_of_retiring` = share of runs that reach the plan's retirement age within the horizon;
  `chance_of_bankruptcy` = share of runs that went `Bankrupt` in any year; bankruptcy-age
  statistics (`min_bankruptcy_age`, `max_bankruptcy_age`, `mean_bankruptcy_age`) are over the
  runs that went bankrupt (0 when none did).
- **Percentile**: `Pn` = the value at 0-based index `floor(n/100 × runs)` of the ascending-sorted
  values (`percentile_sorted`). Used for the final-balance figures and per-year balances.
- Totals (nominal cents, means over runs): `mean_final_balance_cents`,
  `median_final_balance_cents`, `p10_final_balance_cents`, `p90_final_balance_cents`,
  `final_balance_min_cents` / `final_balance_max_cents`, `mean_portfolio_at_retirement_cents`,
  `mean_lifetime_taxes_cents`, `mean_lifetime_penalties_cents`, `mean_total_shortfall_cents`,
  and `mean_metrics` (per-field mean of the runs' single-run `Metrics`; cents rounded to the
  nearest cent, age fields rounded, `success` true only when every run succeeded).
- **Retirement-age statistics** over the runs that reach the retirement age (0 when none):
  `retirement_age_min`, `retirement_age_max`, `retirement_age_mean`. Bankruptcy-age statistics
  over the runs that went bankrupt: `min_bankruptcy_age`, `max_bankruptcy_age`,
  `mean_bankruptcy_age`.
- `runs_with_tax_residual` / `max_tax_residual_cents`: runs in which some tax year settled with
  an unpaid residual beyond the $1 tolerance, and the largest such residual (FR-101).
- `trials: Vec<TrialStats>` — one per trial in trial-index order (`trial`, `success`,
  `final_balance_cents`, `portfolio_at_retirement_cents`, `lifetime_taxes_cents`,
  `total_shortfall_cents`, `bankruptcy_age`, `mean_stock_return`, `early_stock_return` (start year
  through the first retirement year inclusive; equals `mean_stock_return` if already retired),
  `tax_residual_cents`). With the master seed a trial index identifies its path exactly:
  `project_stochastic(plan, seed, trial)` reproduces it — the basis for sorting runs and
  drill-down (FR-134).
- `p10_final_trial`, `p50_final_trial`, `p90_final_trial`: the trial index behind each percentile
  of the final balance (ties → lowest trial index).
- `years: Vec<YearPercentiles>` — one per simulated year: `year`, `age`, `mean_balance_cents`,
  percentiles `p10/p25/p50/p75/p90_balance_cents`, `mean_taxes_cents`, `mean_withdrawals_cents`,
  `mean_spending_cents`, `prob_accumulation`, `prob_retirement`, `prob_bankrupt` (shares sum to 1).
- **Run context** for labelling the fan chart / table without another call: `start_year`,
  `start_age`, `retirement_age`, `end_age`, `rules_id`, **`country`** and **`province`**
  (`98bb41a`; province `None` for US).
- Provenance: `seed`, `rng_version`, `provider` (`"stochastic-philox4x32-10/v1"`).
- **Where the types live**: `MultiSummary`, `TrialStats` and `YearPercentiles` are defined in
  `planner.core.result` (`packages/core/result.blood`, since commit `16da60e`) — import them from
  `planner.core`, not `planner.engine`.

**Exposed in the CLI** (`planner.cli mc <plan.json> [--sims N] [--seed S] [--json]`): a text
summary (probability of success with successes/runs, chance of retiring and of bankruptcy,
final-balance median/mean/P10..P90, mean portfolio at retirement, mean lifetime taxes/penalties,
mean total shortfall, bankruptcy age, runs with tax residual, yearly P10/P50/P90 balance table)
or the `MultiSummary` as JSON.

**Return scenarios** (FR-124) are applied by the caller (§3): `project_scenario(plan, scenario)`
or `with_default_scenario(plan, scenario)`; view-only.

**Return scenarios** (FR-124) are applied by the caller (§3): `project_scenario(plan, scenario)`
or `with_default_scenario(plan, scenario)`; view-only.

**Return scenarios** (FR-124) are applied by the caller (§3): `project_scenario(plan, scenario)`
or `with_default_scenario(plan, scenario)`; view-only.

**Performance (QA, 2026-12-27)**: 500 runs of the demo plan take 0.79 s wall time including
process start; a single fixed projection of a 56-year plan takes 0.12 s. `project_many` is
sequential (no worker pool, progress or cancellation — FR-125).

**Exposed in the UI (FR-101, FR-134, commit `5d9d5ac`)**: settlement notes — a quiet line "Tax
settlement: all N tax years converged (up to P withdrawal pass(es) per year for tax)." when clean,
otherwise a card "Tax settlement — K year(s) ended with tax unpaid" listing year / unpaid $ /
passes; Monte Carlo — a warning line when runs left tax unpaid ("N of M runs settled with unpaid
tax beyond the $1 tolerance (largest $X)."), an "All simulations (N runs)" table sorted by Final
balance / Lifetime taxes / Bankruptcy age / Mean return / Early return (High to low / Low to
high), P10/P50/P90 run buttons, 60 visible rows, and a trial drill-down ("Monte Carlo trial #k —
single path") showing that trial's stats, cards, settlement notes, charts and yearly table.

**Exposed in the UI** (commit `fe86e63`): the **Tax & simulation** section has simulation-mode
tabs **Fixed returns / Stochastic / Monte Carlo** (written to `plan.simulation.mode`; historical
modes are not offered). The screen routes by mode: Fixed returns → `project_fixed`; Stochastic →
`project_stochastic(plan, plan.simulation.seed, 0)` (one seeded trial); Monte Carlo →
`project_many(plan, plan.simulation.sims, plan.simulation.seed)` using the plan's run count and
seed — showing Monte Carlo cards (Probability of success, Chance of bankruptcy, Median final
balance, Mean lifetime taxes), a **fan chart** (P10–P90 band, P50 median line) and a **yearly
bands table** (Year, Age, Mean balance, P10, P50, P90, Mean taxes, phase shares). The footer
shows the active mode.

**Not yet in M1**: parallel worker pool / progress / cancellation (FR-125); sorting runs and
drill-down in the CLI/UI (FR-134 — the data is in `MultiSummary.trials` and percentile trial ids,
but no sort control or per-trial view yet); volatility/correlation inputs (FR-126); historical
modes (rejected).

### 12.3 Historical backtest — [planned / rejected]

`HistoricalReturns` and `MonteCarloHistorical` plans are **rejected** (`unsupported_mode`): no
licensed monthly dataset is bundled (FR-121c, D-007). Specification when a dataset lands: each run
maps to a contiguous window; rows report the historical year each simulated year came from;
provenance lists the window and checksum.

### 12.4 `project_with_rates(plan, rates)`

Is the seam: a provider prepares one `MonthReturns` per month and the same loop runs —
deterministic for the same path; fails with `EngineError` (`UnsupportedCountry`, `UnsupportedMode`,
`ShortRatePath { need, got }`).

---

## 13.1 Chart ladder data (for the tax-overlay lines) **[implemented — data `f602b58`/`fc73ea2`; UI charts `6a3ec18` + `fcb877d`]**

The overlay lines drawn over the tax charts come from the same tables `settle` uses — no literals in
the UI:

- **US** (`planner.us`): `bracket_ladder(status, year, inflation_index) -> BracketLadder { ordinary:
  [Bracket { lower_cents, upper_cents, rate }] (7 brackets, the last unbounded with upper_cents 0),
  preferential: 3 brackets (LTCG/qualified dividends 0% / 15% / 20%), standard_deduction_cents }`;
  `ss_provisional_thresholds(status) -> (base, adjusted)` (statutory, not indexed);
  `irmaa_tiers(filing_status, year, inflation_index) -> [IrmaaTier { lower_cents, upper_cents,
  part_b_surcharge_cents, part_d_surcharge_cents }]` (six 2026 tiers);
  `marginal_rate_at(ordinary_taxable_income_cents, status, year, inflation_index)`.
- **Canada** (`planner.ca`): `bracket_ladder(province, year, inflation_index) -> BracketLadder
  { federal, provincial, federal_bpa_cents, provincial_bpa_cents, federal_age_amount_cents,
  federal_age_threshold_cents, provincial_age_amount_cents, provincial_age_threshold_cents,
  oas_clawback_threshold_cents, … (CPP/OAS thresholds) }` — brackets plus BPA / age-amount /
  OAS-clawback / CPP-OAS thresholds, all indexed like `settle()`.

**Chart-ready series (`0b73bab`, `planner.engine.chart_data(plan, projection) -> ChartData`)**:
`ChartData` carries `years`/`ages` plus `Series { id, label, values, color_slot }` groups:
net worth by account (`acct:<id>`, from `preprocess_plan`), net worth by category (`cat:cash`,
`cat:taxable`, `cat:tax_deferred`, `cat:tax_free`), net worth total and today's-dollar `net_worth_real`;
income components (`income:<id>` from `YearRow.income_parts`, including `income:salary_spouse` for a spouse's salary), spending components (`spending:<id>`
from `YearRow.expense_parts`), total income/spending, contributions employee/employer, growth,
withdrawals, taxes total and `tax_components` (`tax:federal`, `tax:capital_gains`, `tax:niit`,
`tax:state`, `tax:payroll`, `tax:penalties`, `tax:oas_clawback` — sum = `taxes_total`),
`taxes_cumulative`, `taxable_income`, `ordinary_taxable_income` (from `TaxYear.
ordinary_taxable_income_cents`), `agi`, `effective_rate`, `marginal_rate`, `aca_credit`,
`savings_rate`, `withdrawal_rate`, `stock_return`, `bond_return`, `cash_return`, `inflation`,
`shortfall`, `net_cash_flow`, `real_cagr` (cumulative today's-dollar CAGR of the total portfolio
from the first row), and the **tax-overlay series** (`fc73ea2`): `bracket_tops` — one `Series` per
closed ordinary bracket (`bracket:<rate percent>` e.g. `bracket:12`, `bracket:20.5`; values = the
bracket's upper bound in taxable-income cents for that year, indexed like settlement; US =
federal ordinary brackets for the filing status, CA = federal brackets, from
`planner.us/ca.bracket_ladder`, unbounded top bracket omitted) and `deduction_allowance` (US =
standard deduction + the age-65 additional amount applied that year; CA = federal BPA maximum,
phase-out not reflected). All-zero components are omitted. QA added chart_data invariants over
all fixtures (`1d73921`: lengths = rows, stacks sum to totals, components sum to row totals incl.
OAS clawback, real CAGR, net cash flow). The UI charts (`6a3ec18`
and `fcb877d`, `packages/ui/charts.blood` + `draw_results.blood`) render these series as gradient
area/bar marks, smooth curves, hover-crosshair nearest-year caption readouts, clickable legend
chips (session-only), and MC P10–P90 / P25–P75 bands with P50 glow and a mean line. `fcb877d`
draws the **bracket overlay**: the *Taxable income vs bracket tops* card plots
`ordinary_taxable_income` against the `bracket_tops` horizontal threshold lines (each toggleable;
US federal / CA federal ladder) with hover reading year, age, ordinary taxable income,
`deduction_allowance`, `marginal_rate` and the next bracket top; the taxes card stacks
`tax_components` with an effective-rate line and a **marginal-rate step** line; the portfolio
legend lists every net-worth account (up to six) plus a `Real (today's $)` chip toggling nominal
vs `net_worth_real`. `2f9d8d7` finishes the wish-list: the bracket card draws the
`deduction_allowance` line and adds a `Bracket tops` master toggle (all bracket lines at once);
the taxes ticks row scales effective and marginal maxima; the MC fan adds a phase-share strip
under the bands (Accumulation / Retirement / Bankrupt from `YearPercentiles` shares); every chart
plays a one-shot grow-in reveal (`v.spring` + canvas clip; snaps under reduced motion). **Still
pending (P1 chart types):** time-range selector, returns/contributions/withdrawals charts with RMD
marker, phase distribution chart, donut, NIIT/SS reference lines. QA pins the `chart_data` invariants (`1d73921`) and the bracket-overlay values
against the ladders (`0ae87bf`).

## 13. Sources and verification

| Ruleset / area | Year / version | Source (cited in code) | Status |
|---|---|---|---|
| US federal | 2026, `us-federal-2026.v1` | IRS Rev. Proc. 2025-32 (brackets, standard deduction, LTCG thresholds); IRC 86 + Pub 915 (Social Security); IRC 1411 (NIIT); IRC 3101 + SSA wage base $184,500 (FICA); IRC 1211/1212 (capital losses); Pub 590-B Table III (RMDs); Notice 2025-67 + Rev. Proc. 2025-19 (limits); IRC 72(t)/223(f)(4)/408A(d)(2) (penalties). Exact citations in `packages/us/lib.blood` and §10.0 | **implemented** in `planner.us` (30 tests), called by the engine |
| Engine M0 + M1 | 0.2.0 | `packages/engine/{lib,sim,returns,money,rng,mc}.blood`; `engine_tests.blood` (drawdown, contributions, waterfall, leftover, match, inflation, spending steps, streams, RMD, basis, withdrawal orders, shortfall/bankruptcy, withholding refund, debt, determinism, conservation, already-retired, shared limits, return override, disabled items, Canada rejection, short-rate error, settlement notes/residual) and `mc_tests.blood` (Philox vectors, stream layout, Box–Muller, distribution/correlation, lognormal, determinism, path shape, project_many) | **implemented** |
| Monte Carlo RNG | `RNG_VERSION 1`, provider `stochastic-philox4x32-10/v1` | Philox4x32-10 (Salmon et al. SC'11); volatility/correlation constants in `rng.blood` (§12.1) | **implemented** |
| Canada | 2026, `ca-2026.v1` | CRA / Revenu Québec / ESDC tables and ITA sections (see §11.0); `packages/ca/lib.blood` (24 tests in `ca_tests.blood`, 8 QA oracles in `fixtures/ca-tax/cases.json`) | **implemented** in `planner.ca` and wired into the engine (`country.blood`, 8 CA engine tests, commit `a20c746`) |
| Historical market data | — | To be selected; licensed, attributed, checksummed (D-007) | **rejected** (`unsupported-simulation-mode`); planned |

Verification (FR-183, QA-owned): independent hand-checked fixtures in `fixtures/<name>/`
(`plan.json` + `expected.json` with the hand arithmetic: zero-return-savings-drawdown,
single-401k-contribution-growth, retirement-spend-down-order, rmd, rmd-with-returns,
capital-gains-basis, employer-match, shortfall-bankruptcy, cash-vs-taxable-order,
unpaid-tax-residual, the seven Canada acceptance fixtures ca-savings-drawdown, ca-rrif-minimums,
ca-cpp-oas, ca-tfsa-order, ca-contribution-limits, ca-retirement, ca-oas-clawback, plus the
rule-only cases `ss-taxation` (US) and `ca-tax` (Canada)) and row-level invariants in
`packages/qa/qa_tests.blood` (no negative balances, conservation, determinism, seeded Monte
Carlo repeatability, settlement convergence, dividend-character and short-return-path oracles).
QA's own verification record is [`docs/qa/feature-status.md`](qa/feature-status.md) (owner:
thing4) — it says whether a requirement was independently verified; this page says how the
calculation works. QA verification snapshot (`docs/qa/feature-status.md`, refreshed at `2fdd849`: tax-review oracles
for US NIIT/loss netting/Pub 915/SS/brackets/payroll and CA Manitoba 47k/100k + BPAMB, BPAF,
Ontario reduction/surtax/OHP tiers, BC reduction, clawback prior-year, RRIF factors, 13
provincial tables; `ca-retirement` fixture; FR-011/048 verified): 26 ✅ verified / 54 ◐ partial /
40 ⬜ not started across the 120 FRs QA covers. After UI `48613be` (country selector + checklist)
`blood check` ok; `blood test` → 259 picked: 258 passed, 0 failed, 1 refused (QA FR-124 scenario
call arity — thing4 fixing). See `docs/features-status.md` for the FR-by-FR status.
