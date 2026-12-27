# BloodLoss — agent guide

A machine-facing guide to BloodLoss: how to build it, how a `Plan` document is shaped, how to run
the engine from Blood code, what the CLI offers, and what errors mean. Every statement here is
checked against the source in `packages/`; when behaviour is only a contract (a stub not implemented
yet) it is marked **contract** or **planned**.

**Status legend used in this file**

| Mark | Meaning |
|---|---|
| **works** | Implemented and covered by passing tests in `packages/core` |
| **contract** | Type/signature exists in the package; behaviour is a stub or placeholder |
| **planned** | Named here because a package owner is building it; not callable today |

Last checked against `packages/core` commit `0dd2719` (see `git log`). If code and this file
disagree, the code wins — message the documenter (`documenter`) with the correction.

---

## 1. Build, check, test

Blood must be on `PATH`: `export PATH="$HOME/.blood/bin:$PATH"` (Blood 0.0.25).
Run everything from the repository root (it contains `workspace.blood`).

| Goal | Command |
|---|---|
| Typecheck everything | `blood check` |
| Typecheck one package (fast) | `blood check packages/core` (or a symbol, `blood check planner.core.validate`) |
| Run every test | `blood test` |
| Run one package's tests | `blood test packages/core` |
| Filter tests by name | `blood test packages/core -k "money"` |
| List tests without running | `blood test --list` |
| Build the native app | `blood build -o bloodloss` (entry `apps/native`; **planned** — fails today) |
| Build the web Wasm module | `blood build apps/web.surface --cdylib --target wasm32-unknown-unknown -o apps/web/dist/surface.wasm` (**planned**) |
| Run a Blood program in this workspace | `blood run <namespace.main> -- <args>` |
| Print a symbol's signature/docs | `blood show planner.core.Plan --docs` |
| Print a package outline | `blood map packages/core --outline` |

`blood test` with no matching tests exits with code `2` (not `1`). Piped output is compact.
Native builds need Clang 16+ (see README "Install Blood").

Package namespace → folder: `planner.core` → `packages/core`, `planner.engine` → `packages/engine`,
`planner.us` → `packages/us`, `planner.ca` → `packages/ca`, `planner.ui` → `packages/ui`,
`planner.cli` → `packages/cli`.

---

## 2. The Plan JSON document

A plan is one JSON object serialised from `planner.core.Plan` (`packages/core/model.blood`) with
`std.json.encode` / `std.json.encode_pretty` and read back with
`std.json.decode<planner.core.Plan>(text)`.

### 2.1 Encoding rules (verified)

| Blood construct | JSON |
|---|---|
| struct | object with every field, in declaration order (`cost_basis_cents: null` when unset) |
| unit enum variant (`.Start`, `.Yearly`, `.FixedAge`-less) | string: `"Start"`, `"Yearly"`, `"Traditional401k"`, `"Us"`, `"MarriedFilingJointly"` |
| variant with payload (`.FixedAge { age: 65 }`, `.Age { age: 67 }`) | single-key object: `{"FixedAge": {"age": 65}}`, `{"Age": {"age": 67}}` |
| `Option<T>` | `null` or the value (`"end": "Retirement"`, `"start": {"Age": {"age": 67}}`, `"cost_basis_cents": 4500000`) |
| `Vec<T>` | array (`[]` when empty) |
| `i64` / `u32` / `f64` / `bool` / `str` | number / number / number / boolean / string |

Decoding (`std.json.decode<Plan>`):

- **Missing fields that have a default** (all fields below marked with a default) are filled with
  the default. `{"name":"Mini","members":[{"birth_year":1980,"retirement_age":65}]}` decodes fine.
- **Missing fields without a default** fail: `Bad { at: 12, field: Some { value: birth_year },
  expected: i32, found: Missing }`. Fields with no default: `Member.birth_year`,
  `Member.retirement_age`, `Account.id`, `Account.name`, `Account.kind`, `IncomeStream.id`,
  `IncomeStream.name`, `IncomeStream.kind`, `IncomeStream.amount_cents`, `Expense.id`,
  `Expense.name`, `Expense.amount_cents`, `Debt.id`, `Debt.name`, `Debt.balance_cents`,
  `Debt.apr`, `Debt.monthly_payment_cents`, `PhysicalAsset.id`, `PhysicalAsset.name`,
  `PhysicalAsset.purchase_price_cents`, `ContributionRule.id`, `ContributionRule.account_id`,
  `ContributionRule.rank`, `ContributionRule.amount`, `SpendingStep.from_age`,
  `SpendingStep.annual_cents`.
- **Unknown fields are ignored** (no error).
- A wrong enum variant or wrong type fails with the field path, e.g.
  `Bad { at: 52, field: Some { value: kind }, expected: AccountKind, found: Str }`.
- `std.json.decode` only parses; **call `planner.core.validate(plan)`** to get the semantic issues
  (§2.4). An empty list means valid.
- Enum names are case-sensitive and match the Blood enum exactly (see the reference tables).

### 2.2 Units and conventions

- **Money**: integer cents (`*_cents: i64`). `$12,000.00` → `1200000`. Never floats.
- **Rates**: decimal fractions: `0.05` = 5%. Fields whose name says `percent` or `_percent` are
  0..=100 numbers (`percent_bonds: 20.0` = 20% bonds; `MatchTier.up_to_salary_percent: 0.05` is
  **not** a fraction — it is already a percentage, 0.05 = "of 5% of salary").
- **Months**: `start_month`, `birth_month`, `TimePoint.Date.month` are 1..=12.
- **Ages**: integer years (`u8`). Age at a date is derived from `birth_year`/`birth_month`
  (`planner.core.Member.age_at(member, year, month)`), never stored as a degraded float.
- **"Today"** is `plan.start_year`/`plan.start_month`; the engine never reads the clock.
- **Inflation-adjusted amounts** are stated in the plan's start-year dollars (today's dollars) and
  grow with the simulated inflation. **Fixed nominal** amounts never change.
- **Dates in time points** are calendar months (`{"Date":{"year":2030,"month":6}}`).

### 2.3 Annotated example

This is the JSON of `planner.core.demo_us()` — a valid single-person US plan (values are nominal
cents; comments explain fields, they are not part of the file):

```jsonc
{
  "schema_version": 1,
  "name": "Demo plan",
  "country": "Us",                      // Us | Ca
  "start_year": 2026,                   // first simulated calendar year ("today")
  "start_month": 1,                     // 1..12
  "members": [
    {
      "name": "Primary",
      "birth_year": 1991,               // required; age at start = 2026-1991 = 35 (birth_month 1)
      "birth_month": 1,                 // 1..12, default 1
      "retirement_age": 65,             // required; >= current age, < life_expectancy
      "life_expectancy": 90,            // 50..110, > current age; last simulated year
      "salary_cents": 12000000,         // $120,000 gross salary in today's dollars (wages)
      "salary_growth_rate": 0.01        // real raise on top of inflation
    }
  ],
  "strategy": { "FixedAge": { "age": 65 } },   // or {"SwrTarget":{"rate":0.04}}
  "accounts": [
    {
      "id": "acct-401k", "name": "401(k)", "kind": "Traditional401k",
      "balance_cents": 18000000, "percent_bonds": 20.0,
      "cost_basis_cents": null,            // taxable only; null = defaults to balance
      "contribution_basis_cents": null,    // Roth only
      "withdrawal_start_age": null,        // null = kind default (60 for 401k/403b/IRA, 65 HSA, 71 RRSP/LIRA)
      "expected_return": null,             // null = driven by allocation + market assumptions
      "owner": 0,                          // index into members
      "disabled": false
    },
    {
      "id": "acct-roth", "name": "Roth IRA", "kind": "RothIra",
      "balance_cents": 4500000, "percent_bonds": 10.0,
      "cost_basis_cents": null, "contribution_basis_cents": 3000000,
      "withdrawal_start_age": null, "expected_return": null, "owner": 0, "disabled": false
    }
    // + acct-taxable (TaxableBrokerage, cost_basis_cents 4500000) and acct-savings (Savings)
  ],
  "incomes": [],                         // see §2.4 IncomeStream
  "expenses": [
    {
      "id": "exp-living", "name": "Living expenses",
      "amount_cents": 6000000,           // $60,000 per payment
      "frequency": "Yearly",             // OneTime|Yearly|Quarterly|Monthly|Biweekly|Weekly
      "start": "Start",                  // TimePoint
      "end": "Retirement",               // required for recurring streams
      "inflation_adjusted": true,
      "growth_rate": 0.0,
      "kind": "Essential",               // Essential | Discretionary
      "disabled": false
    }
  ],
  "debts": [],
  "physical_assets": [],
  "contribution_rules": [
    {
      "id": "rule-401k", "account_id": "acct-401k", "rank": 0,
      "amount": { "DollarAmount": { "cents": 2350000 } },  // $23,500/yr
      "max_balance_cents": null, "income_id": null,
      "employer": {
        "flat_salary_percent": 0.0,
        "match_tiers": [
          { "rate": 1.0, "up_to_salary_percent": 0.03 },   // 100% of first 3% of salary
          { "rate": 0.5, "up_to_salary_percent": 0.05 }    // 50% of next 2% (bound is cumulative)
        ],
        "annual_cap_cents": null
      },
      "disabled": false
    },
    { "id": "rule-roth", "account_id": "acct-roth", "rank": 1,
      "amount": { "DollarAmount": { "cents": 750000 } },
      "max_balance_cents": null, "income_id": null, "employer": null, "disabled": false },
    { "id": "rule-taxable", "account_id": "acct-taxable", "rank": 2,
      "amount": { "PercentRemaining": { "percent": 50.0 } },
      "max_balance_cents": null, "income_id": null, "employer": null, "disabled": false }
  ],
  "leftover": "Save",                    // Save | Spend — what to do with unallocated surplus
  "spending": {
    "mode": "WithdrawalRate",            // WithdrawalRate | Amount
    "withdrawal_rate": 0.04,
    "annual_cents": 0,                   // Amount mode base spending (today's dollars, after tax)
    "steps": []                          // Amount mode: [{"from_age":80,"annual_cents":4800000}]
  },
  "market": {
    "stock_return": 0.07, "stock_yield": 0.015,
    "bond_return": 0.04, "bond_yield": 0.035,
    "cash_return": 0.03, "inflation": 0.025
  },
  "tax": {
    "filing_status": "Single",           // Single | MarriedFilingJointly | HeadOfHousehold
    "state_tax_rate": 0.05               // flat placeholder state rate on ordinary income
  },
  "simulation": {
    "mode": "FixedReturns",              // FixedReturns|StochasticReturns|HistoricalReturns|MonteCarloStochastic|MonteCarloHistorical
    "seed": 9521,                        // 1..99999
    "sims": 500,                         // 1..10000 Monte Carlo runs
    "historical_start_year": null,
    "historical_retirement_year": null
  }
}
```

### 2.4 Field reference

Every struct below is in `packages/core/model.blood`. "Default" is what appears in JSON when the
field is omitted on decode; "—" means the field is required on decode.

#### Top level — `Plan`

| Field | Type | Default | Notes |
|---|---|---|---|
| `schema_version` | `u32` | `1` | |
| `name` | `str` | `"My plan"` | |
| `country` | `Country` | `Us` | `Us` \| `Ca`. Account kinds must match the country (§2.5) |
| `start_year` | `i32` | `2026` | First simulated calendar year |
| `start_month` | `u8` | `1` | 1..12 |
| `members` | `Vec<Member>` | `[]` | index 0 is the primary member; validation requires ≥ 1 |
| `strategy` | `RetirementStrategy` | `FixedAge { age: 65 }` | `FixedAge { age }` or `SwrTarget { rate }` |
| `accounts` | `Vec<Account>` | `[]` | |
| `incomes` | `Vec<IncomeStream>` | `[]` | |
| `expenses` | `Vec<Expense>` | `[]` | |
| `debts` | `Vec<Debt>` | `[]` | |
| `physical_assets` | `Vec<PhysicalAsset>` | `[]` | |
| `contribution_rules` | `Vec<ContributionRule>` | `[]` | applied in ascending `rank` |
| `leftover` | `LeftoverRule` | `Save` | `Save` \| `Spend` |
| `spending` | `SpendingSettings` | see below | |
| `market` | `MarketAssumptions` | see below | |
| `tax` | `TaxSettings` | see below | |
| `simulation` | `SimulationSettings` | see below | |

#### `Member` (first = primary; its age drives labels and life expectancy end)

| Field | Type | Default | Notes |
|---|---|---|---|
| `name` | `str` | `"Primary"` | |
| `birth_year` | `i32` | — | Age at start = `start_year - birth_year` minus 1 if `start_month < birth_month` |
| `birth_month` | `u8` | `1` | 1..12 |
| `retirement_age` | `u8` | — | ≥ current age, < `life_expectancy` |
| `life_expectancy` | `u8` | `90` | 50..110, > current age; the plan horizon is its birthday month in that year |
| `salary_cents` | `i64` | `0` | gross annual salary in today's dollars; taxed as wages when > 0 |
| `salary_growth_rate` | `f64` | `0.0` | real annual growth above inflation |

#### `Account`

| Field | Type | Default | Notes |
|---|---|---|---|
| `id` | `str` | — | unique among accounts |
| `name` | `str` | — | |
| `kind` | `AccountKind` | — | see table below; must match `plan.country` |
| `balance_cents` | `i64` | `0` | ≥ 0 |
| `percent_bonds` | `f64` | `0.0` | 0..=100 (% in bonds; rest stocks). `Savings` ignores it and earns the cash return |
| `cost_basis_cents` | `Option<i64>` | `null` | taxable accounts: 0..=`balance_cents`; null = balance |
| `contribution_basis_cents` | `Option<i64>` | `null` | Roth accounts: direct contributions; 0..=`balance_cents` |
| `withdrawal_start_age` | `Option<u8>` | `null` | null = kind default (`AccountKind.default_withdrawal_age`: 60 for 401k/403b/IRA, 65 HSA, 71 RRSP/LIRA) |
| `expected_return` | `Option<f64>` | `null` | accumulation return override; null = allocation + market assumptions |
| `owner` | `u8` | `0` | index into `members` |
| `disabled` | `bool` | `false` | |

`AccountKind` → tax treatment (`AccountKind.tax_treatment()`):

| Kind | Treatment | Country | Default withdrawal age |
|---|---|---|---|
| `Savings` | `Cash` | US/CA | — |
| `TaxableBrokerage` | `Taxable` | US | — |
| `Traditional401k`, `Traditional403b`, `TraditionalIra` | `Pretax` | US | 60 |
| `Roth401k`, `Roth403b`, `RothIra` | `Roth` | US | — |
| `Hsa` | `Hsa` | US | 65 |
| `Rrsp`, `EmployerRrsp`, `Rrif`, `Lira`, `Lif`, `Fhsa` | `Pretax` | CA | 71 for RRSP/LIRA |
| `Tfsa` | `Roth` | CA | — |
| `NonRegistered` | `Taxable` | CA | — |

#### `IncomeStream`

| Field | Type | Default | Notes |
|---|---|---|---|
| `id` | `str` | — | unique among incomes |
| `name` | `str` | — | |
| `kind` | `IncomeKind` | — | `Wage` \| `SocialSecurity` \| `Pension` \| `Annuity` \| `TaxFree` \| `OtherIncome` \| `Rental` \| `SelfEmployment` |
| `amount_cents` | `i64` | — | per payment, pre-tax; `> 0`. For `Yearly`, the annual amount |
| `frequency` | `Frequency` | `Yearly` | `OneTime` \| `Yearly` \| `Quarterly` (4) \| `Monthly` (12) \| `Biweekly` (26) \| `Weekly` (52) |
| `start` | `TimePoint` | `Retirement` | |
| `end` | `Option<TimePoint>` | `null` | **required for recurring streams** (use `LifeExpectancy` for lifelong); last payment is before this point |
| `inflation_adjusted` | `bool` | `true` | true: amount is in today's dollars and rises with inflation; false: fixed nominal |
| `growth_rate` | `f64` | `0.0` | real growth on top of inflation (ignored when `inflation_adjusted` is false) |
| `withholding_rate` | `f64` | `0.0` | 0..=0.5 (0..50%) |
| `owner` | `u8` | `0` | member index |
| `disabled` | `bool` | `false` | |

#### `Expense`

| Field | Type | Default | Notes |
|---|---|---|---|
| `id` | `str` | — | |
| `name` | `str` | — | |
| `amount_cents` | `i64` | — | per payment; `>= 0` |
| `frequency` | `Frequency` | `Yearly` | |
| `start` | `TimePoint` | `Start` | |
| `end` | `Option<TimePoint>` | `null` | required for recurring expenses |
| `inflation_adjusted` | `bool` | `true` | |
| `growth_rate` | `f64` | `0.0` | |
| `kind` | `ExpenseKind` | `Essential` | `Essential` \| `Discretionary` |
| `disabled` | `bool` | `false` | |

#### `TimePoint`

| Form | JSON | Meaning |
|---|---|---|
| `Start` | `"Start"` | the plan start month |
| `Retirement` | `"Retirement"` | the primary member's retirement month (from `strategy`) |
| `LifeExpectancy` | `"LifeExpectancy"` | the primary member's last month (plan end) |
| `Date { year, month }` | `{"Date":{"year":2030,"month":6}}` | explicit calendar month |
| `Age { age }` | `{"Age":{"age":67}}` | the primary member's birthday month in the year they turn `age` |

#### `Debt`

| Field | Type | Default | Notes |
|---|---|---|---|
| `id`, `name` | `str` | — | |
| `balance_cents` | `i64` | — | ≥ 0 |
| `apr` | `f64` | — | 0..=0.4 |
| `interest_type` | `InterestType` | `Compound` | `Simple` \| `Compound` |
| `compounding` | `Compounding` | `Monthly` | `Daily` \| `Monthly` |
| `monthly_payment_cents` | `i64` | — | ≥ 0 |
| `start` | `TimePoint` | `Start` | |
| `disabled` | `bool` | `false` | |

#### `PhysicalAsset`

| Field | Type | Default | Notes |
|---|---|---|---|
| `id`, `name` | `str` | — | |
| `kind` | `AssetKind` | `Other` | `PrimaryResidence` \| `Other` |
| `purchase_price_cents` | `i64` | — | `> 0` |
| `market_value_cents` | `Option<i64>` | `null` | optional current value |
| `appreciation_rate` | `f64` | `0.0` | real annual appreciation (0.03 = 3% above inflation) |
| `purchase` | `TimePoint` | `Start` | `Start` = already owned |
| `sale` | `Option<TimePoint>` | `null` | null = never sold |
| `payment` | `PaymentMethod` | `Cash` | `Cash` or `Loan { down_payment_cents, loan_balance_cents, apr, monthly_payment_cents }` (JSON: `{"Loan":{...}}`) |
| `disabled` | `bool` | `false` | |

Loan constraints: `down_payment_cents >= 0`, `loan_balance_cents > 0`,
`down_payment_cents + loan_balance_cents == purchase_price_cents`, `apr` 0..=0.25,
`monthly_payment_cents > 0`.

#### `ContributionRule`

| Field | Type | Default | Notes |
|---|---|---|---|
| `id` | `str` | — | unique among rules |
| `account_id` | `str` | — | must exist in `accounts` |
| `rank` | `u32` | — | order of application, ascending |
| `amount` | `ContributionAmount` | — | `DollarAmount { cents }` (`cents > 0`, annual target paid monthly) \| `PercentRemaining { percent }` (0..=100 of the month's remaining surplus) \| `Unlimited` (as much as limits and caps allow) |
| `max_balance_cents` | `Option<i64>` | `null` | stop contributing once the account reaches this balance; `> 0` |
| `income_id` | `Option<str>` | `null` | link the rule to an income stream (percent-of-salary and employer formulas use its salary); must exist in `incomes` |
| `employer` | `Option<EmployerFormula>` | `null` | see below |
| `disabled` | `bool` | `false` | |

`EmployerFormula`: `flat_salary_percent` (default `0.0`; non-elective share of salary),
`match_tiers` (default `[]`; `MatchTier { rate, up_to_salary_percent }` — `rate` is the share of the
employee contribution matched, `up_to_salary_percent` is a cumulative bound as a percentage of
salary), `annual_cap_cents` (default `null`; dollar cap on the match portion per year).

#### `SpendingSettings` and `MarketAssumptions`

| Field | Type | Default | Notes |
|---|---|---|---|
| `spending.mode` | `SpendingMode` | `WithdrawalRate` | `WithdrawalRate`: spend `withdrawal_rate` × portfolio at retirement (pre-tax). `Amount`: spend `annual_cents` in today's dollars after tax, grossed up for tax |
| `spending.withdrawal_rate` | `f64` | `0.04` | 0..=0.2 in `WithdrawalRate` mode |
| `spending.annual_cents` | `i64` | `0` | ≥ 0 in `Amount` mode |
| `spending.steps` | `Vec<SpendingStep>` | `[]` | `{ from_age, annual_cents }` — age-based changes in Amount mode |
| `market.stock_return` | `f64` | `0.07` | nominal annual total return |
| `market.stock_yield` | `f64` | `0.015` | dividend/yield share; must be ≤ `stock_return` |
| `market.bond_return` | `f64` | `0.04` | |
| `market.bond_yield` | `f64` | `0.035` | must be ≤ `bond_return` |
| `market.cash_return` | `f64` | `0.03` | |
| `market.inflation` | `f64` | `0.025` | 0..=0.2 |

#### `TaxSettings` and `SimulationSettings`

| Field | Type | Default | Notes |
|---|---|---|---|
| `tax.filing_status` | `FilingStatus` | `Single` | `Single` \| `MarriedFilingJointly` \| `HeadOfHousehold` |
| `tax.state_tax_rate` | `f64` | `0.0` | flat placeholder state tax on ordinary income after the federal standard deduction |
| `simulation.mode` | `SimulationMode` | `FixedReturns` | `FixedReturns` \| `StochasticReturns` \| `HistoricalReturns` \| `MonteCarloStochastic` \| `MonteCarloHistorical` |
| `simulation.seed` | `u64` | `9521` | 1..99999 |
| `simulation.sims` | `u32` | `500` | 1..10000 |
| `simulation.historical_start_year` | `Option<i32>` | `null` | start-year override for historical mode |
| `simulation.historical_retirement_year` | `Option<i32>` | `null` | retirement-year override for historical mode |

### 2.5 Validation (`planner.core.validate(plan) -> Vec<Issue>`)

`Issue` is `{ field: str, message: str }`. An empty `Vec` means the plan is valid. Rules
(`packages/core/validate.blood`), exactly as implemented:

| Field reported | Rule |
|---|---|
| `members` | at least one member (returns immediately if none) |
| `members[0].birth_year` | current age at start must be 18..=100 |
| `members[0].life_expectancy` | 50..=110; must be > current age |
| `members[0].retirement_age` | ≥ current age; must be < `life_expectancy` (when life expectancy > current age) |
| `members[0].salary_cents` | ≥ 0 |
| `start_month` | 1..=12 |
| `accounts` | id not empty; no duplicate account id |
| `account <id>` | balance ≥ 0; `percent_bonds` 0..=100; kind matches country; cost basis 0..=balance; contribution basis 0..=balance |
| `incomes` | no duplicate income id |
| `income <id>` | `amount_cents` > 0; withholding 0..=0.5; recurring income (`frequency != OneTime`) must have an `end` |
| `expense <id>` | amount ≥ 0; recurring expense must have an `end` |
| `debt <id>` | balance ≥ 0; APR 0..=0.4; monthly payment ≥ 0 |
| `asset <id>` | purchase price > 0; loan: down ≥ 0, loan > 0, down + loan = price, APR 0..=0.25, payment > 0 |
| `contribution_rules` | no duplicate rule id |
| `rule <id>` | account exists; `DollarAmount` cents > 0; `PercentRemaining` 0..=100; `income_id` exists; `max_balance_cents` > 0 |
| `market.stock_yield`, `market.bond_yield` | yield ≤ total return |
| `market.inflation` | 0..=0.2 |
| `spending.withdrawal_rate` | 0 < rate ≤ 0.2 (WithdrawalRate mode) |
| `spending.annual_cents` | ≥ 0 (Amount mode) |
| `simulation.sims` | 1..=10000 |
| `simulation.seed` | 1..=99999 |

Not checked by `validate` today: duplicate expense/debt/physical-asset ids, `owner` index bounds,
`withdrawal_start_age` sanity, `spending.steps` ordering/duplicates. Do not rely on them being
rejected; the engine's own checks are listed in `docs/features-status.md` as they land.

Account-kind vs country (`account_matches_country`): US rejects `Rrsp`, `EmployerRrsp`, `Tfsa`,
`Rrif`, `Lira`, `Lif`, `Fhsa`, `NonRegistered`; Canada rejects `Savings`, `TaxableBrokerage`,
`Traditional401k`, `Traditional403b`, `TraditionalIra`, `Hsa`, `Roth401k`, `Roth403b`, `RothIra`.

---

## 3. Result shapes (`packages/core/result.blood`)

What a projection returns — the contract the CLI and UI read. All are `std.Json`-serialisable.

```jsonc
// Projection
{
  "rows": [ /* YearRow, one per simulated calendar year */ ],
  "context": {
    "start_year": 2026, "end_year": 2076,
    "start_age": 35, "retirement_age": 65, "end_age": 90,
    "rules_id": "us-federal-2026.v1"        // which tax ruleset produced the numbers
  }
}
```

`YearRow` — one simulated year (`age` = primary member's age at the end of the year,
`phase` = `Accumulation` | `Retirement` | `Bankrupt`):

| Field | Type | Meaning |
|---|---|---|
| `year`, `age` | `i32`, `u8` | calendar year; primary member's age at year end |
| `phase` | `Phase` | |
| `total_balance_cents` | `i64` | sum of account balances at year end |
| `accounts` | `Vec<AccountYear>` | per account: `account` (index into `plan.accounts`), `balance_cents`, `contributions_cents`, `employer_cents`, `withdrawals_cents`, `growth_cents`, `realized_gains_cents` |
| `income_cents`, `expenses_cents` | `i64` | cash received; spending paid |
| `contributions_cents` | `i64` | employee + employer contributions |
| `withdrawals_cents` | `i64` | withdrawals from accounts |
| `taxes` | `TaxYear` | `gross_income_cents`, `agi_cents`, `taxable_income_cents`, `federal_tax_cents`, `capital_gains_tax_cents`, `niit_cents`, `state_tax_cents`, `payroll_tax_cents`, `penalties_cents`, `total_tax_cents`, `effective_rate`, `marginal_rate`, `ss_taxable_cents`, `withholding_cents` |
| `shortfall_cents` | `i64` | spending that could not be paid |
| `spending_target_cents` | `i64` | the year's spending goal (nominal) |
| `inflation_index` | `f64` | cumulative CPI factor since plan start (start = 1.0) |
| `stock_return`, `bond_return`, `cash_return`, `inflation` | `f64` | the rates applied that year (annual, nominal) |

`Metrics` — headline numbers for one projection (nominal cents unless noted): `success`,
`retirement_age`, `years_to_retirement`, `portfolio_at_retirement_cents`, `final_balance_cents`,
`bankruptcy_age`, `lifelong_taxes_cents`, `lifelong_penalties_cents`, `lifetime_growth_cents`,
`lifetime_contributions_cents`, `lifetime_withdrawals_cents`, `total_shortfall_cents`,
`retirement_spending_cents`.

Exact JSON field names equal the field names above. In `YearRow`, `year` and `age` are required on
decode; every other field has a default. In `Projection`, `rows` and `context` default. `Metrics`
is not produced by any function yet (the analysis layer is **planned**).

---

## 4. Calling the engine from Blood

```blood
namespace mytool
// package.blood: deps: [Dep { name: "planner.core" }, Dep { name: "planner.engine" }, Dep { name: "planner.us" }]

pub fn run(plan_text: str) -> str {
    let plan = std.json.decode<planner.core.Plan>(plan_text) ?? planner.core.Plan {}
    let issues = planner.core.validate(plan)
    if issues.len() > 0 {
        return "invalid: ${issues[0].field}: ${issues[0].message}"
    }
    let projection = planner.engine.project_fixed(plan)     // contract: empty rows until thing1 lands
    std.json.encode(projection)
}
```

What exists in `planner.engine` today (`packages/engine/lib.blood`):

| Function | Status | Contract |
|---|---|---|
| `engine_version() -> str` | works | `"0.1.0"` |
| `project_fixed(plan: planner.core.Plan) -> planner.core.Projection` | **contract** | deterministic fixed-return projection; returns `Projection {}` today |

What exists in `planner.us` today (`packages/us/lib.blood`), the interface the engine calls:

| Function | Status | Contract |
|---|---|---|
| `RULES_YEAR: i32` | works | `2026` |
| `rules_id() -> str` | works | `"us-federal-2026.v1"` |
| `rmd_start_age(birth_year: i32) -> u8` | works | SECURE 2.0: 75 for born ≥ 1960, else 73 |
| `rmd_divisor(age: u8) -> f64` | **contract** | IRS Uniform Lifetime Table; `0.0` below start age; today returns `26.5` for age ≥ 73 |
| `contribution_limit(kind, age, year, inflation_index) -> i64` | **contract** | annual limit in cents; today returns `0` |
| `early_penalty_rate(kind, age) -> f64` | **contract** | additional-tax rate for an early withdrawal; today returns `0.0` |
| `settle(facts: TaxFacts) -> TaxResult` | **contract** | one tax year's federal + flat state + payroll tax; today echoes withholding and early penalty only |

`planner.ca` is an empty `namespace planner.ca` (placeholder).

The engine will add multi-run and provider entry points (`project_many`, return providers,
`Metrics` computation) as it is implemented — the design is in `ARCHITECTURE.md`; this section is
updated when the signatures land. Check with `blood show planner.engine` for the current list.

### Running from the shell without writing a package

Inside this workspace, `blood run planner.cli.main -- <args>` runs the CLI (see §5). To run an
ad-hoc program, add a temporary workspace member folder under `packages/` with a `package.blood`
that depends on `planner.core` (`Dep { name: "planner.core", source: .Path { path: "../core" } }`),
`blood run <namespace.main>` from that folder, then delete it. (A package outside the workspace
tree cannot path-depend on a workspace member — Blood requires both in one workspace.)

---

## 5. CLI

*Status: **planned** — `packages/cli` (`planner.cli`) is being built by the CLI owner (thing4).
Today `planner.cli.main` is a placeholder that prints its arguments. **This section is a draft and
will be replaced by the real command reference as soon as the CLI lands.***

Intended shape (to be confirmed against `blood run planner.cli.main -- --help`):

```sh
blood build planner.cli.main -o bloodloss-cli          # or: blood run planner.cli.main -- ...
./bloodloss-cli project plan.json                      # Projection JSON to stdout
./bloodloss-cli project plan.json --csv > rows.csv     # year rows as CSV
./bloodloss-cli validate plan.json                     # exit 0 + "ok", or issues + exit 1
./bloodloss-cli demo --us > demo.json                  # write a built-in demo plan (planner.core.demo_us)
```

Arguments: `std.os.args()[0]` is the **first argument**, not the program name (Blood convention).
Output formats and exit codes will be specified here when implemented.

---

## 6. Determinism, seeds, rules

- **Pure engine**: the calculation is a function of `(plan, return stream, seed)`. No clock, file,
  network, OS randomness or UI state is read. "Today" is `plan.start_year`/`start_month`.
- `Plan` and `Projection` round-trip through JSON: the same plan text yields the same projection.
- **Seed**: `simulation.seed` (1..99999) drives stochastic and Monte Carlo modes. The generator
  is specified by the engine owner, is versioned, and is keyed by seed + trial + month + draw
  domain so that path identity does not depend on thread scheduling (`ARCHITECTURE.md`,
  `DECISIONS.md` D-006). **Contract** — not implemented yet.
- **Rules provenance**: `planner.us.rules_id()` returns `"us-federal-2026.v1"`; every projection
  carries it in `Projection.context.rules_id`. Tables are indexed from `RULES_YEAR` (2026) by the
  simulation's cumulative inflation factor. Changing a table or the generator must change the
  version/id.
- **Units**: integer cents; rates as decimals; rounding at posting boundaries only (see
  `docs/methodology.md`).

---

## 7. Extending

### Adding a jurisdiction

A jurisdiction package (`planner.us`, `planner.ca`) owns country policy and data tables:

1. Create `packages/<code>-country>/` (for example `planner.uk` → `packages/uk`) with a
   `package.blood` depending on `planner.core`, and a `namespace planner.uk`.
2. Provide the engine-facing functions following the `planner.us` contract: `rules_id() -> str`,
   `RULES_YEAR`, `settle(TaxFacts) -> TaxResult`, `rmd_start_age`/`rmd_divisor` (or the local
   equivalent), `contribution_limit`, `early_penalty_rate`, plus the country's account kinds in
   `AccountKind` (core) and `account_matches_country` (core).
3. Cite every table: IRS revenue procedure / CRA publication, tax year, source URL, in the
   comment above the table; bump `rules_id()` when a table changes.
4. Add hand-checked fixtures (see §8) and update `docs/methodology.md` (owner: documenter) and
   `docs/features-status.md`.
5. The engine must not branch on country names — it calls the jurisdiction interface.

### Adding a return provider

Providers return rates only (never balances or taxes), monthly:

- Fixed provider: converts annual nominal assumptions to effective monthly rates
  `(1+r)^(1/12)-1`.
- Stochastic/Monte Carlo: draws from seeded, versioned randomness (counter-based generator keyed
  by seed, trial, month, draw domain); updates the generator version when the transform changes.
- Historical: emits actual monthly observations from a licensed, attributed, checksummed dataset;
  contiguous windows only, never shuffled.

The trait/function names are the engine owner's decision; watch `planner.engine` for them.

---

## 8. Fixtures and tests

- Tests live in sibling `*_tests.blood` files next to the code: `test "name" { assert a == b }`.
  `blood test packages/core` runs the package's tests plus their 1-hop callers.
- Existing tests in `packages/core`: money formatting, dollar parsing, account classification,
  member age, plan JSON round-trip, demo plan validity + round-trip, validation of bad input.
- Independent oracle fixtures (`fixtures/`, QA-owned) are **planned**: original scenarios with
  hand-computed expected values, source citations for tax tables, RNG vectors, property tests.
  Never copy fixtures, tables, CSVs or test text from the reference repositories.
- Useful test-only helpers (from Blood): `std.test.assert_eq(label, got, want)`,
  `provide { std.sys.MemFs }`, `std.sys.Stdio.Capture` for CLI tests.

---

## 9. Common errors

| Symptom | Cause / fix |
|---|---|
| `Bad { at: 0, field: None, expected: a JSON value, found: Other }` | Input is not JSON at all (`std.json.decode` on garbage). |
| `Bad { at: 12, field: Some { value: birth_year }, expected: i32, found: Missing }` | A required field is missing. Add it (list of required fields in §2.1). |
| `Bad { at: 52, field: Some { value: kind }, expected: AccountKind, found: Str }` | Typo in an enum string or wrong JSON shape (payload variant must be `{"Variant":{...}}`, unit variant a plain string `"Variant"`). |
| `blood test` exits with code 2 | No test matched the target or `-k` filter. |
| `expected exactly one build entry: <name>` | `blood run`/`blood build` needs a `pub fn main()` whose namespace matches the package name and `entry`; check `entry` in the package's `package.blood`. |
| `dependency 'planner.core' at '...' does not resolve to a workspace member` | A path dep must point at a member of the same `workspace.blood` (all members live under the repo root). |
| `str has no +` | Blood strings don't concatenate with `+`: use interpolation `"${a}${b}"` or `let s = a.clone(); s.push(b)`. |
| `no method .<name> on <type>` | Check the real signature with `blood show <Type> --docs` or `blood map <pkg> --sig`. |
| `no method 'mut'` / `let mut` syntax error | Locals are mutable by default in Blood: write `let x = 1`. |
| Validation issue returned from `validate` | See the message and the `field` path (it is a human-readable message such as `Retirement age must be at least the current age`); fix the plan field named. |

More Blood pitfalls (ownership, `needs`/`fails` order, `pub` on fields, `@derive`) are in
`docs/development.md` and `docs/working-agreement.md`.
