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

Last checked against commit `8384d2e` (`blood test` → 87 passed). If code and this file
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
  0..=100 numbers (`percent_bonds: 20.0` = 20% bonds; `MatchTier.up_to_salary_percent: 6.0` =
  "6% of salary"; `EmployerFormula.flat_salary_percent: 3.0` = "3% of salary"). **Not 0.06** —
  the engine divides these two by 100. Example: 3% of salary is `3.0`, not `0.03`
  (`planner.core.demo_us()` uses 3.0/5.0; the UI demo uses 6.0).
- **Months**: `start_month`, `birth_month`, `TimePoint.Date.month` are 1..=12.
- **Ages**: integer years (`u8`). Age at a date is derived from `birth_year`/`birth_month`
  (`planner.core.Member.age_at(member, year, month)`), never stored as a degraded float.
- **"Today"** is `plan.start_year`/`plan.start_month`; the engine never reads the clock.
- **Canada fields on `Member`** (additive schema, commit `a20c746`, all defaulted):
  `province` (`Province` enum, default `Ontario` — the primary member's province sets provincial
  tax; ignored for US plans), `cpp_amount_at_65_cents` (default 0 = none; annual CPP pension at
  65 in today's dollars), `cpp_start_age` (default 65; 60..=70), `oas_amount_at_65_cents`
  (default 0; annual OAS at 65 today's dollars), `oas_start_age` (default 65; 65..=70).
  "Taxed as a couple" (Canada) = `tax.filing_status: "MarriedFilingJointly"`.
  `Province` variants: `Alberta`, `BritishColumbia`, `Manitoba`, `NewBrunswick`,
  `NewfoundlandAndLabrador`, `NorthwestTerritories`, `NovaScotia`, `Nunavut`, `Ontario`,
  `PrinceEdwardIsland`, `Quebec`, `Saskatchewan`, `Yukon`.
- **Canada fields on `Member`** (additive schema, commit `a20c746`, all defaulted):
  `province` (`Province` enum, default `Ontario` — the primary member's province sets provincial
  tax; ignored for US plans), `cpp_amount_at_65_cents` (default 0 = none; annual CPP pension at
  65 in today's dollars), `cpp_start_age` (default 65; 60..=70), `oas_amount_at_65_cents`
  (default 0; annual OAS at 65 today's dollars), `oas_start_age` (default 65; 65..=70).
  "Taxed as a couple" (Canada) = `tax.filing_status: "MarriedFilingJointly"`.
  `Province` variants: `Alberta`, `BritishColumbia`, `Manitoba`, `NewBrunswick`,
  `NewfoundlandAndLabrador`, `NorthwestTerritories`, `NovaScotia`, `Nunavut`, `Ontario`,
  `PrinceEdwardIsland`, `Quebec`, `Saskatchewan`, `Yukon`.
- **Inflation-adjusted amounts** are stated in the plan's start-year dollars (today's dollars) and
  grow with the simulated inflation. **Fixed nominal** amounts never change.
- **Dates in time points** are calendar months (`{"Date":{"year":2030,"month":6}}`).

### 2.2a Enum values in JSON (complete list)

Every enum below serialises as its variant name string, or as `{"Variant":{…}}` when it has a
payload. Defaults are in parentheses.

| Enum (model.blood) | Values |
|---|---|
| `Country` (`Us`) | `Us`, `Ca` |
| `Province` (`Ontario`) | `Alberta`, `BritishColumbia`, `Manitoba`, `NewBrunswick`, `NewfoundlandAndLabrador`, `NorthwestTerritories`, `NovaScotia`, `Nunavut`, `Ontario`, `PrinceEdwardIsland`, `Quebec`, `Saskatchewan`, `Yukon` |
| `FilingStatus` (`Single`) | `Single`, `MarriedFilingJointly`, `HeadOfHousehold` |
| `AccountKind` | `Savings`, `TaxableBrokerage`, `Traditional401k`, `Traditional403b`, `TraditionalIra`, `Hsa`, `Roth401k`, `Roth403b`, `RothIra`, `Rrsp`, `EmployerRrsp`, `Tfsa`, `Rrif`, `Lira`, `Lif`, `Fhsa`, `NonRegistered` |
| `TaxTreatment` | `Pretax`, `Roth`, `Taxable`, `Hsa`, `Cash` |
| `IncomeKind` | `Wage`, `SocialSecurity`, `Pension`, `Annuity`, `TaxFree`, `OtherIncome`, `Rental`, `SelfEmployment` |
| `Frequency` (`Yearly`) | `OneTime`, `Yearly`, `Quarterly`, `Monthly`, `Biweekly`, `Weekly` |
| `TimePoint` | `"Start"`, `"Retirement"`, `"LifeExpectancy"`, `{"Date":{"year","month"}}`, `{"Age":{"age"}}` |
| `RetirementStrategy` (`FixedAge {65}`) | `{"FixedAge":{"age"}}`, `{"SwrTarget":{"rate"}}` |
| `WithdrawalStrategy` (`Default`) | `Default`, `TaxDeferredFirst`, `TaxableFirst`, `RothFirst`, `Proportional`, `{"Custom":{"order":["a1",…]}}` |
| `ConversionAmount` | `{"FixedAmount":{"cents"}}`, `{"FillBracket":{"rate"}}` |
| `SsBenefitKind` (`RetiredWorker`) | `RetiredWorker`, `Spouse`, `Survivor` |
| `LimitKind` | `ElectiveDeferral`, `Ira`, `Hsa`, `Rrsp`, `Tfsa`, `Fhsa` (output only, in `YearRow.limit_breaches`) |
| `LeftoverRule` (`Save`) | `Save`, `Spend` |
| `ExpenseKind` (`Essential`) | `Essential`, `Discretionary` |
| `SpendingMode` (`WithdrawalRate`) | `WithdrawalRate`, `Amount` |
| `InterestType` (`Compound`), `Compounding` (`Monthly`) | `Simple` \| `Compound`; `Daily` \| `Monthly` |
| `AssetKind` (`Other`) | `PrimaryResidence`, `Other` |
| `PaymentMethod` (`Cash`) | `Cash`, `{"Loan":{"down_payment_cents","loan_balance_cents","apr","monthly_payment_cents"}}` |
| `SimulationMode` (`FixedReturns`) | `FixedReturns`, `StochasticReturns`, `HistoricalReturns`, `MonteCarloStochastic`, `MonteCarloHistorical` |
| `Phase` (`Accumulation`, output) | `Accumulation`, `Retirement`, `Bankrupt` |
| `ContributionAmount` | `{"DollarAmount":{"cents"}}`, `{"PercentRemaining":{"percent"}}`, `"Unlimited"` |
| Engine outputs | `ReturnScenario`: `Conservative` (label "Pessimistic") / `Expected` (label "Average"); no upward/above-plan scenario (`286e541`); `EngineError`: `UnsupportedCountry`/`UnsupportedMode`/`{"ShortRatePath":{"need","got"}}` |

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
      "end": "Retirement",               // optional; null/omitted = lifelong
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
        "flat_salary_percent": 0.0,                     // percent number: 3.0 = 3% of salary
        "match_tiers": [
          { "rate": 1.0, "up_to_salary_percent": 3.0 },   // 100% of first 3% of salary
          { "rate": 0.5, "up_to_salary_percent": 5.0 }    // 50% of next 2% (bound is cumulative)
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
| `members` | `Vec<Member>` | `[]` | index 0 is the primary member, index 1 the spouse/partner; validation requires ≥ 1 and **rejects > 2** (`members`: "At most two members are supported (primary and spouse)"); the engine models at most 2 (`members_modelled`). See §2.2a semantics below |
| `strategy` | `RetirementStrategy` | `FixedAge { age: 65 }` | `FixedAge { age }` or `SwrTarget { rate }` (both implemented: `SwrTarget` is a sticky trigger — portfolio × rate covers the year's spending + debt payments; `RunContext.retirement_age` = the age it fired, or `end_age + 1` if never) |
| `accounts` | `Vec<Account>` | `[]` | |
| `incomes` | `Vec<IncomeStream>` | `[]` | |
| `expenses` | `Vec<Expense>` | `[]` | |
| `debts` | `Vec<Debt>` | `[]` | |
| `physical_assets` | `Vec<PhysicalAsset>` | `[]` | |
| `contribution_rules` | `Vec<ContributionRule>` | `[]` | applied in ascending `rank` |
| `leftover` | `LeftoverRule` | `Save` | `Save` \| `Spend` |
| `roth_conversions` | `Vec<RothConversion>` | `[]` | FR-079 (US only; `bcc843b`): `{ "id", "from_account_id" ("" = first pre-tax), "to_account_id" ("" = first Roth), "from_age" (0), "to_age" (125), "amount": {"FixedAmount":{"cents":N}} or {"FillBracket":{"rate":0.12}}, "enabled": true }`; runs each tax year where the primary's age attained in the year is in `from_age..=to_age`, at year-end settlement before the final tax passes; the conversion is ordinary income (no FICA, no early penalty, not NII) and becomes Roth contribution basis (5-year rule simplified) |
| `glide_path` | `Option<GlidePath>` | `null` | FR-029: `GlidePath { target_bond_percent: 0..=100, end_age: 18..=110 }`; across years each account's bond share is interpolated from its `percent_bonds` at the plan start age to `target_bond_percent` at `end_age`, then held; `Savings` ignores it |
| `withdrawal_strategy` | `WithdrawalStrategy` | `Default` | FR-073: `Default` (country order) \| `TaxDeferredFirst` \| `TaxableFirst` \| `RothFirst` \| `Proportional` \| `Custom { order: [account ids] }` (JSON: `"Proportional"` or `{"Custom":{"order":["a1","a2"]}}`); minimums always come first |
| `spending` | `SpendingSettings` | see below | |
| `market` | `MarketAssumptions` | see below | |
| `tax` | `TaxSettings` | see below | |
| `simulation` | `SimulationSettings` | see below | |
| `include_medicare` | `bool` | `false` | US, opt-in (FR-104, `98bb41a`): charge Medicare Part B + Part D premiums (incl. IRMAA from the 2-year-prior AGI; first two plan years fall back to `tax.prior_year_income_cents`, else 0 → standard premiums) monthly as an expense from the year the primary reaches 65 → `YearRow.medicare_premium_cents` |
| `include_aca_credit` | `bool` | `false` | US, opt-in (FR-104, `98bb41a`): refundable ACA premium tax credit for the primary under 65 against `tax.aca_benchmark_premium_cents` / `tax.aca_family_size`; reduces net tax due; excess refunds via the tax reserve/leftover rule → `TaxYear.aca_credit_cents` |

#### `Member` (first = primary; its age drives labels and life expectancy end)

| Field | Type | Default | Notes |
|---|---|---|---|
| `name` | `str` | `"Primary"` | |
| `birth_year` | `i32` | — | Age at start = `start_year - birth_year` minus 1 if `start_month < birth_month` |
| `birth_month` | `u8` | `1` | 1..12 |
| `retirement_age` | `u8` | — | must not be beyond `life_expectancy`; at/below current age = already retired |
| `life_expectancy` | `u8` | `90` | 50..110, > current age; the plan horizon is its birthday month in that year |
| `salary_cents` | `i64` | `0` | gross annual salary in today's dollars; taxed as wages when > 0 |
| `salary_growth_rate` | `f64` | `0.0` | real annual growth above inflation |
| `province` | `Province` | `Ontario` | Canada: province/territory of residence for provincial tax (ignored for US) |
| `cpp_amount_at_65_cents` | `i64` | `0` | Canada: annual CPP pension at 65 in today's dollars; 0 = none. Engine applies the claiming-age adjustment (60..=70) |
| `cpp_start_age` | `u8` | `65` | Canada: CPP claiming age 60..=70 |
| `oas_amount_at_65_cents` | `i64` | `0` | Canada: annual OAS pension at 65 in today's dollars; 0 = none |
| `oas_start_age` | `u8` | `65` | Canada: OAS claiming age 65..=70 (+0.6%/mo deferral, +10% from 75) |
| `ss_amount_at_fra_cents` | `i64` | `0` | US (`87c30fd`): annual Social Security benefit at full retirement age in today's dollars (worker PIA / spousal benefit / survivor benefit base); 0 = none. Engine applies the claim-age adjustment via `planner.us.benefit_cents` and pays it from `ss_claim_age` |
| `ss_claim_age` | `u8` | `67` | US: Social Security claiming age 62..=70 |
| `ss_benefit_kind` | `SsBenefitKind` | `RetiredWorker` | US: `RetiredWorker` \| `Spouse` \| `Survivor` |

#### `Account`

| Field | Type | Default | Notes |
|---|---|---|---|
| `id` | `str` | — | unique among accounts |
| `name` | `str` | — | |
| `kind` | `AccountKind` | — | see table below; must match `plan.country` |
| `balance_cents` | `i64` | `0` | ≥ 0 |
| `percent_bonds` | `f64` | `0.0` | 0..=100 (% in bonds; rest stocks). `Savings` ignores it and earns the cash return; with `glide_path` the bond share is interpolated by year (FR-029) |
| `cost_basis_cents` | `Option<i64>` | `null` | taxable accounts: 0..=`balance_cents`; null = balance |
| `contribution_basis_cents` | `Option<i64>` | `null` | Roth accounts: direct contributions; 0..=`balance_cents` |
| `withdrawal_start_age` | `Option<u8>` | `null` | null = kind default (`AccountKind.default_withdrawal_age`: 60 for 401k/403b/IRA, 65 HSA, 71 RRSP/LIRA) |
| `expected_return` | `Option<f64>` | `null` | accumulation return override; null = allocation + market assumptions |
| `owner` | `u8` | `0` | index into `members` |
| `contribution_end_age` | `Option<u8>` | `null` | FR-013: stop employee + employer contributions once the primary member's whole-year age at the contribution month reaches this (18..=110); `null` = continue while employed |
| `employer_contributions_roth` | `bool` | `false` | Roth 401(k)/403(b) only (FR-026): false = employer money goes to a generated pre-tax sub-account (`<id>~employer`, named `<name> - employer (pre-tax)`); true = stays in this Roth account |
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
| `end` | `Option<TimePoint>` | `null` | optional; `null` = lifelong (for every frequency, including recurring ones); the last payment is before this point |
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
| `end` | `Option<TimePoint>` | `null` | optional; `null` = recurring for life (or a single payment for `OneTime`) |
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

`EmployerFormula`: `flat_salary_percent` (default `0.0`; non-elective percent of salary, 3.0 = 3%),
`match_tiers` (default `[]`; `MatchTier { rate, up_to_salary_percent }` — `rate` is the share of the
employee contribution matched, `up_to_salary_percent` is a cumulative bound as a **percent number**
of salary, 5.0 = 5%), `annual_cap_cents` (default `null`; dollar cap on the match portion per year).
(Engine: `packages/engine/sim.blood` `run_contributions`, see `docs/methodology.md` §5.3.)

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
| `tax.prior_year_income_cents` | `Option<i64>` | `null` | Year-1 prior-year income: Canada OAS recovery tax; US Medicare IRMAA lookback MAGI for the first two plan years (when `include_medicare` is on; else 0) |
| `tax.aca_benchmark_premium_cents` | `i64` | `0` | US ACA benchmark (second-lowest silver) annual premium in today's dollars (0 = no credit) |
| `tax.aca_family_size` | `u8` | `1` | US ACA household / family size |
| `tax.income_splitting` | `bool` | `false` | Canada only (`91dd617`, wired `bcc843b`): "taxed as a couple" even income split (twice the tax on half the household income); ignored for US. Default false = single |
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
| `members` | at least one member (returns immediately if none); **at most two** (`members`: "At most two members are supported (primary and spouse)") |
| `members[1]` (when present) | same checks as `members[0]` (birth year / life expectancy / retirement / salary; CPP/OAS ages for Canada) |
| `members[0].birth_year` | current age at start must be 18..=100 |
| `members[0].life_expectancy` | 50..=110; must be > current age |
| `members[0].retirement_age` | must not be beyond `life_expectancy` (`retirement_age <= life_expectancy`); a retirement age at or below the current age means **already retired** and is allowed (FR-012) |
| `members[0].salary_cents` | ≥ 0 |
| `start_month` | 1..=12 |
| `accounts` | id not empty; no duplicate account id |
| `account <id>` | balance ≥ 0; `percent_bonds` 0..=100; kind matches country; cost basis 0..=balance; contribution basis 0..=balance; `contribution_end_age` 18..=110 when set |
| `withdrawal_strategy` | `Custom { order }`: every id exists in `accounts`, no duplicates |
| `glide_path` | `target_bond_percent` 0..=100; `end_age` 18..=110 |
| `incomes` | no duplicate income id |
| `income <id>` | `amount_cents` > 0; withholding 0..=0.5 |
| `expense <id>` | amount ≥ 0 |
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
| `members[0].cpp_amount_at_65_cents`, `members[0].oas_amount_at_65_cents` | non-negative (Canada) |
| `members[0].cpp_start_age` | 60..=70 (Canada) |
| `members[0].oas_start_age` | 65..=70 (Canada) |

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
| `taxes` | `TaxYear` | `gross_income_cents`, `agi_cents`, `taxable_income_cents`, `federal_tax_cents`, `capital_gains_tax_cents`, `niit_cents`, `state_tax_cents`, `payroll_tax_cents`, `penalties_cents`, `total_tax_cents`, `effective_rate`, `marginal_rate`, `ss_taxable_cents`, `withholding_cents`, `oas_clawback_cents` (Canada OAS recovery tax, `c1d45a1`), `aca_credit_cents` (US refundable ACA premium tax credit, `98bb41a`) |
| `medicare_premium_cents` | `i64` | US: Medicare premiums charged this year when `include_medicare` (`98bb41a`) |
| `shortfall_cents` | `i64` | spending that could not be paid |
| `spending_target_cents` | `i64` | the year's spending goal (nominal) |
| `cpp_cents`, `oas_cents` | `i64` | Canada: CPP / OAS benefits received this year (before recovery tax), included in `income_cents` (`91dd617`) |
| `roth_conversion_cents` | `i64` | US: amount moved pre-tax → Roth this year (FR-079, `bcc843b`); also in the source account's withdrawals and the destination's contributions |
| `limit_breaches` | `Vec<LimitBreach>` | contribution-limit overages per statutory group (`87c30fd`): `{ account_id, limit_kind, limit_cents, contributed_cents }`; `limit_kind` = ElectiveDeferral \| Ira \| Hsa \| Rrsp \| Tfsa \| Fhsa; employee contributions only; warn only, inputs never truncated |
| `savings_rate` | `f64` | `contributions_cents / income_cents` (0 when income is 0) — FR-048 |
| `withdrawal_rate` | `f64` | `withdrawals_cents / reconstructed opening portfolio` (closing − contributions − growth + withdrawals), 0 when opening ≤ 0 — FR-048 |
| `inflation_index` | `f64` | cumulative CPI factor since plan start (start = 1.0) |
| `stock_return`, `bond_return`, `cash_return`, `inflation` | `f64` | the rates applied that year (annual, nominal) |

**Chart-ready shapes (`planner.core.result`, `0b73bab`)**:

- `AmountPart { id: str, label: str, cents: i64 }` — a named breakdown part. `YearRow.income_parts`
  ids: `salary`, `salary_spouse` (spouse salary, af9344d), `wage`, `social_security`, `pension`, `annuity`, `tax_free`, `other`, `rental`,
  `self_employment`, `cpp`, `oas`; `YearRow.expense_parts` ids: `spending`, `expenses`, `debt`,
  `medicare`, `leftover_spent`. `TaxYear.ordinary_taxable_income_cents` is also added (for the
  bracket-overlay lines).
- `Series { id: str, label: str, values: Vec<f64>, color_slot: u8 }` — one chart series aligned to
  `ChartData.years` / `ages` (cents as f64 for nominal series; rates as decimals); `color_slot`
  0..=5 is a stable categorical colour hint within a chart group.
- `ChartData { years, ages, net_worth_by_account, net_worth_by_category (cat:cash, cat:taxable,
  cat:tax_deferred, cat:tax_free), net_worth_total, net_worth_real, income_components,
  income_total, spending_components, spending_total, contributions_employee,
  contributions_employer, growth, withdrawals, taxes_total, shortfall,
  net_cash_flow (income_total − spending_total − taxes_total; negative = funded by withdrawals),
  tax_components (tax:federal, tax:capital_gains, tax:niit, tax:state, tax:payroll,
  tax:penalties, tax:oas_clawback — sum = taxes_total), taxes_cumulative, taxable_income,
  ordinary_taxable_income, agi, effective_rate, marginal_rate, aca_credit, savings_rate,
  withdrawal_rate, stock_return, bond_return, cash_return, inflation,
  real_cagr (cumulative today's-dollar CAGR of the total portfolio from the first row),
  bracket_tops (one `Series` per closed ordinary bracket in ascending order: id `bracket:<rate
  percent>` e.g. `bracket:12`, `bracket:20.5`, label `<rate>% bracket top`, values = the bracket's
  upper bound in **taxable-income cents** for that year, indexed like settlement — US: federal
  ordinary brackets for the filing status; CA: federal brackets; the unbounded top bracket is
  omitted; from `planner.us/ca.bracket_ladder`), deduction_allowance (US = standard deduction +
  age-65 additional amount applied that year; CA = federal BPA maximum, phase-out not reflected)
  }` — one `Series` per component in canonically ordered groups; all-zero components are omitted.
  Built by
  `planner.engine.chart_data(plan, projection) -> planner.core.ChartData` (`packages/engine/
  charts.blood`; uses `preprocess_plan` so account series include the extra-savings bucket and
  generated Roth-employer sub-accounts).

`Metrics` — headline numbers for one projection (nominal cents unless noted): `success`,
`retirement_age`, `years_to_retirement`, `portfolio_at_retirement_cents`, `final_balance_cents`,
`bankruptcy_age`, `lifelong_taxes_cents`, `lifelong_penalties_cents`, `lifetime_growth_cents`,
`lifetime_contributions_cents`, `lifetime_withdrawals_cents`, `total_shortfall_cents`,
`retirement_spending_cents`.

Exact JSON field names equal the field names above. In `YearRow`, `year` and `age` are required on
decode; every other field has a default. In `Projection`, `rows` and `context` default. `Metrics`
is produced by `planner.engine.analyze(plan, projection)` (definitions in `docs/methodology.md`
§2.5) — the UI and `planner.cli.metrics_of(plan, projection)` both delegate to it.

`Projection.context` (`RunContext`): `start_year`, `end_year` (last row's year), `start_age`,
`retirement_age` (effective), `end_age`, `rules_id` — `"us-federal-2026.v1"` for US,
`"ca-2026.v1"` for Canada; for a rejected plan the rejection tag
(`"unsupported-simulation-mode:historical"`, `"mode-mismatch:use-stochastic-entry"`,
`"mode-mismatch:use-project-many"`, `"rejected:short-rate-path"`; all-zero ages, no rows).

`Projection.context` (`RunContext`): `start_year`, `end_year` (last row's year), `start_age`,
`retirement_age` (effective), `end_age`, `rules_id` — `"us-federal-2026.v1"` for US,
`"ca-2026.v1"` for Canada; for a rejected plan the rejection tag
(`"unsupported-simulation-mode:historical"`, `"mode-mismatch:use-stochastic-entry"`,
`"mode-mismatch:use-project-many"`, `"rejected:short-rate-path"`; all-zero ages, no rows).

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
    let projection = planner.engine.project_fixed(plan)     // works: fixed-return projection (M0)
    // inspect projection.context.rules_id: "unsupported-country:ca" / "unsupported-simulation-mode" = rejected
    std.json.encode(projection)
}
```

What exists in `planner.engine` today (`packages/engine/` — **implemented, engine 0.2.0, M0 + M1**;
`engine_tests.blood`, `mc_tests.blood`):

| Function | Status | Contract |
|---|---|---|
| `engine_version() -> str` | works | `"0.0.1"` (M4 Canada + P2 features, `5ba29fb`) (the UI footer/help and the CLI report show it) |
| `project_fixed(plan) -> planner.core.Projection` | works | deterministic fixed-return monthly projection using `plan.market`; tax via `planner.us` (US) or `planner.ca` (Canada) — both countries run (commit `a20c746`). **Fixed-provider gate**: only `simulation.mode == FixedReturns` runs (plus historical modes, which are then rejected); `StochasticReturns` / `MonteCarloStochastic` are rejected as `mode-mismatch:use-stochastic-entry` (use `project_single` / `project_many`). A rejected plan returns an empty projection whose `context.rules_id` is the rejection tag (`"unsupported-simulation-mode:historical"`, `"mode-mismatch:use-stochastic-entry"`, `"rejected:short-rate-path"`) |
| `project_single(plan) -> planner.core.Projection` | works | follows `plan.simulation.mode`: `FixedReturns` → fixed; `StochasticReturns` → one seeded trial (trial 0, `plan.simulation.seed`); `MonteCarloStochastic` → rejected `mode-mismatch:use-project-many`; `HistoricalReturns` → rejected `unsupported-simulation-mode:historical` |
| `project_fixed_detailed(plan) -> DetailedProjection` | works | the same + `settlements: Vec<SettlementNote>` — one `{ year, passes, residual_cents }` per tax year (FR-101) |
| `project_with_rates(plan, rates: Vec<MonthReturns>) -> Projection fails { EngineError }` | works | the same loop over any prepared monthly path (the seam the providers use); fails with `UnsupportedCountry`, `UnsupportedMode` or `ShortRatePath { need, got }` |
| `project_with_rates_detailed(plan, rates) -> DetailedProjection fails { EngineError }` | works | same + settlement notes |
| `project_stochastic(plan, seed, trial) -> Projection` / `project_stochastic_detailed(plan, seed, trial)` | works | one stochastic trial: Philox4x32-10 (RNG_VERSION 1), annual correlated lognormal draws repeated monthly (vols 0.17/0.06/0.015; corr +0.10, −0.10, +0.20); cash return and yields stay at plan assumptions |
| `project_many(plan, sims, seed) -> planner.core.MultiSummary` | works | Monte Carlo summary: `runs` (denominator = all runs), `successes`, `probability_of_success`, `chance_of_retiring`, `chance_of_bankruptcy`, final-balance mean/median/P10/P90, mean portfolio at retirement, mean lifetime taxes/penalties/shortfall, bankruptcy age min/max/mean, `runs_with_tax_residual`, `max_tax_residual_cents`, `trials: Vec<TrialStats>` (per trial: `trial`, `success`, `final_balance_cents`, `portfolio_at_retirement_cents`, `lifetime_taxes_cents`, `total_shortfall_cents`, `bankruptcy_age`, `mean_stock_return`, `early_stock_return`, `tax_residual_cents`), `mean_metrics: planner.core.Metrics`, `retirement_age_min/max/mean`, `p10_final_trial` / `p50_final_trial` / `p90_final_trial`, `years: Vec<planner.core.YearPercentiles>` (mean + P10/P25/P50/P75/P90 balance, mean taxes/withdrawals/spending, phase shares), run context (`start_year`, `start_age`, `retirement_age`, `end_age`, `rules_id`, `country`, `province`), `seed`, `rng_version`, `provider` (`"stochastic-philox4x32-10/v1"`, or `"rejected:<tag>"` with `runs = 0`). A trial index identifies its path: `project_stochastic(plan, seed, trial)` reproduces it |
| `analyze(plan, projection) -> planner.core.Metrics` | works | key metrics; `success` = retirement age reached and no shortfall in any year; `retirement_spending_cents` = Σ `spending_target_cents` over every non-`Accumulation` row; `retirement_age` = `context.retirement_age` (for `SwrTarget`: the age retirement actually began, or `end_age + 1` when never triggered) — see `docs/methodology.md` §2.5 |
| `plan_months(plan) -> u64` | works | number of simulated months (0 if the plan starts at/after life expectancy) |
| Roth conversions (FR-079) & limit breaches (FR-027/137) | works | `Plan.roth_conversions` executed at year-end settlement (US only, `bcc843b`); `YearRow.limit_breaches` filled per statutory group (`87c30fd`); US Social Security paid from `Member.ss_*` via `planner.us.benefit_cents` |
| `chart_data(plan, projection) -> planner.core.ChartData` | works | chart-ready series for one projection (`0b73bab`, `charts.blood`): net worth by account / category / total / real, income and spending components and totals, contributions employee/employer, growth, withdrawals, taxes total/components/cumulative, taxable/ordinary taxable/AGI, effective + marginal rates, ACA credit, savings/withdrawal rates, returns + inflation, real CAGR |
| `preprocess_plan(plan) -> Plan` | works | the expanded plan: original accounts, then generated pre-tax employer sub-accounts for Roth 401(k)/403(b) accounts (`<id>~employer`, `<name> - employer (pre-tax)`). `YearRow.accounts` indices follow `preprocess_plan(plan).accounts` first (plan accounts, then sub-accounts); the auto Extra savings bucket, if used, has `account == preprocess_plan(plan).accounts.len()` (last) — clarified `92579ef` |
| **Return scenarios (FR-124, `returns.blood`, `998f328`; reduced to two in `286e541`)**: `ReturnScenario { Conservative, Expected }` (labels "Pessimistic" / "Average"), `DEFAULT_SCENARIO_SPREAD = 0.02`, `scenario_shift(scenario, conservative_spread) -> f64` (−spread / 0), `with_return_scenario(plan, scenario, conservative_spread) -> Plan` (copy: stock/bond/cash returns shifted by the spread, floored at −99%; yields capped at the shifted return and floored at 0; inflation unchanged), `with_default_scenario(plan, scenario)`, `project_scenario(plan, scenario) -> Projection` (= `project_single(with_default_scenario(...))`), `scenario_label(scenario) -> str` | works | view-only shift applied to a copy of the plan before projecting (fixed/stochastic/MC alike); nothing is stored in the plan; exposed in the UI as the view-only Return scenario switch |
| `unsupported_reason(plan) -> Option<str>` / `unsupported_mode(plan) -> Option<str>` | works | why a plan cannot be projected before projecting — now equal: **only historical simulation modes** (both countries are implemented) |
| `rejection_tag(plan) -> str`, `rejected_projection(plan, why)` | works | the tag and the empty projection used for rejected plans |
| Helpers | works | `round_cents`, `to_monthly`, `abs_month` (`money.blood`); `sub_account_id` / `sub_account_name` (generated Roth employer sub-account); `percentile_sorted(xs, p) = sorted[floor(p × n)]` (`mc.blood`) |

`MonthReturns` (in `returns.blood`): `{ stock_return, stock_yield, bond_return, bond_yield,
cash_return, inflation }` — annualised nominal assumptions for one month. `fixed_rate_path(plan, n)`
repeats the plan's own assumptions; `stochastic_rate_path(plan, seed, trial)` draws one set of
annual assumptions per simulated calendar year. **Historical modes are rejected**
(`HistoricalReturns` / `MonteCarloHistorical` → `UnsupportedMode` / `unsupported-simulation-mode`).
Implemented: `SwrTarget` (sticky trigger), Canada (`planner.ca`), two-member households
(`members[0]` primary + `members[1]` spouse: per-member salary until own retirement, per-member
SS/CPP/OAS stopping at life expectancy, RMD/RRIF by account owner, horizon = later life
expectancy). Not simulated: physical assets, `withdrawal_start_age`, members beyond 2 (see
`docs/methodology.md` §2.6).

**Multi-member semantics (`af9344d`, `b590ae9`, `72da1f6`)**: `members[1]` uses the same `Member`
struct (name, birth_year/month, retirement_age, life_expectancy, salary_cents,
salary_growth_rate, province, cpp/oas/ss fields). `Account.owner` / `IncomeStream.owner`: `0` =
primary, `1` = spouse only when a second member exists (anything else, plus the auto Extra
savings bucket and generated employer sub-accounts, belongs to the primary). The spouse works
until their own `retirement_age` and while alive; each member's salary/benefits stop at their
`life_expectancy`; horizon = max life expectancy. `TaxFacts.spouse_wages_cents` (MFJ only;
ignored for Single/HOH), `TaxFacts.pre_tax_deferrals_cents` = household total,
`spouse_65_plus` passed to `additional_standard_deduction`; payroll via
`planner.us.payroll_tax_household_cents(wages, spouse_wages, status, inflation_index)` (6.2% wage
base per person, 1.45% all wages, 0.9% Additional Medicare on combined wages over the threshold).
Chart income parts gain `salary_spouse` (`income:salary_spouse`, label "Spouse salary").
Contribution rules run while the owner of the account is working (owner 1 → until the spouse's
`retirement_age`), employer flat%/match and salary-linked limits use the owner's salary/wages,
catch-up limits and the Canada 18% earned-income cap use the owner's age/wages;
`Account.contribution_end_age` remains the primary's age. `TimePoint.LifeExpectancy` / `.Retirement`
/ `.Age`, the retirement phase, the spending target, withdrawal order and the 59½ / 60+ age checks
all refer to the primary (`YearRow.age` stays the primary's age); rows continue to the later life
expectancy; `Lifelong` streams run to the household horizon (owner is not lifetime logic). US
`spouse_65_plus` adds the MFJ $1,650 (both 65+ $3,300); CA age amounts use the 65+ flags too.
Simplifications: no survivor benefit step-up, spending unchanged after a death, filing status
unchanged, no dual-entitlement offset. Income presets are plain `IncomeStream`s:
`TaxFree` `OneTime` at `Age 65` 5,000,000 cents (inheritance / windfall) and `TaxFree` `Yearly`
from `Start` 1,200,000 cents (supportive income).

Engine-side JSON shapes (all `@derive(std.Json)`): `EngineError` (`UnsupportedCountry` |
`UnsupportedMode` | `ShortRatePath { need, got }`), `SettlementNote { year: i32, passes: u32,
residual_cents: i64 }` and `DetailedProjection { projection, settlements }` live in
`planner.engine` (`packages/engine/lib.blood`); **`MultiSummary`, `TrialStats` and
`YearPercentiles` live in `planner.core.result`** (`packages/core/result.blood`, since commit
`16da60e` — reference them as `planner.core.MultiSummary` etc.). `MultiSummary` includes
`runs`, `successes`, `probability_of_success`, `chance_of_retiring`, `chance_of_bankruptcy`,
final balance mean/median/P10/P90/min/max, `mean_portfolio_at_retirement_cents`,
`mean_lifetime_taxes_cents`, `mean_lifetime_penalties_cents`, `mean_total_shortfall_cents`,
`mean_metrics: Metrics`, `retirement_age_min/max/mean`, `min/max/mean_bankruptcy_age`,
`runs_with_tax_residual`, `max_tax_residual_cents`, `years: Vec<YearPercentiles>`,
`trials: Vec<TrialStats>`, `p10_final_trial` / `p50_final_trial` / `p90_final_trial`, run context
(`start_year`, `start_age`, `retirement_age`, `end_age`, `rules_id`), `seed`, `rng_version`,
`provider`.

What exists in `planner.us` today (`packages/us/lib.blood`) — **implemented**, covered by 30 tests
in `packages/us/us_tests.blood`, called by the engine. Rules and tables are documented
with sources in `docs/methodology.md` §10:

| Function | Status | Contract |
|---|---|---|
| `RULES_YEAR: i32` | works | `2026` |
| `rules_id() -> str` | works | `"us-federal-2026.v1"` |
| `settle(facts: TaxFacts) -> TaxResult` | works | one tax year: capital gain/loss netting, AGI, taxable Social Security, standard deduction, ordinary brackets, 0/15/20% LTCG stacking, NIIT 3.8%, flat state tax, FICA, early penalty, carryover out |
| `marginal_bracket_rate(status, ordinary_taxable_cents, inflation_index) -> f64` | works | bracket of the last ordinary dollar (lower bracket at an exact boundary; 0.0 if none) |
| `standard_deduction(status, inflation_index) -> i64` | works | basic 2026 amount: $16,100 Single / $32,200 MFJ / $24,150 HOH, indexed to the nearest dollar (no age add-on) |
| `additional_standard_deduction(status, filer_65_plus, spouse_65_plus, inflation_index) -> i64` | works | age-65+ additional standard deduction (IRC 63(f), `8a0e2a2`): $1,650 per qualifying person for MFJ (spouse counts only for MFJ), $2,050 for Single/HOH when the filer is 65+; blindness not modelled. ``TaxFacts.filer_65_plus` / `spouse_65_plus` default false; `TaxResult.standard_deduction_cents` = basic + additional, `additional_standard_deduction_cents` = the add-on. Engine sets `filer_65_plus` from the primary member's age attained in the tax year (≥ 65); `spouse_65_plus` always false |
| `ss_thresholds(status) -> (i64, i64)` | works | $25k/$34k Single & HOH, $32k/$44k MFJ (not indexed) |
| `taxable_social_security(status, other_agi_cents, social_security_cents) -> i64` | works | Pub 915 Worksheet 1 provisional-income formula |
| `niit_threshold_cents(status)` / `additional_medicare_threshold_cents(status)` | works | $200k Single/HOH, $250k MFJ (not indexed) |
| `wage_base(inflation_index) -> i64` | works | $184,500 for 2026, indexed |
| `payroll_tax_cents(wages_cents, status, inflation_index) -> i64` | works | 6.2% up to the wage base + 1.45% + 0.9% over the threshold |
| `rmd_start_age(birth_year) -> u8` | works | SECURE 2.0: 75 for born ≥ 1960, else 73 |
| `rmd_divisor(age) -> f64` | works | IRS Uniform Lifetime Table (73 → 26.5 … 120+ → 2.0); 0.0 below 73 |
| `rmd_cents(balance_cents, age) -> i64` | works | balance ÷ divisor, nearest cent; 0 below 73 |
| `contribution_limit(kind, age, year, inflation_index) -> i64` | works | 401(k)/403(b)/Roth variants $24,500 + catch-up ($8,000 age 50+; $11,250 ages 60–63); IRA/Roth IRA $7,500 (+$1,100 age 50+); HSA self-only $4,400 (+$1,000 age 55+); else 0 |
| `catch_up_limit(age, inflation_index) -> i64` | works | $8,000 age 50+, $11,250 ages 60–63 |
| `hsa_limit(age, family_coverage, inflation_index) -> i64` | works | $4,400 self / $8,750 family (+$1,000 age 55+, not indexed) |
| `section_415c_limit(inflation_index) -> i64` | works | $72,000 (IRC 415(c)) |
| `early_penalty_rate(kind, age) -> f64` | works | 10% for 401(k)/403(b)/IRA (Traditional and Roth) at age < 60; HSA 20% at age < 65; else 0.0 |
| **P2 helpers (`7ca789b`, rules level only — not wired into the engine)**: US Social Security benefits — `fra_months`, `survivor_fra_months`, `retirement_benefit_factor/cents`, `annual_benefit_cents`, `spousal_benefit_factor/cents`, `survivor_benefit_factor/cents`, `BenefitKind` + `benefit_cents`; US Medicare IRMAA — `irmaa_part_b_cents`, `irmaa_part_d_cents`, `medicare_part_b_premium_cents`, `medicare_part_d_premium_cents`, `medicare_part_b_standard_cents`, `medicare_part_d_base_cents`, constants `MEDICARE_PART_B_STANDARD_2026_CENTS` / `MEDICARE_PART_D_BASE_2026_CENTS` / `MEDICARE_PART_B_DEDUCTIBLE_2026_CENTS`. `TaxFacts.roth_conversion_cents` (FR-079): ordinary income, no FICA, no early penalty, not NII. Details: `docs/methodology.md` §10.11 | works | |

**Chart ladder data (`f602b58`, for the chart overlay lines)** — `planner.us`: `Bracket { lower_cents,
upper_cents (0 = unbounded), rate }`, `BracketLadder { ordinary, preferential (LTCG 0/15/20%),
standard_deduction_cents }`, `bracket_ladder(status, year, inflation_index)` (the exact 2026 tables
`settle` uses, scaled); `ss_provisional_thresholds(status) -> (base, adjusted)` (not indexed);
`IrmaaTier { lower_cents, upper_cents, part_b_surcharge_cents, part_d_surcharge_cents }` +
`irmaa_tiers(filing_status, year, inflation_index)` (six 2026 IRMAA tiers); `marginal_rate_at(
ordinary_taxable_income_cents, status, year, inflation_index)`. `planner.ca`: `Bracket` (same
shape) and `BracketLadder { federal, provincial, federal_bpa_cents, provincial_bpa_cents,
federal_age_amount_cents, federal_age_threshold_cents, provincial_age_amount_cents,
provincial_age_threshold_cents, oas_clawback_threshold_cents, … }` via `bracket_ladder(province,
year, inflation_index)` — federal/provincial brackets plus BPA/age/OAS/CPP thresholds, all indexed
like `settle()`. Details: `docs/methodology.md` §13.1.

Age-65+ credits (Canada, `8a0e2a2`): `federal_age_amount_cents`, `federal_age_credit_cents`,
`provincial_age_amount_cents`, `provincial_age_credit_cents`, `provincial_tax_with_age`
(`provincial_tax` unchanged); `TaxFacts.filer_65_plus` / `spouse_65_plus` (default false),
`TaxResult.federal_age_credit_cents` / `provincial_age_credit_cents`,
`ProvincialTax.age_credit_cents`; federal $9,208 / threshold $46,432 / 15% reduction / 14% credit,
provincial amounts per CRA 2026 TD1 forms (table in `docs/methodology.md` §11.1). Engine sets
`filer_65_plus` from the primary member's age in the tax year; `spouse_65_plus` always false.

`planner.ca` (`packages/ca/lib.blood`) — **Canada rules implemented AND wired into the engine**
(`packages/engine/country.blood`, commit `a20c746`; 24 owner tests in `ca_tests.blood`, 8 QA
oracles in `fixtures/ca-tax/cases.json`, 8 Canada engine tests). A `country = Ca` plan runs with
`rules_id = "ca-2026.v1"`. `rules_id()` = `"ca-2026.v1"`, `RULES_YEAR` = 2026.
Functions: `settle(facts) -> TaxResult` (federal + provincial/territorial tax for 13
jurisdictions, Ontario surtax/health premium/reduction, BC reduction, Quebec federal abatement,
50% capital gains inclusion, RRSP deduction, OAS recovery tax, even-split couple
approximation), `rmd_start_age(birth_year) -> u8` (72), `rmd_divisor(age) -> f64`,
`rrif_minimum_factor(age)` / `rrif_minimum_cents(balance, age)` / `rmd_cents(balance, age)`,
`contribution_limit(kind, age, year, inflation_index)` (RRSP $33,810, TFSA $7,000, FHSA
$8,000/yr), `early_penalty_rate` (always 0.0), `cpp_max_at_65_cents(idx)`,
`cpp_benefit_cents(amount_at_65, claim_age)`, `oas_max_at_65_cents(idx)`,
`oas_benefit_cents(amount_at_65, claim_age, age)`, `oas_recovery_tax_cents(oas, income, idx)`,
`federal_bpa_cents`, `provincial_tax`, `ontario_surtax_cents`,
`ontario_health_premium_cents`, provincial bracket helpers. Sources and scope limits:
`docs/methodology.md` §11. `TaxFacts`/`TaxResult` mirror `planner.us` (province/region field etc.
— see `packages/ca/lib.blood`).

The country dispatch lives in `packages/engine/country.blood` (US `planner.us` / CA `planner.ca`
facts + settle, bracket-fill predicate, mandatory minimums, province mapping); see
`docs/methodology.md` §11.2. Check with `blood show planner.engine` / `blood map packages/engine
--sig` for the current list.

### Running from the shell without writing a package

Inside this workspace, `blood run planner.cli.main -- <args>` runs the CLI (see §5). To run an
ad-hoc program, add a temporary workspace member folder under `packages/` with a `package.blood`
that depends on `planner.core` (`Dep { name: "planner.core", source: .Path { path: "../core" } }`),
`blood run <namespace.main>` from that folder, then delete it. (A package outside the workspace
tree cannot path-depend on a workspace member — Blood requires both in one workspace.)

---

## 5. CLI (`planner.cli`)

*Status: **works** (v0.0.1, commits `533c26c` → `278ed7d`) — commands `example`, `validate`,
`run`, `export-csv`, `mc`, `version`, `help` all work as documented below. `run` follows the
plan's `simulation.mode` via `planner.engine.project_single` (so a StochasticReturns plan shows
one seeded trial; a MonteCarloStochastic plan must go through `mc`). US **and Canada** plans
project (`rules_id` `us-federal-2026.v1` / `ca-2026.v1`); rejected plans (historical mode, wrong
entry point) report their rejection tag and exit 1.
`run` prints the text report, JSON or CSV from `planner.engine.project_fixed` (now implemented:
what `run` prints is real) and its metrics come from `planner.engine.analyze` (commit `66044eb`).
CSV field quoting uses Blood's `csv` package (`csv.write_field`); the package declares caps
`[.Fs, .Stdio, .Env]` and `main.blood` is the only host boundary. `decode_plan` rejects documents
over **1 MB** (FR-151). `blood test packages/cli` runs `packages/cli/cli_tests.blood`.*

Build a standalone binary or run it in the workspace:

```sh
# from the repository root, with ~/.blood/bin on PATH:
blood run planner.cli.main -- validate plan.json
# or build a binary:
blood build planner.cli.main -o bloodloss-cli
./bloodloss-cli validate plan.json
```

**Note**: `std.os.args()[0]` is the first argument, not the program name (Blood convention) — the
command name is `args[0]`, as shown above.

### Commands

| Command | Behaviour |
|---|---|
| `example` | Prints a realistic demo plan (`planner.core.demo_us()`) as pretty JSON to stdout. No arguments. |
| `validate <plan.json>` | Decodes the file (documents over **1 MB = 1,048,576 bytes** are rejected — FR-151), checks `schema_version == 1`, then runs `planner.core.validate`. Valid: prints `valid: <name> — <Country>, N member(s), N account(s), N income(s), N expense(s), N debt(s), N contribution rule(s)` on stdout and exits 0. Invalid: prints one `error: <field>: <message>` line per problem plus `<N> problem(s) found; the plan is not valid` to **stderr** and exits 1. A JSON syntax/type error prints `error: not a valid plan JSON: <details>` and exits 1. Country/account-kind mismatches are rejected both ways (US plan with RRSP; CA plan with 401(k)). |
| `run <plan.json> [--json \| --csv] [--scenario pessimistic\|average]` | Validates the plan, applies `--scenario` (default `average`; aliases `conservative`/`expected`; `optimistic` rejected exit 2; see below), then runs `planner.engine.project_single(plan)` (dispatches on `simulation.mode`: FixedReturns → fixed path; StochasticReturns → seeded trial 0; a `MonteCarloStochastic` plan is rejected with `rules_id = "mode-mismatch:use-project-many"` — use `mc`) and prints, by default, a readable report; `--json` prints the `Projection` as pretty JSON; `--csv` prints the yearly-rows CSV (same format as `export-csv`). Invalid plan → same errors as `validate`, exit 1. |
| `export-csv <plan.json> <out.csv> [--scenario pessimistic\|average]` | Runs the projection under the scenario and writes the yearly-rows CSV to `<out.csv>`; prints `wrote <out.csv>`. |
| `mc <plan.json> [--sims N] [--seed S] [--json]` | Monte Carlo (US or Canada plan): validates the plan, runs `planner.engine.project_many(plan, sims, seed)` and prints a text summary by default (`BloodLoss Monte Carlo — <plan>`; `Runs N · seed S · rng stochastic-philox4x32-10/v1 · rng version 1`; `Start <year> (age S) · retirement age R · plan end age E · rules <rules_id>`; then Metrics: Probability of success `X% (k/N runs)`, Chance of retiring, Chance of bankruptcy, Final balance median / mean / P10..P90 / min..max, Retirement age `min · max · mean`, Portfolio at retirement mean, Lifetime taxes mean (penalties), Total shortfall mean, Bankruptcy age `min · max · mean`, Runs with tax residual; then `Yearly percentiles (total balance, nominal)` table: Year, Age, P10, P50, P90) or the `MultiSummary` (type `planner.core.MultiSummary`) as pretty JSON with `--json`. `--sims` 1..10000 (default `plan.simulation.sims`); `--seed` > 0 (default `plan.simulation.seed`). Same `(plan, sims, seed)` → byte-identical output. Invalid plan exits 1; a rejected plan (e.g. Canada) exits 1 with `error: the plan cannot be simulated: rejected:…`. |
| `version` | Prints `bloodloss planner.cli 0.0.1`. |
| `help` | Prints the usage text. |

**Exit codes**: `0` ok · `1` invalid plan, rejected/failed projection or unreadable file (bad
JSON) · `2` usage error (unknown command/flag, bad `--sims`/`--seed`, missing or extra argument;
message on stderr plus `Run 'planner.cli help' for usage.`). `3` "not implemented yet" is no
longer produced (`mc` is implemented).

### `run` text report

```text
BloodLoss projection — <plan name>
Start <year> (age <start age>) · retirement age <N> · plan end age <N> · years <start>–<end>
Rules: <rules_id> · engine <engine_version> · scenario <Pessimistic|Average> · <n> year rows

Year-by-year
  Year   Age  Phase         Balance        Income        Spend    Withdrawals       Taxes     Shortfall
  ...
Metrics
  Success                    yes | no | no — shortfall $X in total, portfolio depleted at age N
  Retirement age             <age> (<n> years from start)
  Portfolio at retirement    $X
    in today's dollars       $X
  Final balance              $X
    in today's dollars       $X
  Bankruptcy age             <age> | —
  Lifetime taxes             $X (penalties $X)
  Lifetime growth            $X
  Lifetime contributions     $X
  Lifetime withdrawals       $X
  Total shortfall            $X
  Retirement spending        $X
```

Table columns (whole dollars, nominal): **Year, Age, Phase, Balance, Income, Spend, Withdrawals,
Taxes, Shortfall** (phase reads `Accumulation` | `Retirement` | `Bankrupt`). A rejected plan is
reported before any table (exit 1 with the rejection tag as `context.rules_id`).

**Metric definitions**: `planner.cli.metrics_of(plan, projection)` delegates to
`planner.engine.analyze` (commit `66044eb`) — the same definitions as the UI (see
`docs/methodology.md` §2.5): `success` = retirement age reached and no shortfall in any year
(portfolio down to exactly zero still succeeds); `retirement_age` = `context.retirement_age`;
`years_to_retirement` = `max(0, retirement_age − start_age)`; `portfolio_at_retirement` = start of
the calendar year retirement begins (end of the last accumulation year, or the opening portfolio
when retired at the start); `final_balance` = last row's total balance; `bankruptcy_age` = age of
the first `Bankrupt` row (0 = none); `lifelong_taxes` / `lifelong_penalties` = Σ tax / penalties;
`lifetime_growth` = Σ `AccountYear.growth_cents`; `lifetime_contributions` /
`lifetime_withdrawals` / `total_shortfall` = Σ the row fields; `retirement_spending` = Σ
`spending_target_cents` over `Retirement`-phase rows only. "In today's dollars" deflates the
figure by that row's `inflation_index`.

### CSV format (`--csv` / `export-csv`)

UTF-8 BOM, RFC 4180 quoting (fields with comma/quote/CR/LF are quoted, `"` doubled), CRLF line
ends, header first, then one row per simulated year, then a blank line and a `# key: value`
metadata block. Text cells that start with `=`, `+`, `-`, `@`, tab or CR are prefixed with `'`
(spreadsheet-formula neutralisation); plain numbers are left alone. Money is integer cents,
rates and the inflation factor are decimals to 10 places. Deterministic (no timestamp).

Columns (31): `Year`, `Age`, `Phase`, `Total Balance (cents)`, `Total Balance (real cents)`
(deflated by the row's inflation index), `Inflation Factor`, `Income (cents)`,
`Expenses (cents)`, `Contributions (cents)`, `Withdrawals (cents)`, `Tax Gross Income (cents)`,
`Tax AGI (cents)` (**`Net Income (cents)`** for Canada — T1 line 236; column 12), `Tax Taxable
Income (cents)`, `Federal Tax (cents)`, `Capital Gains Tax (cents)`, `NIIT (cents)`, `State Tax
(cents)` (**`Provincial Tax (cents)`** for Canada, incl. Ontario surtax + health premium;
column 17), `Payroll Tax (cents)`,
`Penalties (cents)`, `Total Tax (cents)`, `Tax Effective Rate`, `Tax Marginal Rate`,
`Social Security Taxable (cents)`, `Withholding (cents)`, `Shortfall (cents)`,
`Spending Target (cents)`, `Stock Return`, `Bond Return`, `Cash Return`, `Inflation`,
`Account Balances (index:cents)` (per-account balances as `0:123;1:456` — account index : cents).

Metadata block (`# key: value`): `BloodLoss yearly rows export v1`, `plan`, `country`,
`currency` (`USD`/`CAD`), `rules_id` (`us-federal-2026.v1` / `ca-2026.v1`), **`scenario`
(`Pessimistic` / `Average`, inserted directly after `rules_id`)**, `start_year`,
`end_year`, `rows`, `units`, `generated by: planner.cli 0.0.1`. The two country-aware labels come
from `planner.cli.csv_header(country)` (column positions unchanged, 31 columns); `run --csv` and
`export-csv` both use it, and CLI tests pin both headers (36 CLI tests).

**`--scenario` (FR-124, `3e993b1`; two scenarios `8e90302`)**: accepted by `run` (text, `--json`
and `--csv`) and `export-csv`. Values: **`pessimistic`** (alias `conservative`; shifts
stock/bond/cash returns down by −2 points, floored at −99%, yields capped at the shifted return,
inflation unchanged) and **`average`** (alias `expected`, the default; leaves the plan untouched —
the optimistic/best case shown). There is **no `optimistic` value**: it is a usage error
(exit 2), as is any unknown/missing value. Stamps read **`Pessimistic` / `Average`** (via
`planner.engine.scenario_label`).

### CLI tests

`blood test packages/cli` runs 27 tests in `packages/cli/cli_tests.blood` (argv parsing, number
formatting, metrics, table rendering, summary, CSV quoting/BOM/metadata, example plan, validate,
run text/json/csv, mc, help, export-csv).

---

## 6. Determinism, seeds, rules

- **Pure engine**: the calculation is a function of `(plan, return path)` — and of `(plan, seed,
  trial)` for the stochastic path. No clock, file, network, OS randomness or UI state is read.
  "Today" is `plan.start_year`/`start_month`.
- `Plan` and `Projection` round-trip through JSON: the same plan text yields the same projection;
  `project_fixed` is deterministic (tests + QA invariant).
- **Monte Carlo seed & RNG** (implemented, `RNG_VERSION = 1`): `project_many(plan, sims, seed)`
  and `project_stochastic(plan, seed, trial)` take `seed` as an argument (they do not read
  `plan.simulation`); **Philox4x32-10** with key = the 64-bit seed and counter =
  `(trial, year_index, domain, block)` where `year_index = calendar year − plan start year`,
  domain 0 = annual market draws. Results depend only on `(plan, sims, seed)`, never on
  scheduling order; same seed reproduces, different seed differs (QA invariant). Changing the
  generator, stream layout, transform or Cholesky factor increments `RNG_VERSION` and is recorded
  in `MultiSummary.rng_version` / `provider`.
- **Rules provenance**: `planner.us.rules_id()` returns `"us-federal-2026.v1"`; every projection
  carries it in `Projection.context.rules_id` (or a rejection tag: `"unsupported-country:ca"`,
  `"unsupported-simulation-mode"`, `"rejected:short-rate-path"`). Tables are indexed from
  `RULES_YEAR` (2026) by the plan's inflation factor. Changing a table changes the id.
- **Units**: integer cents; rates as decimals; annual amounts paid as annual-exact monthly
  slices (`round(A·m/12) − round(A·(m−1)/12)`); inflation stepped once per calendar year; rounding
  at posting boundaries only (see `docs/methodology.md`).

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

### Demo plans and templates (`planner.core`)

`planner.core.demo_us()`, `planner.core.demo_early_retirement()` (early-retirement template,
commit `325d810`) and `planner.core.minimal_plan()`; `planner.core.templates()` returns
`[demo_us(), demo_early_retirement(), minimal_plan()]`. The UI starts from `minimal_plan` and
The UI's **New from template → Standard** loads `demo_us()` (the old top-bar *Load demo* button
was removed); *Early retirement* / *Minimal* load the other two. **Recompute & session semantics (`24e1b4b`)**: `State.rev` counts plan/preference changes
only — UI-only messages (hover, tabs, dialogs, toggles, drill-down, debounced recompute,
`RunMonteCarlo`, close/quit requests) do not bump it, and the native host writes
`~/bloodloss-session.json` only when `rev` changed. A valid typed edit (`Msg.Set`) sets
`pending_recalc`; `on`/`web_on` then schedule `Msg.RecalcNow` after 300 ms (coalesced) on the
web; plan-name and rejected edits do not trigger it. Monte Carlo runs only on
`Msg.RunMonteCarlo` (idle card → summary; a stale note when the plan changed since the run).
`ReturnScenario` is UI state (`State.scenario` 0 = Pessimistic, 1 = Average, default 1), never
written into the plan.

**Desktop session file**:
`~/bloodloss-session.json` (`$BLOODLOSS_SESSION` overrides) — JSON
`{"schema_version":1,"plan":Plan,"dark":bool,"palette":0..4,"unsaved":bool}` (`palette` 0 Red
default, 1 Violet, 2 Blue, 3 Emerald, 4 Amber), auto-saved after every action and restored on
start (the plan only when `unsaved` is true); cleared on Save / Discard. Unsaved edits trigger a
"You have unsaved changes" prompt on window close / Cmd+Q (Save and close / Discard and close /
Cancel).

## 8. Fixtures and tests

- Tests live in sibling `*_tests.blood` files next to the code: `test "name" { assert a == b }`.
  `blood test packages/core` runs the package's tests plus their 1-hop callers. `blood test` runs
  the whole workspace (406 picked, **406 passed, 0 failed, 0 skipped** at `aaa0039`: core 15, engine 106, us 56, ca 35, qa 91, cli 36, ui 67).
  `packages/core/core_tests.blood`, `packages/us/us_tests.blood` (30),
  `packages/ca/ca_tests.blood` (24), `packages/engine/engine_tests.blood` (incl. 8 Canada tests
  and return-scenario tests) + `packages/engine/mc_tests.blood`, `packages/cli/cli_tests.blood`,
  `packages/ui/ui_tests.blood` (headless, 47), `packages/qa/qa_tests.blood` (fixtures + invariants +
  oracles).
- **Independent QA fixtures** live in `fixtures/<name>/` (QA-owned): `plan.json` (a `Plan`) and
  `expected.json` — a `planner.qa.Expected` shape with the hand arithmetic in `arithmetic`, a
  `tolerance_cents`, per-year expectations (`rows`, `years[]`) and metric expectations. Existing
  fixtures (`planner.qa.fixture_names()`): `zero-return-savings-drawdown`,
  `single-401k-contribution-growth`, `retirement-spend-down-order`, `rmd`, `rmd-with-returns`,
  `capital-gains-basis`, `employer-match`, `shortfall-bankruptcy`, `cash-vs-taxable-order`,
  `unpaid-tax-residual`, six Canada acceptance fixtures (`ca-savings-drawdown`,
  `ca-rrif-minimums`, `ca-cpp-oas`, `ca-tfsa-order`, `ca-contribution-limits`, `ca-retirement`,
  `ca-oas-clawback`;
  commits `910d06a` / `2fdd849`), plus the rule-only `ss-taxation/cases.json` (US Social Security
  oracles) and `ca-tax/cases.json` (Canada rule oracles, `358ebce`). Row-level invariants (no negative
  balances, conservation, determinism, seeded Monte Carlo repeatability, settlement convergence)
  live in `packages/qa/lib.blood` / `qa_tests.blood`. QA's verification record is
  [`docs/qa/feature-status.md`](qa/feature-status.md).
- To check a fixture by hand: feed `fixtures/<name>/plan.json` to
  `blood run planner.cli.main -- run fixtures/<name>/plan.json --json` and compare with
  `expected.json`.
- Never copy fixtures, tables, CSVs or test text from the reference repositories — QA writes
  them from hand calculations and authoritative sources.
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
| Validation issue returned from `validate` | See the message and the `field` path (e.g. `Life expectancy must be greater than current age`); fix the plan field named. |

More Blood pitfalls (ownership, `needs`/`fails` order, `pub` on fields, `@derive`) are in
`docs/development.md` and `docs/working-agreement.md`.
