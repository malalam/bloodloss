# mjcrepeau/retirement-planner — exhaustive feature & calculation inventory

Source read: `/tmp/ref/retirement-planner` (mjcrepeau/retirement-planner, MIT, "✨Vibe✨ coded with Claude"),
React 19 + TypeScript + Vite 7 + Tailwind v4 + Recharts 3 + uuid; ~4.4k lines of engine/country code, ~9k lines of components/tests.
README.md, CLAUDE.md, docs/household-plan.md, `src/types/index.ts`, `src/utils/**`, `src/countries/**`, `src/hooks/**`,
`src/components/**`, `src/tests/**`, `src/App.tsx`, `public/*`, `index.html`, `vite.config.ts` were read.
Anything not verifiable from the code is marked "(check)".

---

## 1. Product overview

**What it is.** A single-page, client-only retirement calculator that (a) projects investment account growth from
"now" to a retirement age (accumulation phase), then (b) simulates year-by-year tax-aware withdrawals from the
retirement age through a life-expectancy age (withdrawal phase), showing taxes, income streams, government
benefits, penalties, portfolio longevity, and a "portfolio needed" figure when spending is entered as an amount.
Supports the **United States** and **Canada** as pluggable country modules.

**Screens / layout** (one page, no router):
- Floating "liquid glass" **toolbar** (sticky, top): app title "Retirement Planner", a **results tab strip**
  (`Summary | Accumulation | Retirement | Methodology`, hidden when there are no accounts), **CountrySelector**
  (US/CA), **Export menu** (Save plan .json / Load plan .json / Print / Save as PDF), **Reset all data** icon
  (confirm modal), **Theme menu** (System / Light / Dark). On mobile (`<md`) the right-hand controls collapse into
  a hamburger menu that lists country, export items, reset and an inline theme segmented control. Below `lg` the tab
  row folds away on scroll-down and opens on scroll-up/tap/focus.
- **Inputs panel** (left, one glass panel, `22rem`/`24rem` at `xl`): an accordion of 4 sections (one open at a time),
  each with a summary readout in its header: **Investment accounts** (total balance), **Personal profile**
  ("Age N, retire at M"), **Income streams** ("$X/mo" or "N streams"), **Economic assumptions** ("3.0% inflation").
- **Results area** (right, typeset directly on the page): a row with the **Returns** segmented control
  (Conservative / Expected / Optimistic) + live adjustment text; then the selected tab's content. Empty state when
  no accounts: "Add your first account" + button to open the accounts section.
- **Footer**: disclaimer + "Tax calculations use 2027 tax tables, indexed with your inflation assumption" + GitHub link.
- **Overlays** (rendered at root): country-switch confirm modal, load-plan confirm modal (preview of incoming plan),
  import-error modal, reset-confirm modal, "Couldn't save your plan" modal, off-screen **PrintReport** (mounted
  during print only).

**Tabs' content.**
- *Summary*: SummaryCards (headline "Portfolio at retirement, age N" + real-dollar line + needed/surplus line +
  account-group breakdown bar and legend + "How this is calculated" collapse; 4–5 key-figure tiles with
  click-to-open derivation panel; RetirementTimeline; callouts for invalid ages / early depletion) and the
  "Portfolio composition at retirement" donut pair.
- *Accumulation*: "Account growth" stacked area chart, "Year-by-year data" (collapsible, 3 views, CSV), composition donuts.
- *Retirement*: "Portfolio drawdown" stacked area chart, "Annual retirement income" composed chart, "Tax burden over
  time" composed chart, "Year-by-year data" (collapsible, 5 views, CSV).
- *Methodology*: long-form reference (formulas, brackets, RMD/RRIF tables, withdrawal order, limitations).

**Tech stack (10 lines).**
1. React 19.2 (`react-dom/client`, `StrictMode`), TypeScript 5.9, Vite 7 (base path from `BASE_PATH`, recharts split into a `recharts-vendor` chunk).
2. Tailwind CSS v4 via `@tailwindcss/vite` (`@custom-variant dark (&:where(.dark, .dark *))`), CSS-variable theme tokens, two materials: "paper" (results) and "glass" (controls).
3. Recharts 3.6 for all charts (AreaChart / ComposedChart / PieChart, `ResponsiveContainer` with numeric heights 320 / 208).
4. Inter variable font vendored locally (`src/assets/fonts/`, OFL); no serif, no italics.
5. `uuid` v13 for account/stream ids.
6. Tests: plain `tsx` scripts (no test framework) run by `npm test` — calculations, export, invariants (seeded PRNG), provinces, benefits, storage, format.
7. Persistence: `localStorage` only (5 plan keys + `theme`); no backend; Docker/nginx + GitHub Pages deploy workflows exist.
8. PWA: hand-written `public/sw.js` service worker (registered only in production), `manifest.webmanifest`, generated icon set.
9. ESLint 9 flat config (typescript-eslint, react-hooks, react-refresh).
10. Node 20.19+/22.12+ (CI uses Node 24); `Dockerfile` + `docker-compose.yml` provided.

---

## 2. Data model inventory

### 2.1 Enums / unions (`src/types/index.ts`)

| Enum | Values |
|---|---|
| `CountryCode` | `'US' \| 'CA'` |
| `USAccountType` | `traditional_401k`, `roth_401k`, `traditional_ira`, `roth_ira`, `taxable`, `hsa` |
| `CAAccountType` | `rrsp`, `tfsa`, `rrif`, `lira`, `lif`, `fhsa`, `non_registered`, `employer_rrsp` |
| `AccountType` | union of the 14 above; runtime list `ALL_ACCOUNT_TYPES` + `isAccountType()` guard (export validation) |
| `FilingStatus` | `single`, `married_filing_jointly` (US only) |
| `TaxTreatment` (derived) | `pretax`, `roth`, `taxable`, `hsa` — via `getTaxTreatment(type)` |
| `IncomeTaxTreatment` | `social_security`, `fully_taxable`, `other_income`, `tax_free` (labels: "Social Security", "Pension / Annuity", "Other Income", "Tax-Free"); runtime list `ALL_INCOME_TAX_TREATMENTS` + `isIncomeTaxTreatment()` |
| `ContributionMode` | `amount`, `salaryPercent` |
| `HsaCoverage` | `self`, `family` |
| `SpendingMode` | `withdrawalRate` (default), `amount` |
| `ReturnScenario` | `conservative`, `expected`, `optimistic` (not stored in the plan) |
| Regions (US) | 50 states + `DC` (code + name) in `US_STATES`; `region` is a state code but is **not used** in US tax math (a flat `stateTaxRate` is) |
| Regions (CA) | provinces/territories: `AB, BC, MB, NB, NL, NS, NT, NU, ON, PE, QC, SK, YT` |

**Tax-treatment mapping** (`getTaxTreatment`):
- `pretax`: `traditional_401k`, `traditional_ira`, `rrsp`, `rrif`, `lira`, `lif`, `fhsa`, `employer_rrsp`
- `roth`: `roth_401k`, `roth_ira`, `tfsa`
- `taxable`: `taxable`, `non_registered`
- `hsa`: `hsa`

**Account type metadata** (country `accountTypes`: type, label, taxTreatment, description):
- US: Traditional 401(k) (pretax, "Employer-sponsored retirement account with pre-tax contributions"), Roth 401(k)
  (roth), Traditional IRA (pretax), Roth IRA (roth), Taxable Brokerage (taxable, "capital gains treatment"), HSA
  (hsa, "triple tax-advantaged").
- CA: RRSP (pretax), TFSA (roth), RRIF (pretax, "converted from RRSP"), LIRA (pretax, "locked-in, from pension
  transfers"), LIF (pretax, "converted from LIRA"), FHSA (pretax — "unused funds assumed to transfer to an RRSP and
  fully taxable on withdrawal"), Non-Registered (taxable), Employer RRSP (pretax, "RRSP with employer matching").

**Account groupings** (used by summary breakdown bar, composition donut "By account type", `breakdownByGroup`):
- US: `traditional` ("Traditional Accounts", colour `--pretax`, types traditional_401k/traditional_ira), `roth`
  ("Roth Accounts", `--roth`), `taxable` ("Taxable Accounts", `--taxable`), `hsa` ("HSA", `--hsa`).
- CA: `rrsp_rrif` ("RRSP/RRIF", `--pretax`, rrsp/rrif/employer_rrsp), `tfsa` ("TFSA", `--roth`), `lira_lif`
  ("LIRA/LIF", `--locked`, lira/lif), `fhsa` ("FHSA", `--hsa`), `non_registered` ("Non-Registered", `--taxable`).

### 2.2 `Profile` (`retirement-planner-profile`)

| Field | Type / units | Semantics | Default / constraints |
|---|---|---|---|
| `country` | `'US' \| 'CA'` | set from context; tolerated missing in old plans | filled on load (`withProfileCountry`) |
| `currentAge` | years (int) | age today | 35; UI 18–100; import 18–100 integer |
| `retirementAge` | years (int) | planned retirement; `[ currentAge` means "already retired" (engine uses `max(retirementAge, currentAge)`) | 65; UI 18–100; import 18–100; no cross-field validation |
| `lifeExpectancy` | years (int) | last simulated age (inclusive) | 90; UI 18–120; import 18–120 and `>= max(currentAge, retirementAge)` |
| `region` | state/province code | US: unused default (`'CA'` California); CA: province for tax | US `'CA'`, CA `'ON'`; import must be a valid region of the file's country (missing → country default) |
| `filingStatus` | `FilingStatus` | US only; drives brackets, deduction, CG brackets, NIIT, SS thresholds, bracket fill, couple predicate | US default `married_filing_jointly`; CA plans start without it |
| `stateTaxRate` | decimal (0–1) | US only; flat state rate | 0.05; UI 0–15% (1 decimal); import 0..1 |
| `socialSecurityBenefit` | $/yr, today's $ | **Canada CPP** at age 65 (field name reused); US uses income streams (legacy US values are migrated into a `social_security` income stream once on load and the fields cleared) | CA default `CPP_MAX_MONTHLY*12` = $18,091.80; import ≥ 0 |
| `socialSecurityStartAge` | yrs | CPP start age; clamped 60–70 in the engine; missing → 65 | 65; UI 60–70; import 0–120 |
| `secondaryBenefitStartAge` | yrs | Canada **OAS** start age; clamped 65–70; missing → 65 | 65; UI 65–70 |
| `secondaryBenefitAmount` | $/yr, today's $ | OAS at 65; **undefined → full OAS maximum** in the engine, explicit 0 → no OAS | default `OAS_MAX_MONTHLY*12` = $9,186.60 |
| `salary` | $/yr gross, today's $ | drives `% of pay` contributions and salary-based employer formula | unset/0 = ignored; UI min 0 |
| `salaryGrowthRate` | decimal | yearly raise | `DEFAULT_SALARY_GROWTH` 0.03; UI 0–20%; import −0.99..1 |
| `incomeSplitting` | boolean | Canada only: "Taxed as: a couple, splitting income" (tax = 2 × tax on half; bracket fill doubles; OAS clawback tested on half) | false |

### 2.3 `Account` (array in `retirement-planner-accounts`)

| Field | Type / units | Semantics | Defaults / validation |
|---|---|---|---|
| `id` | string (uuid) | key; import: non-empty, unique across accounts, not reserved (`__proto__`, `constructor`, `prototype`, `total`, `totalReal`, `age`, `year`, `inflationFactor`, `rmd`, `penalties`, `governmentBenefits`), must not contain `~employer` or end `:employer` | uuidv4 |
| `name` | string | display | required (form) |
| `type` | `AccountType` | must belong to the file's country on import | form default = first type of country (`traditional_401k` / `rrsp`) |
| `balance` | $ | current balance | 0; ≥ 0 |
| `annualContribution` | $/yr (today's $, grows by `contributionGrowthRate`) | used in `amount` mode | 0; ≥ 0 |
| `contributionGrowthRate` | decimal | yearly growth of a dollar contribution | 0.03; UI 0–20%; import −0.99..1 |
| `returnRate` | decimal | expected return **during accumulation only** (retirement uses the single `retirementReturnRate`) | 0.07; UI 0–20%; import −0.99..1 |
| `contributionMode` | `'amount' \| 'salaryPercent'` | workplace accounts only; salaryPercent needs a salary > 0 | form select appears only when account accepts employer contributions and a salary exists |
| `contributionPercent` | decimal share of salary (0–1) | in `salaryPercent` mode; ignores `annualContribution`/`contributionGrowthRate` | UI 0–100% (1 decimal) |
| `employer` | `EmployerContribution` | salary-based formula (replaces legacy pair when a salary exists) | see below |
| `employerMatchPercent` | decimal (0–5) | legacy contribution-based match: employer adds this share of your contribution | UI 0–200%; import 0..5; used only when no salary (or no formula) |
| `employerMatchLimit` | $/yr | legacy dollar cap on that match (not indexed) | ≥ 0 |
| `hsaCoverage` | `'self' \| 'family'` | HSA limit choice (US) | form default `self` |
| `salary` | $/yr | this account's own salary (spouse's 401(k), second job) overriding `Profile.salary` for its percent-of-pay contribution and employer formula | unset = profile's; form behind "Use a different salary for this account" link (auto-open for a spouse's account) |
| `salaryGrowthRate` | decimal | raise for that own salary (falls back `profile.salaryGrowthRate` → 0.03) | UI 0–20% |
| `contributionEndAge` | yrs | own **and** employer contributions stop from this age (plan's age); ignored at/past retirement age; must be `> currentAge` (form) | unset = until retirement; form "Advanced" collapse |
| `spouse` | boolean | marks a spouse's account: only groups US contribution-limit checks, tags the list/print; ignored by the engine | asked only for couples (US MFJ / CA taxed as couple); kept but ignored when the plan isn't a couple's |
| `employerContributionsRoth` | boolean | Roth 401(k) only: employer money goes into the Roth 401(k) instead of a generated pre-tax sub-account | default false ("Pre-tax (most plans)") |
| `employerFundsFor` | string | **generated only** (never stored): parent id of a pre-tax employer sub-account (`<id>~employer`) | — |
| `withdrawalRules.startAge` | yrs | age withdrawals may begin; stored only when it differs from the default (`chosenWithdrawalRules`); form min = currentAge, max = `getMaxWithdrawalAge` | default per type (see §3.5) |
| `costBasis` | $ | taxable accounts only: original investment for gains; defaults to full balance; accumulation contributions added | 0 ≤ basis ≤ balance (form) |

`EmployerContribution`: `flatPercent` (decimal of salary, paid regardless of contribution; UI 0–25%), `matchTiers[]`
each `{ rate: decimal (1 = 100%; UI 0–300%, import 0..5), upToPercent: decimal of salary (cumulative upper bound; UI 0–100%) }`,
`annualMatchCap?` ($/yr cap on the match portion, not indexed). UI requires unique tier upper bounds.

**Defaults.** US default accounts: "Company 401(k)" traditional_401k balance 150,000, contribution 15,000/yr, growth
3%, return 7%, `employerMatchPercent` 0.5, `employerMatchLimit` 3,000; "Roth IRA" balance 40,000, contribution
7,000/yr, growth 0%, return 7%. CA default accounts: "Employer RRSP" (employer_rrsp) 150,000 / 15,000 / 3% / 7% /
match 50% capped 3,000; "TFSA" 40,000 / 7,000 / 0% / 7%. (New accounts: type = country's first type, balance 0,
contribution 0, growth 3%, return 7%.)

### 2.4 `IncomeStream` (array in `retirement-planner-income-streams`)

| Field | Type / units | Semantics | Defaults / constraints |
|---|---|---|---|
| `id` | string (uuid) | unique, same reserved-id rules | uuidv4 |
| `name` | string | required in form; placeholder "Social Security" (US) / "Spouse's CPP" (CA) | — |
| `monthlyAmount` | $/mo, today's $ (or fixed nominal if `inflationAdjusted === false`) | must be > 0 (form); annual = ×12 | 0 |
| `startAge` | yrs (int 0–120) | first age paid | US new stream 67; CA new stream 65 |
| `endAge?` | yrs | **last** age paid (inclusive); blank = lifelong; must be ≥ startAge | unset |
| `taxTreatment` | `IncomeTaxTreatment` | see enum; new-stream default US `social_security`, CA `fully_taxable` | required |
| `inflationAdjusted?` | boolean | undefined/true = rises with inflation from today's dollars; `false` = fixed nominal payment | stored only when `false` |

Default US income stream: "Social Security", $2,500/mo, start 67, `social_security`. Canada: none.
List UI shows a colour dot by tax treatment, tax treatment label, `age N–M` or `age N+`, $/mo + $/yr, and "Total when
all are paying".

### 2.5 `Assumptions` (`retirement-planner-assumptions`)

| Field | Type / units | Semantics | Defaults / constraints |
|---|---|---|---|
| `inflationRate` | decimal | inflation for spending, benefits, streams, bracket indexing | 0.03; UI 0–10% (1 decimal); import `> −1` and `≤ 1` |
| `safeWithdrawalRate` | decimal | % of portfolio at retirement spent in year 1 (pre-tax; grows with inflation) | 0.04; UI 1–10%; import 0..1 |
| `retirementReturnRate` | decimal | return on **every** account each retirement year | 0.05; UI 0–15%; import −0.99..1 |
| `spendingMode?` | `SpendingMode` | default `withdrawalRate` when unset | — |
| `annualSpending?` | $/yr, today's $, **after tax** | base spending in amount mode (from retirement, inflated each year) | when switching to amount mode and unset, set to `round(current first-year spending /1000)*1000` |
| `spendingSteps?` | `SpendingStep[]` `{ fromAge: int, annualSpending: number }` | changes at ages after retirement (latest reached wins); steps with `fromAge <= retirementAge` are **ignored** by the engine; import forbids duplicate `fromAge`; form warns both; form keeps list sorted; ages min `retirementAge+1` (UI) | "Add a spending change" adds `min(120, latest+10)` at 80% of the previous amount, rounded to $1,000 |
| `conservativeReturnSpread?` | decimal | points subtracted from every return in Conservative | 0.02; UI 0–10% |
| `optimisticReturnSpread?` | decimal | points added in Optimistic | 0.02; UI 0–10% |
| `appliedReturnScenario?` | `{ scenario, adjustment }` | **generated only** on the scenario-shifted copy so exports/print can name it | never stored |

### 2.6 Other persisted / derived types

- `AppState` = `{ accounts, profile, assumptions }` (incomeStreams is separate in storage).
- `TaxBracket { min, max (Infinity), rate }`; `RMDEntry { age, divisor }`.
- `YearlyAccountBalance`: `age, year, balances{id→$}, totalBalance, contributions{id→$}, employerContributions{id→$}, salary` (row `i` = start of year `i` years from now; its contributions land in the next row; the retirement-age row records none).
- `AccumulationResult`: `yearlyBalances[]`, `finalBalances{}`, `totalAtRetirement`, `breakdownByGroup{}`, `finalCostBasis{}` (taxable basis at retirement).
- `YearlyWithdrawal`: `age, year, withdrawals{id→$}, remainingBalances{id→$}, totalWithdrawal, governmentBenefitIncome, incomeStreamIncome, incomeByStream{id→$}, grossIncome, federalTax, stateTax (regional for CA), totalTax, afterTaxIncome, targetSpending, rmdAmount, totalRemainingBalance, earlyWithdrawalPenalties[{amount, accountId, accountName}], totalPenalties, spendingShortfall`.
- `RetirementResult`: `yearlyWithdrawals[]`, `portfolioDepletionAge | null`, `lifetimeTaxesPaid`, `sustainableMonthlyWithdrawal`, `sustainableAnnualWithdrawal`, `accountDepletionAges{id→age|null}`.
- `BenefitCalculation { age, monthlyAmount, annualAmount, grossAnnualAmount?, clawback? }`; Canadian variant adds `benefit: 'cpp'|'oas'` and always `grossAnnualAmount`/`clawback`.
- `PenaltyInfo { penaltyAge, penaltyRate, appliesToAccountType }`; `AccountGroup { id, label, color, accountTypes[], description? }`.

### 2.7 Storage keys

`retirement-planner-accounts`, `retirement-planner-profile`, `retirement-planner-assumptions`,
`retirement-planner-income-streams`, `retirement-planner-country`, plus `theme` (`'system'|'light'|'dark'`) and
legacy `darkMode` (migrated once). Multi-key writes use `writeStorageEntries` (all-or-nothing with rollback).

---

## 3. Calculation semantics

### 3.1 Time, ages, years

- Calendar year of "today": `currentCalendarYear()` (real clock; tests pin it via `pinCurrentYear`).
- `effectiveRetirementAge(profile) = max(retirementAge, currentAge)` — retirement age, or today's age if already retired. Used for: withdrawal phase start, accumulation length, default withdrawal ages, `SummaryCards`, methodology.
- `birthYearFromAge(currentAge) = currentCalendarYear() - currentAge` (may be off by one; only matters for the 1959/1960 RMD cohort).
- Accumulation rows: `i = 0 … yearsToRetirement` where `yearsToRetirement = effectiveRetirementAge - currentAge` → `yearsToRetirement + 1` rows; row age `currentAge + i`, year `currentYear + i`. Row `i < yearsToRetirement` is a "working" year.
- Retirement rows: `age = retireAge + i` for `i = 0 … lifeExpectancy - retireAge` → `lifeExpectancy - retireAge + 1` rows; calendar `year = currentYear + (retireAge - currentAge) + i`. Empty when `lifeExpectancy < retireAge` (no rows; `retirementYears` negative → loop never runs).
- Inflation multiplier for a year: `(1 + inflationRate)^(age - currentAge)` ("today's dollars" → nominal). Tax index factor: `(1 + inflationRate)^(calendarYear - TAX_DATA_YEAR)` with `TAX_DATA_YEAR = 2027` for both countries — i.e. brackets/deductions/personal amounts are indexed **from 2027**, not from today (a year before 2027 gets a factor < 1).
- Determinism: the whole pipeline is a pure function of `(accounts, profile, assumptions, incomeStreams, scenario, currentCalendarYear())`; no randomness (asserted by `invariants.test.ts`: the same plan run twice gives byte-identical results).

### 3.2 Accumulation phase (`utils/projections.calculateAccumulation`)

Per account, start `balance = account.balance`; taxable accounts start `costBasis = min(costBasis ?? balance, balance)`.

For each working year index `i`:
1. `salary = salaryForYear(profile, i) = profile.salary × (1 + (profile.salaryGrowthRate ?? 0.03))^i` (0 if no salary).
2. Per account: `contributing = working && (contributionEndAge === undefined || currentAge + i < contributionEndAge)`.
   - `pay = accountSalaryForYear(account, profile, i)` = `account.salary × (1 + (account.salaryGrowthRate ?? profile.salaryGrowthRate ?? 0.03))^i` if `account.salary > 0`, else `salary`.
   - `own = contributing ? (salaryPercent mode && pay > 0 ? max(0, contributionPercent) × pay : annualContribution × (1 + contributionGrowthRate)^i) : 0`.
   - `employer = contributing ? calculateEmployerContribution(account, own, pay).total : 0`.
3. Roth 401(k) pre-tax employer sub-account: if `account.employerFundsFor` points to a parent id present in
   `employerContributions`, the sub-account receives the parent's employer contribution and the parent's is set to 0.
4. Row recorded with balances **before** this year's growth/contributions, plus this year's `contributions`, `employerContributions`, `salary`.
5. Balance update: `balance = balance × (1 + account.returnRate) + own + employer` (return on the starting balance, contributions added at year-end with no same-year return). For taxable accounts `costBasis += own + employer`.
6. The final row (age = retireAge) records zeros for contributions/employer/salary and its balances become `finalBalances`.
7. `totalAtRetirement = Σ finalBalances`; `breakdownByGroup` = Σ final balances per country grouping; `finalCostBasis` returned.

**Employer contribution math** (`utils/employerContributions.ts`):
- Applies only to `acceptsEmployerContributions` = `traditional_401k`, `roth_401k`, `employer_rrsp`.
- If `account.employer` exists **and** `salary > 0`: `flat = max(0, flatPercent) × salary`;
  `match = matchPercentOfSalary(tiers, own / salary) × salary`, where tiers are filtered (`rate > 0 && upToPercent > 0`) and
  sorted by `upToPercent`; for each tier, `slice = max(0, min(employeePercent, tier.upToPercent) - previousBound)`,
  `match += slice × tier.rate`, `previousBound = max(previousBound, tier.upToPercent)`. Then
  `match = min(match, annualMatchCap)` if `annualMatchCap > 0`. Total = flat + match.
- Else (no salary, or no formula): legacy `match = min(own × employerMatchPercent, employerMatchLimit)` (needs both > 0).
- Helpers: `maxEmployerPercent` (flat + match at the highest tier bound), `fullMatchPercent` (last tier bound),
  `convertLegacyMatch` → `{flatPercent: 0, matchTiers: [{rate, upToPercent: round(limit/(rate×salary), 0.001)}]}`.
- **Roth 401(k) employer money** (`utils/employerSubAccounts.ts`): `routesEmployerPretax` when type is `roth_401k`,
  `employerContributionsRoth !== true`, and the account has any employer contribution config. `withEmployerSubAccounts`
  inserts a generated `traditional_401k` with id `<id>~employer`, name `<name> – employer (pre-tax)`, balance 0,
  same `returnRate`, `employerFundsFor` = parent id, `spouse` copied; it takes the parent's `withdrawalRules` **only
  when the chosen start age ≥ 60** (the traditional 401(k) penalty-free age), otherwise it gets the traditional default (60).
  Today's Roth 401(k) balance is treated as all Roth.

### 3.3 Withdrawal phase — year loop (`utils/withdrawals.calculateWithdrawals`)

Setup:
- `profile.retirementAge := effectiveRetirementAge(...)`; `retirementStartYear = currentYear + (retireAge - currentAge)`; `birthYear = currentYear - currentAge`.
- `taxDataYear = 2027` (both countries). `meansTestThresholdIndex = taxIndexFactor(currentYear, inflation, 2027)`.
- Account states from `accumulationResult.finalBalances[id]` (0 if missing); taxable `costBasis = min(accumulationResult.finalCostBasis[id] ?? account.costBasis ?? account.balance, finalBalance)`; non-taxable basis 0.
- `spendingIsAfterTax = spendingMode === 'amount'`.
- First-year target spending: rate mode `totalPortfolio × safeWithdrawalRate` (nominal, pre-tax); amount mode
  `spendingAtAge(assumptions, retireAge, planRetirementAge) × (1+infl)^(retireAge − currentAge)`. `firstYearSpending` remembered.
- `previousYearTaxableIncomeToday` starts as `targetSpending / (1+infl)^(retireAge − currentAge)` (the estimate used for the first year's means test).
- `governmentBenefitTaxableRate` = 0.85 (US) / 1.0 (CA).
- `accountDepletionAges[id] = null` for every account.

Each year (age, calendar year):
1. `inflationMultiplier = (1+infl)^(age − currentAge)`; `taxIndex = taxIndexFactor(year, infl, 2027)`. In amount mode `targetSpending = spendingAtAge(assumptions, age, planRetirementAge) × inflationMultiplier`.
2. **Government benefits**: `countryConfig.calculateRetirementBenefits(profile, age, previousYearTaxableIncomeToday, meansTestThresholdIndex)` → annual amounts in today's dollars, summed, then `× inflationMultiplier`. Clawback (today's dollars) summed separately. (US: profile SS fields; if set, pays `socialSecurityBenefit × inflationMultiplier` from `socialSecurityStartAge`; in practice US uses income streams.)
3. **Income streams**: `calculateIncomeStreamBenefits(streams, age, inflationMultiplier)`: a stream pays when `age >= startAge && (endAge === undefined || age <= endAge)`; amount = `monthlyAmount × 12 × (inflationAdjusted === false ? 1 : inflationMultiplier)`; totals by stream and by tax treatment.
4. `totalRetirementIncome = governmentBenefitIncome + incomeStreamIncome`.
5. **Minimum withdrawals**: for every traditional account state (regardless of start-age availability),
   `minWithdrawal = countryConfig.getMinimumWithdrawal(age, balance, type, birthYear)`; `rmdAmount = Σ`. (Per-account, based on the current balance, which is the prior year-end balance grown by the prior year's return.)
6. **Bracket-fill planning estimate** `nonPortfolioTaxableIncome = governmentBenefitIncome × govRate + social_security streams × 0.85 + fully_taxable streams + other_income streams` (tax-free excluded; US benefits estimated at the flat 85%).
7. `simulateYear(spendingNeed)` on **copies** of the account states:
   a. `performTaxOptimizedWithdrawal(...)` (see 3.4) → withdrawals, `traditionalWithdrawal`, `taxableGains`, per account, per-account penalty records, `shortfall`.
   b. Penalties: `calculatePenalties(withdrawals, age, config)` — per withdrawal record, if `getPenaltyInfo(type).appliesToAccountType && age < penaltyAge`, penalty = `config.calculateEarlyWithdrawalPenalty(amount, type, age)` (US: `amount × 0.10`); list of `{amount, accountId, accountName}`. `totalPenalties = Σ`.
   c. Growth: every state's remaining balance `×= (1 + assumptions.retirementReturnRate)` (same rate for all accounts).
   d. Taxes: `capitalGains = withdrawals.taxableGains`;
      `otherIncomeForBenefitTax = traditionalWithdrawal + pensionTaxable + otherIncomeTaxable + capitalGains`;
      `benefitTaxable = config.getTaxableGovernmentBenefits(governmentBenefitIncome, social_security stream income, otherIncomeForBenefitTax, profile)`;
      `ordinaryIncome = traditionalWithdrawal + benefitTaxable + pensionTaxable + otherIncomeTaxable`;
      `{ federalTax, regionalTax, taxableIncome } = config.calculateYearlyTaxes(ordinaryIncome, capitalGains, profile, taxIndex, benefitTaxable)`;
      `totalTax = federalTax + regionalTax + totalPenalties`; `yearTaxableIncome = taxableIncome` (ordinary income + included capital gains, before deductions).
8. **After-tax settling** (amount mode only): start `trial = simulateYear(targetSpending)`; loop up to **40 passes**:
   `gap = targetSpending + trial.totalTax − need`; stop when `|gap| < $0.50`; track `below`/`above` bounds from the sign of `gap`; `next = need + gap` (fixed point), switching to a secant step
   `next = need − gap/slope` when `|gap| > 0.7 × |previousGap|` (slope from the last two passes, finite and negative), clamped into `(below, above)` or replaced by the midpoint; commit the last trial.
9. Commit the trial's account states and `accountDepletionAges`. `lifetimeTaxesPaid += totalTax`.
10. `shortfall = spendingShortfall > SHORTFALL_TOLERANCE ($1) ? shortfall : 0`; first such age sets `portfolioDepletionAge`.
11. Record row: `grossIncome = totalWithdrawal + governmentBenefitIncome + incomeStreamIncome`; `afterTaxIncome = grossIncome − totalTax`; `remainingBalances` after growth; `spendingShortfall = shortfall`; `rmdAmount`.
12. `previousYearTaxableIncomeToday = yearTaxableIncome / inflationMultiplier + clawbackToday` (taxable income deflated to today's dollars, with the OAS clawback added back because the recovery tax is assessed on income before its own repayment).
13. In rate mode `targetSpending ×= (1 + inflationRate)` for next year; in amount mode it is recomputed from the step table next iteration.

Outputs: `sustainableAnnualWithdrawal = amountMode ? firstYearSpending : totalPortfolio × safeWithdrawalRate` (nominal; callers deflate), `sustainableMonthlyWithdrawal = /12`, `portfolioDepletionAge`, `lifetimeTaxesPaid`, `accountDepletionAges`, `yearlyWithdrawals`.

If `accounts.length === 0`, `useRetirementCalc.calculateRetirementPhase` returns an empty `RetirementResult` (no rows). With accounts but $0 projected balances the phase still runs (income streams still taxed; any unmet spending shows as a shortfall).

### 3.4 Withdrawal order — exact steps (`performTaxOptimizedWithdrawal`)

`remainingNeed = max(0, targetSpending − totalRetirementIncome)`. Available accounts = those with
`age >= accountStartAge(account)` where
`accountStartAge = min(configured start age || getDefaultWithdrawalAge(...), getMaxWithdrawalAge(account, Infinity, config, birthYear, retireAge))`
(so an account owing a minimum is always available from that minimum's start age even if a later age was saved).
Buckets of available accounts: traditional (`config.isTraditionalAccount`), roth (`getTaxTreatment === 'roth'`), taxable, hsa. Accounts are iterated in **plan array order** within each step.

1. **RMD / RRIF minimum**: `rmdRemaining = rmdAmount`; for each available traditional account (in order), withdraw `min(rmdRemaining, balance)`; counts as `traditionalWithdrawal`, reduces `remainingNeed`.
2. **Fill the low bracket**: `targetOrdinaryIncome = config.getLowBracketFillTarget(filingStatus, profile) × taxIndex`;
   `currentOrdinaryIncome = traditionalWithdrawal (incl. RMDs) + nonPortfolioTaxableIncome`;
   `room = max(0, target − current)`; `additional = min(room, remainingNeed)`; drawn from available traditional accounts in order (never more than remaining need — no Roth conversions).
3. **Roth / TFSA** available accounts: `min(remainingNeed, balance)`.
4. **Taxable / non-registered** available accounts: `min(remainingNeed, balance)`; gains portion = `withdrawal × gainRatio`, `gainRatio = min(1, max(0, 1 − costBasis/balance))` on the pre-withdrawal balance; basis reduced proportionally (`costBasis *= balanceAfter / (balanceAfter + withdrawal)`, or 0 if emptied).
5. **HSA** available accounts (US; tax-free).
6. **More traditional** available accounts if need remains.
7. **Early-access fallback**: if still short, take from accounts **not yet available** (`age < startAge && balance > 0`), ranked `(isPenalized ? 10 : 0) + (traditional ? 3 : {roth: 0, taxable: 1, hsa: 2}[treatment])` — i.e. penalty-free accounts first (Roth/TFSA, taxable, HSA, then pre-tax past the penalty age), penalized accounts last. Withdrawals here also produce gain ratio/basis handling and penalty records (penalty applies to any penalized withdrawal wherever in the order).
8. `shortfall = max(0, remainingNeed)`; `accountDepletionAges[id]` is set to the age when a balance hits 0.

**Low-bracket fill targets**:
- US: `standardDeduction + top of the 12% bracket` (2027: single 16,600 + 52,025 = **68,625**; MFJ 33,200 + 104,050 = **137,250**), × `taxIndex`.
- Canada: **top of the first federal bracket** = 60,044 (2027), × 2 if `incomeSplitting`, × `taxIndex` (the basic personal amount is a credit, so it does not extend the bracket).

**US early-withdrawal penalty**: 10% on every withdrawal from `traditional_401k` / `traditional_ira` while `age < 59.5` (any step). No rule-of-55, no 72(t). Canada: none (`penaltyAge 0, rate 0, appliesToAccountType false`).

### 3.5 Withdrawal start ages (`utils/withdrawalDefaults.ts`)

- `getDefaultWithdrawalAge(account, retirementAge, config, birthYear)`:
  - if `owesMinimumEveryYear` (traditional account whose `getMinimumWithdrawal(50, 100000, type, birthYear) > 0`, i.e. Canadian `rrif`/`lif`) → `retirementAge`;
  - if the type has an early-withdrawal penalty (US traditional) → `min(ceil(penaltyAge), rmdAge?)` → **60**;
  - else → `min(retirementAge, rmdAge?)` (RMD age only if the type actually has a minimum: US traditional 73/75; CA 72).
- `getMaxWithdrawalAge(account, lifeExpectancy, config, birthYear, retireAge)`:
  - `owesMinimumEveryYear` and a retirement age given → `min(retireAge, lifeExpectancy)`;
  - traditional with a minimum → RMD age (73/75 US, 72 CA);
  - else `lifeExpectancy`.
- `withWithdrawalAge(account, profile, config)`: fills the default in memory when the account has no `withdrawalRules` (results only; storage keeps only user choices). `chosenWithdrawalRules(startAge, defaultAge)` stores nothing when equal to the default.
- `accountStartAge` in the engine = `min(configured||default, getMaxWithdrawalAge(...))`.

### 3.6 United States tax

**2027 federal ordinary brackets** (`TAX_BRACKETS_SINGLE`, Rev. Proc. 2026-35):

| Single | Rate | | MFJ | Rate |
|---|---|---|---|---|
| 0 – 12,800 | 10% | | 0 – 25,600 | 10% |
| 12,800 – 52,025 | 12% | | 25,600 – 104,050 | 12% |
| 52,025 – 109,125 | 22% | | 104,050 – 218,250 | 22% |
| 109,125 – 208,325 | 24% | | 218,250 – 416,650 | 24% |
| 208,325 – 264,550 | 32% | | 416,650 – 529,100 | 32% |
| 264,550 – 661,375 | 35% | | 529,100 – 793,650 | 35% |
| 661,375+ | 37% | | 793,650+ | 37% |

- **Standard deduction** (2027, reflects OBBBA increases): single **16,600**, MFJ **33,200**, × `indexFactor`.
- Brackets, deduction and the bracket-fill target are scaled by `scaleBrackets(brackets, indexFactor)` (`min`/`max` × factor; `rate` unchanged).
- **Federal ordinary tax**: `calculateFederalIncomeTax(max(0, ordinaryIncome − deduction), status, factor)` — progressive on the taxable ordinary income.
- **Long-term capital gains brackets** (2027): single 0% to 51,050 / 15% to 563,200 / 20% above; MFJ 0% to 102,100 / 15% to 633,600 / 20% above; scaled by the factor.
- **Capital gains tax** (`calculateCapitalGainsTax(gains, otherTaxableIncome, status, factor)`): mirrors the Qualified Dividends & Capital Gain worksheet — `incomeBase = max(0, ordinary − deduction)`, `unusedDeduction = max(0, deduction − ordinary)`, `remainingGains = max(0, gains − unusedDeduction)`, then gains fill the CG brackets starting at `currentIncome = incomeBase`, taxing only the slice above each bracket's `min`. (So an unused standard deduction shelters gains first; gains stack on taxable ordinary income.)
- **Total federal regular tax** = ordinary tax + CG tax.
- **NIIT** (`calculateNetInvestmentIncomeTax`): `3.8% × min(capitalGains, max(0, ordinaryIncome + capitalGains − threshold))` with thresholds **200,000 single / 250,000 MFJ**, **not indexed**. Net investment income = the year's realized gains; MAGI = ordinary income before the deduction + gains. Added to `federalTax` in `USConfig.calculateYearlyTaxes`.
- **State tax** (flat): `max(0, ordinaryIncome − taxableBenefitIncome + capitalGains − standardDeduction × factor) × stateTaxRate` — i.e. ordinary income **excluding taxable Social Security**, plus gains, less the indexed federal deduction. Returned as `regionalTax`.
- `taxableIncome` (for means testing) = `ordinaryIncome + capitalGains`.
- **Social Security taxation** (`calculateTaxableSocialSecurity(annualSS, otherIncome, status)`): `provisional = otherIncome + 0.5 × annualSS`.
  - `provisional <= base` → 0. Base/upper thresholds (frozen, **not indexed**): single 25,000 / 34,000; MFJ 32,000 / 44,000.
  - `base < provisional <= upper` → `min(0.5 × (provisional − base), 0.5 × annualSS)`.
  - above `upper` → `min(0.85 × (provisional − upper) + min(0.5 × (upper − base), 0.5 × annualSS), 0.85 × annualSS)`.
  - Applied to the **combined** pool `governmentBenefitIncome (profile SS) + social_security stream income`; `otherIncome` = traditional withdrawal + pension + other taxable streams + capital gains.
- **Government benefit taxable rate (estimate)** for the bracket-fill step: 0.85.
- **RMDs**: start age 73 if born before 1960, **75 if born 1960 or later** (SECURE 2.0); only `traditional_401k` / `traditional_ira`; `RMD = balance / divisor` from the IRS Uniform Lifetime Table (full table 73→26.5 … 120→2.0; printed in code below; ages >120 use 2.0; divisor 0 below 73). RMD start age when `birthYear` is omitted = 73.
- **Penalties**: 10% before 59.5 on traditional accounts (see 3.4).
- **Contribution-limit checks** (warnings only, US only): 2027 IRS limits indexed from 2027 by inflation:
  - 401(k) elective deferrals **25,500**; catch-up 50+ **8,500**; ages 60–63 **11,750** (replaces the 50+ one);
  - §415(c) total additions **75,000** (+ the deferral catch-up on top);
  - IRA **7,500**; IRA catch-up 50+ **1,100**;
  - HSA **4,500** self / **9,000** family; HSA catch-up 55+ **1,000** (not indexed).
  - Checked per working year, per limit kind and per owner group (`self`, `spouse`, or `family` for HSAs where any account has family coverage and both spouses hold HSAs): `nominal = Σ contributions (+ employer for annualAdditions)` over the group's accounts; `nominalLimit = limitAtAge(kind, row.wholeAge, coverage) × (1+infl)^(row.year − 2027) + (HSA ? catchUp(age) × people : 0)`; flagged when `nominal > nominalLimit + $1`; first offending year only; message in today's dollars ("... exceed the $X IRS limit from age N, in today's dollars"); catch-up ages use the row's (plan's) age for both people. `limitAtAge` uses whole-year ages. Not checked: IRA income limits, Roth-only catch-up for high earners, HSA ending at Medicare. Skipped entirely for Canada.

### 3.7 Canada tax

- **2027 federal brackets**: 0–60,044 **14%**; 60,044–120,088 20.5%; 120,088–186,157 26%; 186,157–265,203 29%; 265,203+ 33%.
- **Federal basic personal amount** 16,879 (maximum; phase-down ignored) applied as a **non-refundable credit** at the lowest bracket rate: `tax = max(0, progressive(taxable) − BPA × 0.14)`; BPA × `indexFactor`.
- **Provincial brackets** for all 13 jurisdictions (full tables in `canada/constants.ts`, reprinted in §7 appendix table below); each province has its own basic personal amount, applied the same credit way at that province's lowest rate; `PROVINCIAL_INDEXATION` is `'cpi'` for every province today (so brackets/BPA scale with `indexFactor`), `PROVINCIAL_FIXED_THRESHOLDS = { ON: [150000, 220000] }` are held fixed (indexed thresholds capped top-down so they never pass a fixed one; brackets squeezed to zero are dropped).
- **Ontario surtax**: `0.20 × max(0, basicONtax − 5,940×factor) + 0.36 × max(0, basicONtax − 7,603×factor)` added to provincial tax (thresholds indexed). Ontario Health Premium not modeled.
- **Quebec abatement**: federal tax × `(1 − 0.165)` when `region === 'QC'`.
- **Capital gains inclusion**: `taxableCG = max(0, gains) × 0.50` (flat 50%); added to ordinary income and taxed through the same progressive brackets (provincial too).
- **Income splitting ("taxed as a couple")**: `returns = 2`; `taxableIncome_perReturn = (ordinary + taxableCG) / returns`; federal and provincial tax computed on that and **multiplied by 2**; the reported `taxableIncome` is the household total. The bracket-fill target doubles, and the OAS clawback tests half the means-test income.
- **Government benefits**: CPP/OAS 100% taxable; a `social_security` income stream (US SS received in Canada) is included at **85%** (treaty). `otherOrdinaryIncome` ignored.
- **RRIF minimums** (`calculateRRIFMinimum(age, balance, type)`):
  - applies to `isRRIFAccount`: `rrif, rrsp, employer_rrsp, fhsa, lif, lira`;
  - `rrif`/`lif` (`isConvertedFund`) owe a minimum at any age; others only from `RRIF_FIRST_MINIMUM_AGE = 72` (conversion at `RRIF_START_AGE = 71`, no minimum in the conversion year);
  - percentage keyed by **age on January 1** = `age − 1`: below 71 → `1 / (90 − ageOnJan1)` (0 if ≥ 90); 71–95 from the CRA table (71: 5.28%, 72: 5.40%, 73: 5.53%, 74: 5.67%, 75: 5.82%, 76: 5.98%, 77: 6.17%, 78: 6.36%, 79: 6.58%, 80: 6.82%, 81: 7.08%, 82: 7.38%, 83: 7.71%, 84: 8.08%, 85: 8.51%, 86: 8.99%, 87: 9.55%, 88: 10.21%, 89: 10.99%, 90: 11.92%, 91: 13.06%, 92: 14.49%, 93: 16.34%, 94: 18.79%, 95: 20.00%); 95+ → 20%; minimum = `balance × percentage`. LIF **maximums** not modeled.
  - `getRMDStartAge` for Canada = 72 regardless of birth year.
- **CPP** (`calculateCPPAdjustment`): base = `profile.socialSecurityBenefit` (annual, stored at 65) → monthly `/12`; start age clamped 60–70 (missing → 65); `monthsFrom65 = (startAge − 65) × 12`; early: `× (1 + monthsFrom65 × 0.006)`; late: `× (1 + monthsFrom65 × 0.007)`; paid from `startAge` if `socialSecurityBenefit > 0`. `CPP_MAX_MONTHLY = 1,507.65` (65, Jan 2026).
- **OAS** (`calculateOASAdjustment`): base monthly = `secondaryBenefitAmount/12` if defined else `OAS_MAX_MONTHLY = 765.55` (explicit 0 → no OAS); start age clamped 65–70 (missing 65); deferral `× (1 + (startAge−65)×12 × 0.006)`; **from age 75** `× 1.10` (applies to the deferred pension, so the two multiply).
- **OAS clawback** (`calculateOASClawback(netIncome, oasAmount, thresholdIndex)`): all in **today's dollars**; `threshold = 97,801 × thresholdIndex` (2027 figure indexed to today's year); `clawback = min(max(0, netIncome − threshold) × 0.15, oasAmount)`. `netIncome` = prior simulated year's taxable income (deflated to today's dollars, clawback added back), halved if `incomeSplitting`; first retirement year uses `targetSpending / inflationMultiplier` at retirement. Net OAS paid = gross − clawback; benefits reported even when fully clawed back (`annualAmount` 0, `grossAnnualAmount`, `clawback`).
- **No early-withdrawal penalty**; withholding tax not modeled.

### 3.8 Couples (light model)

- `isCouplePlan(profile, country)` = US `filingStatus === 'married_filing_jointly'` or CA `incomeSplitting === true`.
- `isSpouseAccount(account, couple)` = `couple && account.spouse`.
- Effects: US contribution-limit grouping (self vs spouse; family HSA shares one limit; catch-ups use plan age); account form wording + `spouse` tag in list/print; per-account salary (`Account.salary`) used for its contribution and employer math; `contributionEndAge` stops that account's contributions (timeline milestone "Spouse stops contributing" when every account ending then is a spouse's; account list shows "Stopped at N"); CA `incomeSplitting` halves the taxable income per return (tax ×2), doubles the bracket-fill target, halves the clawback means test.
- Not modeled: a spouse's own age (their RMD/RRIF, penalty, catch-up timing all use the plan's age), gap years, survivor/first-death changes, spousal SS/CPP survivor benefits, joint accounts, pension income splitting rules (only the even-split assumption), spousal amount credit.

### 3.9 Return scenarios (`utils/returnScenarios.ts`)

- Three view-only scenarios applied in `App`: `shown = applyReturnScenario(withEmployerSubAccounts(accountsWithAges), assumptions, shownScenario)`.
- `returnAdjustment`: conservative `−|conservativeReturnSpread ?? 0.02|`, optimistic `+|optimisticReturnSpread ?? 0.02|`, expected 0.
- `applyReturnScenario` shifts every `account.returnRate` and `assumptions.retirementReturnRate` by the adjustment, each floored at **−0.99**; tags `assumptions.appliedReturnScenario = { scenario, adjustment }`.
- Inputs panel and saved plans keep the plan as entered; results/charts/tables/print/exports use `shown`. `describeAdjustment` → "Returns as entered" / "Every return 2 points lower/higher".

### 3.10 Required portfolio (`utils/requiredPortfolio.ts`)

- Returns `null` unless `spendingMode === 'amount'` and there is ≥ 1 account.
- `need = Σ_{age = retireAge..lifeExpectancy} spendingAtAge(assumptions, age, planRetirementAge) × (1+infl)^(age − currentAge)` (steps dated ≤ retirement age ignored).
- Base mix: the projected `finalBalances` (scaled); if `totalAtRetirement === 0`, the total is split **equally** across accounts (taxable ones taken as all basis).
- `lasts(scale)` = `calculateWithdrawals(... scaledAccumulation ...).portfolioDepletionAge === null` (no year short by more than $1).
- Returns 0 if `lasts(0)` (income alone covers spending). Gives up (`null`) when `scale × baseTotal` exceeds `MAX_NEED_MULTIPLE (100) × need / min(1, max((1+retirementReturnRate)^years, 1e-6))` (doubling search from scale 1).
- Bisection until `(high−low) × baseTotal ≤ max(0.0005 × high × baseTotal, $1)`; answer = `high × baseTotal` (nominal $ at retirement).
- Summary shows: "Needed for your spending: $X ($Y today) · $Z surplus/short / on target" — "on target" when `|surplus| ≤ 0.5%` of the projected portfolio.

### 3.11 "How long does it last" / depletion logic

- `portfolioDepletionAge` = first retirement age whose `spendingShortfall` exceeds `SHORTFALL_TOLERANCE = $1` (an empty portfolio with spending still covered by income has **not** run out; `accountDepletionAges` tracks empty accounts separately). `null` = lasts past life expectancy.
- Key figure "Portfolio lasts": `Age N` (red if `N < lifeExpectancy`, amber if `N == lifeExpectancy` — "Runs out in the final year", else "Past {lifeExpectancy}"); notes "Runs out N years early" / "Lasts past {lifeExpectancy}".
- Timeline shows a "Money runs out" marker and truncates the retirement bar when depletion is early; a red callout says "Your portfolio runs out early".
- `hasInvalidAges` (`lifeExpectancy <= retireAge`) shows a warning callout "Check your ages".

### 3.12 Spending modes (`utils/spending.ts`)

- `withdrawalRate`: `targetSpending` year 1 = `portfolioAtRetirement × SWR`, pre-tax, then inflated each year; withdrawals are **not** grossed up for tax.
- `amount`: `annualSpending` (today's $, after tax) from retirement, replaced by each `SpendingStep` with `fromAge > retirementAge` (latest reached wins), inflated; withdrawals cover spending **plus** the year's total tax (settled iteratively, §3.3 step 8); `spendingShortfall` records any unmet need.
- Helpers: `sortedSpendingSteps` (drops non-finite/negative, last of duplicates wins, sorted), `activeSpendingSteps` (drops `fromAge <= retirementAge`), `spendingAtAge(assumptions, age, retirementAge?)`, `orderSpendingSteps` (stable sort for the form), `spendingStepErrors` ("Must be after you retire at N…", "Another change starts at N…"), `nextSpendingStep`.

### 3.13 Income streams & benefits integration

- Streams count toward spending (they reduce withdrawals: `remainingNeed = max(0, target − benefits − streams)`), are taxed by bucket, and are shown separately in every chart/table/export.
- Stream timing: `age >= startAge && (endAge === undefined || age <= endAge)` (an `endAge` of 0 pays only at age 0).
- Government benefits (CA CPP/OAS) are added to gross income and taxed; US profile SS fields exist as a fallback path only.

### 3.14 Nominal vs real dollars

- Everything the engine outputs is **nominal**. `inflationFactor(yearsFromNow, rate) = (1+rate)^max(0, yearsFromNow)`, `presentValue(nominal, yearsFromNow, rate) = nominal / inflationFactor` (`utils/export/realDollars.ts`) — the single conversion point, used by `SummaryCards` and exports.
- Summary deflates: portfolio at retirement, monthly/annual spending, and each year's tax/penalty to today's dollars **per year** then sums ("Taxes in retirement" real figure; lifetime effective rate = `lifetimeTaxesPaid / Σ grossIncome`).
- Exports keep nominal as primary columns and add `(Real)` columns for headline figures plus an `Inflation Factor` column; CSV metadata explains `Real = Nominal ÷ Inflation Factor`.

### 3.15 Floating-point / iteration limits

- Amount-mode tax gross-up: max 40 passes, tolerance $0.50.
- Required-potfolio search: relative precision 0.05% or $1, cap 100× lifetime spending.
- Contribution-limit warning slack $1; depletion tolerance $1.
- Return scenario floor −99%; import rejects returns < −0.99 or > 1.

---

## 4. Outputs & analytics

### 4.1 Charts (Recharts; all take `animate`, currency axes via `niceTicks`/`formatAxisCurrency`, glass tooltips)

1. **ChartAccumulation** — "Account growth": stacked area chart, x = age, y = balance, one series per account ordered by tax treatment (pretax → roth → taxable → hsa), coloured by treatment, `fillOpacity 0.22`, legend lists account names in stacking order, tooltip shows each account + Total.
2. **ChartDrawdown** — "Portfolio drawdown": same stacked area over retirement ages using `remainingBalances`; tooltip adds "Total portfolio" and "Annual withdrawal".
3. **ChartIncome** — "Annual retirement income": composed chart; stacked bars = withdrawals, CPP/OAS (CA), Social Security stream(s), Pension (fully_taxable), Other income, Tax-free income; lines = after-tax income (solid, 3px) and taxes paid (dashed). Tooltip: withdrawals, bands, gross income, taxes (−, with penalty note), after-tax income. Canada draws SS streams in the locked colour; CPP/OAS band only for CA.
4. **ChartTax** — "Tax burden over time": stacked bars federal + state/provincial tax, line = effective rate on a right-hand % axis whose scale is `max(20, max rate)` rounded with `niceTicks`; tooltip shows federal, regional, penalties (if any), total tax and effective rate.
5. **ChartComposition** — "Portfolio composition at retirement": two donut charts (inner 60 / outer 90, padding 2°), labels only for slices ≥ 5%: "By account type" (country groupings present) and "By account" (accounts with balance > 0, coloured by their group), each with a small table beneath (name, amount, share %).

Chart styling (`chartTheme.ts`): CSS-variable colours so charts follow the theme; fixed heights 320 / 208; `AXIS_PROPS`, `LEGEND_PROPS` (circle swatches 8px), `LINE_CURSOR`, `BAR_CURSOR`, `TOOLTIP_CLASS`; every currency axis gets explicit `domain` + `ticks` from `niceTicks`.

### 4.2 Tables on screen (`DataTableAccumulation`, `DataTableWithdrawal`)

Both are collapsible ("Year-by-year data" with a chevron; a **Download CSV** button appears in the header once expanded),
have a small segmented control for views, booktabs styling (heavy rules top/bottom, sticky Age column, hover wash),
and a **legend of tax treatments** in country wording.

**Accumulation views** (3):
- *Summary*: Age, Year, Total balance, Contributions, Investment growth (signed, green/red; "–" on the last row). Caption: contributions and growth are for the year starting at each age.
- *Balances by account*: Age + one column per account (header coloured by treatment) + Total.
- *Contributions*: Age + per-account contribution with `+employer` appended in green and header `(+employer)` when any employer money exists + Total; **Lifetime total** footer row.

**Withdrawal views** (5):
- *Income and spending*: Age, Target spending (or "Spending (after tax)" in amount mode), Withdrawals, Income streams & benefits, Gross income, Total taxes, After-tax income; lifetime footer (all but spending).
- *Withdrawals by account*: Age, RMD (or "RRIF minimum"), per-account withdrawals, Total.
- *Remaining balances*: Age, per-account remaining balance, Total.
- *Tax details*: Age, Gross income, Federal tax, State/Provincial tax, **Penalties** (clickable when there are penalty details, expanding a per-account breakdown row), Total tax, Effective rate; lifetime footer (incl. lifetime effective rate).
- *Income streams*: Age, one column per stream (coloured by treatment, "–" when not paying), CPP/OAS or "Government benefits" column when any, Total; lifetime footer. Empty-state message when no streams/benefits.

### 4.3 Key figures (`SummaryCards`) — each clickable with a glass lens behind the selected cell

Headline: **Portfolio at retirement, age N** (or "Portfolio today" when already retired) — full digits, plus real-dollar
line ("$X in today's dollars") when it differs, a needed/surplus line in amount mode, a proportional colour bar of
account groups, a legend with amounts and % shares, and a "How this is calculated / Hide calculation" collapse
(formula + per-group breakdown + real-dollar note + needed explanation).

Tiles (4, or 5 when any penalty exists; compact currency `formatCompactCurrency`, exact value on hover/sr-only):
1. **Monthly spending** — note "Pre-tax/After tax, ≈ $X today"; formula in rate mode `Spending = $portfolio × SWR ÷ 12 … pre-tax`, in amount mode `$annual ÷ 12 … after tax`; details explain inflation, income-stream offset, first-year withdrawal/tax split.
2. **Annual spending** — formula `portfolio × SWR` or `$spending today × (1+infl)^years`, details incl. spending steps listed ("$X from age N").
3. **Portfolio lasts** — `Age N` / `Past {lifeExpectancy}`, colour-coded; formula "Simulated year by year: first age the portfolio can't cover that year's spending (short by more than $1)"; details give retirement-year count, early/at-end/final balance.
4. **Taxes in retirement** — `lifetimeTaxesPaid` compact, `text-tax`; note real dollars; formula "Federal + state/provincial taxes + early withdrawal penalties, summed over every retirement year"; details list federal, regional, penalties, effective rate, real values, and US standard deduction line.
5. **Early withdrawal penalties** (only when > 0) — note "In 1 year" / "Avg $X a year in the N years with a penalty"; red; details list total, years, average and a nudge that delaying retirement or drawing penalty-free accounts first would reduce them.

**RetirementTimeline**: a horizontal line from Today (age) → Retire → Plan ends (life expectancy), with saving/retired
spans ("N years saving", "N years retired"), milestones **above** the line (income stream start ages, CPP, OAS,
RMDs begin / RRIF minimums begin when any traditional account exists, "Spouse stops contributing" / "Contributions
end" per `contributionEndAge`), a "Money runs out" alert marker, labels stacked into rows to avoid overlap,
same-age milestones merged ("Social Security and RMDs"), and an accessible `<ol>` alternative.

**Callouts**: warm "Check your ages"; bad "Your portfolio runs out early" with suggestions (spend less / lower the
withdrawal rate / save more / retire later); "Over the IRS limit" list under accounts (US only) with a couples hint.

### 4.4 Methodology tab (`MethodologyPanel`) — content

In-page reference (not a static doc; numbers pulled from constants), max 68ch, sections:
1. "How this calculator works" — country label; the two phases with the resolved ages (and "already retired" wording).
2. "Your current assumptions" — Economic (inflation, SWR **or** spending amount + active steps, retirement return, applied return scenario) and Tax & personal (filing status/state tax/standard deduction, or province + federal/provincial basic personal amounts).
3. "Accumulation phase formulas" — annual balance growth, employer contributions (salary-based formula and legacy match; Roth 401(k) separate pre-tax balance), contribution growth, US contribution limits, Couples.
4. "Tax-aware withdrawal order" — the numbered steps (different lists for US 7 steps / Canada 6 steps, with actual ages and fill targets), plus "Retirement spending" (both modes, formulas, run-out rule, portfolio-needed explanation).
5. "Tax calculations (United States/Canada)" — federal income tax formulas, NIIT, capital gains, state/provincial tax.
6. Tax bracket table (federal for the filing status, or Canadian federal), Canadian provincial bracket table, US long-term capital gains table.
7. RMD / RRIF table (formula + every 4th (CA) / 5th (US) row of the table printed).
8. Government benefits (CPP/OAS bullet facts) or (US) Income streams bullets.
9. "Important notes & limitations" — ruled warning section with four groups (Tax rules / Accounts and withdrawals / Returns, spending and income / Couples) + disclaimer.

### 4.5 JSON save / load (`utils/export/scenario.ts`)

- File: `{ app: 'retirement-planner', schemaVersion: 5, exportedAt (ISO), country, profile, accounts, incomeStreams, assumptions }`, pretty-printed (2 spaces), filename `retirement-plan-YYYY-MM-DD.json`.
- Schema history: v2 added salary, percent-of-pay, salary-based employer formula, HSA coverage, fixed income streams; v3 spending mode/amount/steps + return spreads; v4 Roth employer contributions; v5 per-account salary, contribution end age, spouse flag, Canada income splitting. Older files load; files newer than 5 are rejected with a readable message.
- Size cap `MAX_SCENARIO_BYTES = 1 MB` checked before reading (`checkScenarioFileSize`).
- **Validation** (every field, with readable errors; unknown fields dropped): app id; integer schemaVersion 1..5; country US|CA; arrays; ages integers within ranges (`currentAge`/`retirementAge` 18–100, `lifeExpectancy` 18–120 and ≥ max(current, retirement)); region must exist for the country (missing/empty → country default); amounts 0..1e12; rates: returns/growth −0.99..1, shares 0..1, `inflationRate` > −1 and ≤ 1, employer match rate 0..5; unique non-reserved ids (see 2.3); account `type` valid for the country; enum oneOf checks for `filingStatus`, `contributionMode`, `hsaCoverage`, `taxTreatment`, `spendingMode`; spending steps: `fromAge` 18–120, no duplicate ages; `employer.matchTiers` a list; booleans; `withdrawalRules.startAge` 0–120; strings.
- Import flow: confirm modal previews country (flags "(switching)" if different), account count, stream count, ages `current → retirement → lifeExpectancy`, saved date; then all five keys written with `writeStorageEntries` + `window.location.reload()`. Errors shown in a modal ("Your current plan hasn't changed.").
- A plan saved in one country can be loaded in the other (the modal flags the switch).

### 4.6 CSV export (`export/csv.ts`, `CsvDownloadButton`)

- One button per data-table view exporting the **active** view; filename `retirement-planner-<tableId>-<YYYY-MM-DD>.csv`.
- Table ids: `accumulation-summary`, `accumulation-balances`, `accumulation-contributions`, `retirement-income`, `retirement-withdrawals`, `retirement-balances`, `retirement-taxes`, `retirement-income-streams` (+ `accounts`, `income-streams` used only by the print report).
- Serialization: UTF-8 **BOM**, **CRLF**, RFC 4180 quoting, header row first, footer row if any, then a blank line, then a `#`-prefixed metadata block: export title, table title, generated date, country, currency, dollars note, real-dollars note, inflation factor formula, inflation rate, spending (amount + active steps) or SWR, retirement return rate, return scenario note (if applied), current/retirement/life-expectancy ages, indexing note, disclaimer.
- Numbers: currency to **2 decimals**, other numerics to 10 decimals, no grouping, never scientific; `-0` normalized to `0`; empty cells are empty strings (print renders "–").
- Formula neutralization: text starting with `= + - @`, tab or CR gets a leading apostrophe unless it is a plain number/percentage.
- Columns per table: accumulation summary (Age, Year, Total Balance, Total Balance (Real), Total Contributions, Total Contributions (Real), Investment Growth, Inflation Factor); accumulation balances (Age, Year, each account, Total, Inflation Factor); accumulation contributions (Age, Year, each account, `<id>:employer` column when any employer money, Total, Inflation Factor, **footer Lifetime Total**); retirement income (Age, Year, spending label + Real, Withdrawals, Income Streams & Benefits, Gross Income, Total Taxes, After-Tax Income + Real, Spending Shortfall, Inflation Factor, lifetime footer); retirement withdrawals (Age, Year, RMD/RRIF Minimum, each account, Total, Early Withdrawal Penalties, Inflation Factor); retirement balances (Age, Year, each account, Total, Total (Real), Inflation Factor); retirement taxes (Age, Year, Gross Income, Federal Tax, State/Provincial Tax, Penalties, Total Tax, Total Tax (Real), Effective Rate, Inflation Factor, lifetime footer incl. lifetime effective rate); retirement income streams (Age, Year, each stream, CPP/OAS when any, Total, Inflation Factor, lifetime footer).
- Country wording from shared helpers: `minimumWithdrawalLabel` (RMD / RRIF minimum), `governmentBenefitsLabel` (Government benefits / CPP/OAS), `INCOME_STREAMS_AND_BENEFITS_LABEL`, `taxTreatmentLegend` (US: Pre-tax/Roth/Taxable/HSA; CA: Registered/TFSA/Non-registered/HSA; withdrawal variants "Pre-tax (RMD required)", "Registered (RRIF minimum)", "Roth (tax-free)", "TFSA (tax-free)", "Taxable (capital gains)", "Non-registered (capital gains)").

### 4.7 Print / PDF report (`PrintReport.tsx`)

- Triggered from Export menu: sets `printGeneratedAt`, mounts the report, waits **400 ms** (Recharts measure/draw), calls `window.print()`, unmounts. Fixed 720px width (7.5in @96dpi) off-screen so Recharts can size; charts passed `animate={false}`; always light palette (`.print-report` re-declares light tokens); interactive app wrapped in `.no-print`.
- Sections: **Cover** (title, generated date · country · currency, boxed note on nominal dollars / 2027 indexing / frozen SS thresholds / estimate disclaimer); **Plan inputs** (Profile fields: current age, retirement age, life expectancy, province + "Taxed as" or state tax rate + filing status; Assumptions: inflation, spending or SWR, retirement return, return-scenario note; Investment Accounts table; Income Streams table when any); **Summary** (SummaryCards + composition donuts); **Accumulation phase** (growth chart + accumulation summary table); **Retirement phase** (drawdown chart, income chart, income & spending table); **Taxes** (tax chart + tax details table); **Methodology** (full panel).
- `buildAccountsTable`: account name, type (with `Generated: <parent>'s employer money, pre-tax` for sub-accounts, plus ", spouse's"), current balance, contribution this year (as the projection computes it), contribution % of pay (when in percent mode and a salary exists), employer this year, Own Salary column only when any account sets one, contribution growth (blank in percent mode), Contributions End At Age column only when any account sets one, return rate, withdrawal start age.
- `buildIncomeStreamsTable`: stream, monthly, annual, start age, end age, tax treatment label, "Rises With Inflation" ("Yes" / "No (fixed payment)").

### 4.8 Formatting helpers (`utils/format.ts`, `export/format.ts`, `NumberInput`)

- `formatCurrency(value, currency)` — whole dollars, `Intl` with `en-CA` for CAD / `en-US` for USD.
- `formatCompactCurrency` — `$950`, `$14.5k`, `$173.4k`, `$1.44M`, `$1.20B`, `$1.25T`, `$1,250T`; rounds up across units (999,960 → "$1.00M"); "–" for non-finite.
- `formatAxisCurrency` — `$0`, `$150k`, `$2M`, one decimal max.
- `niceTicks(max, count=4, minStep=1)` — step 1/2/2.5/5 × 10ⁿ, explicit domain + ticks.
- `formatCell` (print): currency 0 decimals, percent 1 decimal, factor 3 decimals, "–" for empty.
- `parseNumberInput` — strips spaces, `,`, `$`, `%`, `_`, typographic minus; accepts `k`/`m`/`b` suffixes (any case); anything else → null.
- Print/CSV number agreement: `csvFilename`, `scenarioFilename`.

### 4.9 Empty / edge states shown to the user

- No accounts: "Add your first account" panel, tabs hidden, `PrintReport` not mounted.
- No income streams: hint text per country.
- No streams/benefits in withdrawal table: centred message.
- Invalid ages: warning callout. Early depletion: red callout.
- Storage refused: modal "Couldn't save your plan" with the message "Your browser wouldn't save your plan…".
- Import errors: "Couldn't load that file" modal with the validation message.
- `yearlyWithdrawals` empty (e.g. life expectancy ≤ retirement age): data tables return `null`.

---

## 5. UI/UX features & use cases

- **Single-page layout**: left inputs glass panel (`22rem`, `24rem` at `xl`) + right results (`lg:grid-cols-[22rem_minmax(0,1fr)]`), max width `max-w-7xl`.
- **Toolbar**: sticky glass bar; brand; results tab strip with sliding glass lens (`SegmentedControl` + `lens.ts`, Web Animations API, per-edge easing, positions by transform/width); country selector pill "United States (USD) / Canada (CAD)"; Export menu (dropdown on desktop, inline list in mobile menu); Reset icon; Theme menu (dropdown with System/Light/Dark + check mark; inline segmented control on mobile). Mobile: hamburger menu; tabs scroll sideways with a fade mask and fold away on scroll-down (`useToolbarCollapse`, threshold 8px, top zone 64px, only below `lg`), re-open on scroll-up/tap on the bar/focus; header min-height reserved to avoid scroll anchoring loops.
- **Accordion inputs** (`SidebarSection` + `Collapse`): one section open at a time (default: Investment accounts); animated height easing, `inert` when closed, children unmounted after close; header summary readouts.
- **Forms**: `ProfileForm` (ages, province or state tax + filing status, "Taxed as" CA select with a hint explaining the even split; Earnings: Salary + Raise; Canada CPP annual benefit at 65 + start age + hint "2026 maximum"; OAS annual benefit at 65 + start age + hint "full OAS needs 40 years"), `AccountForm` (name, type, Whose account for couples, balance, cost basis for taxable, HSA coverage for US HSA, contribution with `$ per year` / `% of pay` unit select, own salary/raise collapse, limit hint, contribution growth, expected return, employer section — salary-based formula editor or legacy match, Roth employer money select for Roth 401(k) — Withdrawals start age with default/max hints and penalty warning, "Advanced" collapse with "Stop contributing at age" and `onClear`), `IncomeStreamForm` (name, monthly amount, start age, optional last age, cost-of-living select, tax treatment select with per-country description), `AssumptionsForm` (inflation, retirement return, return-scenario spreads, spending mode select, amount/steps editor or SWR with collapse, hints).
- **NumberInput**: grouped thousands at rest ("150,000"), raw digits while focused, k/m/b suffixes, blank → default (or `onClear` for optional fields), invalid text keeps the previous value, commits on blur/Enter (not per keystroke), percentage display (`isPercentage`, `decimals`), focus selects all, `invalid` red outline + `aria-invalid`, `ariaLabel` support.
- **Key-figure interactivity**: click/tap a tile to open its derivation under the table (glass lens slides behind the selected cell, four edges animated, snapping when opening from closed, no overshoot at table edges); hero "How this is calculated" toggle; both use `useTap`.
- **Collapse / Modal / Menu motion**: everything eases and stays mounted until its exit finishes (`useRetained` for dialog content); `Modal` focuses its first action, traps Tab, closes on Escape/scrim click, restores focus; popovers flip `visibility` after fade; `prefers-reduced-motion` shortens transitions to ~0; `prefers-reduced-transparency` swaps glass for an opaque fill; dialogs rendered at root (never inside `.glass`).
- **Tooltips**: info icon (`Tooltip`) with a portalled glass bubble (hover for mouse, tap/click toggle, Escape/outside closes, fixed positioning clamped 8px inside the viewport, flips below when no room above, `pointer-events-none`).
- **Results tab transition**: `SettlingState` (live value outside React state; settled value after `LENS_REST_MS = 340 ms` or 0 with reduced motion); old tab dims to 35% while pending; new tab rises/fades in (`TabPanelFrame`, `.tab-panel`); `App` memoizes tab content so a tap doesn't re-render charts mid-slide; the return-scenario strip updates live text ("2 points lower") and results settle the same way.
- **Touch handling**: `useTap` (pointerup activation if < 10px movement, ignores the synthesized click for 800 ms), `touch-action: manipulation`, hover styles only under `(hover: hover)`.
- **Theme**: `system` (default, follows `prefers-color-scheme` live), `light`, `dark`; applied pre-paint by an inline `index.html` script that mirrors `readPreference`; legacy `darkMode` boolean migrated; `theme-color` meta updated to the theme's `--paper`; `.dark` class on `<html>`.
- **Persistence**: each of accounts/profile/assumptions/incomeStreams in `useLocalStorage` (parse/stringify, warns on failure, `reset` removes the key); storage write failures reported once per failing streak (dialog); `useReloadOnStorageChange` reloads a tab when another tab changes a plan key or clears storage.
- **Country switch**: `CountrySelector` → confirm modal ("Switch to Canada? … resets your accounts, profile, and income streams to Canadian defaults. Your economic assumptions are kept. It can't be undone.") → writes country + default plan keys (assumptions kept) and reloads. Country is fixed for the page's life.
- **Reset**: confirm modal ("Reset all data? … clears your saved accounts, profile, income streams, and assumptions") → writes current country's default plan + default assumptions and reloads. Country and theme are kept.
- **Legacy migration**: US profile with `socialSecurityBenefit > 0` is converted once into a `social_security` income stream (unless one exists) and the legacy fields cleared; profiles missing `country`/`region` get the context country and its default region.
- **Empty state / hints**: descriptive placeholders ("Company 401(k)", "Spouse's 401(k)", "Group RRSP at work", "Spouse's RRSP", "Spouse's CPP"), field hints, tooltips on almost every assumption, limit hints per account type in US.
- **Accessibility**: semantic `role="tablist"`/`tab`/`tabpanel`, `aria-selected`, `aria-expanded`, `aria-controls`, `aria-invalid`, `aria-label` on icon buttons, `aria-live="polite"` scenario text, `role="alert"` callouts, `sr-only` alternatives (timeline list, full values in tiles, contribution breakdown), visible focus styles (`.key-figure:focus-visible`), keyboard arrow-key navigation on segmented controls, focus-visible ring, `inert` on closed collapses/modals, no horizontal page scroll (tables scroll inside), `lang="en"`.
- **Responsive**: grid stacks to one column below `lg`; controls collapse into a mobile menu below `md`; tables scroll horizontally with sticky age column; charts are fluid width; toolbar tab strip scrolls.
- **Visual design system** (`index.css`): Inter only; theme tokens (CSS vars) rather than `dark:` variants; two materials (paper results, liquid-glass instruments: 22px blur `.glass`, `.glass-strong`); type scale `type-label/caption/ui/sm/body/heading/title/display/figure/brand`; radii 20/16/14/12/8; booktabs tables; ruled callouts (2px left rule, no fill); `.key-figures` ≈ 4.5:1 contrast thresholds; no filled boxes except formula wells.
- **Printing**: `.no-print` hides the app; print CSS sets page size/margins and `print-color-adjust: exact`; print report uses fixed gray palette.
- **PWA/offline**: manifest (`display: standalone`, name "Retirement Planner", short "Retirement", theme `#efeeea`, 4 icons incl. maskable, relative URLs), icons generated by `scripts/icons.mjs` (needs Playwright Chromium), service worker registered in production only — network-first for navigations, stale-while-revalidate for other files, page posts loaded URLs to cache the first visit, prunes stale `assets/` files, `CACHE = 'retirement-planner-v1'`.
- **Export menu items**: "Save plan (.json) — Download everything you have entered", "Load plan (.json) — Replace the current plan from a file", "Print / Save as PDF — Full report with charts and tables".
- **Dev/ops**: `npm run dev|build|lint|preview|test`; Vite `BASE_PATH` for GitHub Pages; `Dockerfile` + `docker-compose.yml` (nginx on port 80); CI workflow + Pages deploy workflow.

---

## 6. Explicit limitations / assumptions (stated in README, CLAUDE.md, Methodology)

**Modelling assumptions**
- Investment returns applied annually; contributions made at year-end.
- Returns are constant every year; after retirement **every** account earns the single "Return in retirement".
- RMDs follow the IRS Uniform Lifetime Table; RRIF minimums follow the CRA table.
- Income streams and government benefits rise with inflation, except streams marked as fixed payments.
- Tax brackets, deductions, basic personal amounts, the bracket-fill target and US contribution limits are **2027** values indexed from 2027 to each year at the assumed inflation rate (not actual CPI; IRS rounding ignored). Provinces index too, with Ontario's $150k/$220k thresholds fixed; MB and PE do not index by law but are modeled as indexed; BC's 2027–2030 pause and Alberta's 2% cap are not modeled.
- US Social Security taxation thresholds and NIIT thresholds are **frozen by law** and not indexed.
- CPP/OAS are 100% taxable; US SS uses the provisional-income phase-in (0–85%); the bracket-fill step estimates at the flat 85% maximum.
- With spending as a % of the portfolio the amount is **pre-tax** (taxes come out of it); with an amount it is **after tax** (withdrawals cover the tax).
- RMD/RRIF withdrawals in excess of spending are counted as income, not reinvested.
- The portfolio runs out in the first year it falls short by more than **$1**.
- Birth year is estimated from age, so the RMD start age (73/75) can be off by a year.
- All rates (returns, growth, spreads, SWR, state tax, match rates, percents of pay) are stored as decimals; the UI displays and edits them as percentages with one decimal (match rates with zero decimals).

**US limitations**
- Only the regular standard deduction: no 65+ additional deduction, no OBBBA $6,000 senior deduction (2025–2028), no IRMAA.
- Filing status single or MFJ only (no head of household).
- State tax is one flat rate on income other than Social Security; no state brackets/exemptions.
- No rule of 55 or 72(t); 10% penalty on every pre-tax withdrawal before 59½.
- Roth withdrawals tax- and penalty-free at any age (59½ and 5-year rules not modeled; contributions and earnings not tracked separately).
- HSA treated as tax-free, penalty-free qualified medical spending at any age (non-medical 20% penalty before 65 not modeled).
- Contribution checks omit IRA income limits, the Roth-only catch-up for high earners, and HSA contributions ending at Medicare; warnings only, contributions still projected as entered.
- Dollar match caps (`annualMatchCap`, `employerMatchLimit`) are not indexed.
- §415(c) check sums each person's 401(k)s as if one employer's plan.
- US SS entered at the claiming-age amount; no early/late claiming adjustment; no SS survivor or spousal benefits.

**Canada limitations**
- Only the basic personal amount credit at its maximum (high-income phase-down ignored); age amount and pension income amount credits omitted (tax for 65+ overstated).
- Quebec uses simplified brackets plus the 16.5% federal abatement; Ontario surtax modeled, Ontario Health Premium not.
- FHSA modeled as pretax (assumed transferred to RRSP, fully taxable).
- LIRA/LIF locked-in rules (no LIRA withdrawals, LIF yearly maximums) not modeled.
- No RRSP/TFSA contribution room checked.
- No early-withdrawal penalty / withholding tax.
- OAS clawback uses the **prior** year's simulated taxable income (law uses the same year); the first retirement year is estimated from that year's spending; a spouse's CPP/OAS entered as streams get no clawback.
- "Taxed as a couple" is an even-split best case, not per-person tax; real pension splitting limits (65+, RRIF/pension income only) not modeled.

**General / couples / accounts**
- Nothing is withdrawn before retirement, so RMDs/RRIF minimums due while working past that age are not taken.
- Taxable account cost basis starts at the account's Cost basis (default full balance) and grows with contributions; growth is unrealized until withdrawal; no annual tax on dividends/interest (no tax drag).
- A couple is one household on one timeline in your age: no spouse age, no gap years, no first-death/survivor handling (no filing-status change, no spending drop, no spousal/survivor benefits), pensions stop at the owner's death conceptually (not modeled), no spousal amount credit.
- The portfolio-needed search keeps the projected account mix; a different mix would need a different amount.
- Withdrawal order is a fixed rule of thumb, not an optimizer: no search over orders/amounts, no Roth conversions.
- Already-retired plans start drawing today (`effectiveRetirementAge`); ages have no cross-field validation.
- Estimates only, not financial advice; tax laws change.

**Full two-person design (`docs/household-plan.md`) is SHELVED** — documented but not built: Person tabs, owners on accounts/streams, gap years, payroll tax, per-person Canada tax, `Withdrawals begin` setting, schema v6. Review notes list what a revival would need (first-death account transfer, survivor tax brackets, gap-year bracket fill, Canadian splitting rules, shared HSA family limit, warnings, UX, simplifications).

---

## 7. Appendix — constant tables and numbers

**US 2027** (source `countries/usa/constants.ts`): TAX_DATA_YEAR 2027; brackets & deductions above; SS thresholds single 25,000/34,000, MFJ 32,000/44,000; NIIT 3.8% above 200,000/250,000; CG brackets single 0–51,050 / 51,050–563,200 / 563,200+ (0/15/20%), MFJ 0–102,100 / 102,100–633,600 / 633,600+; RMD_START_AGE 73 (75 if born ≥ 1960); IRS Uniform Lifetime Table divisors 73:26.5, 74:25.5, 75:24.6, 76:23.7, 77:22.9, 78:22.0, 79:21.1, 80:20.2, 81:19.4, 82:18.5, 83:17.7, 84:16.8, 85:16.0, 86:15.2, 87:14.4, 88:13.7, 89:12.9, 90:12.2, 91:11.5, 92:10.8, 93:10.1, 94:9.5, 95:8.9, 96:8.4, 97:7.8, 98:7.3, 99:6.8, 100:6.4, 101:6.0, 102:5.6, 103:5.2, 104:4.9, 105:4.6, 106:4.3, 107:4.1, 108:3.9, 109:3.7, 110:3.5, 111:3.4, 112:3.3, 113:3.1, 114:3.0, 115:2.9, 116:2.8, 117:2.7, 118:2.5, 119:2.3, 120:2.0 (ages > 120 → 2.0). Contribution limits 2027: 25,500 / 8,500 (50+) / 11,750 (60–63) / 75,000 (415c) / 7,500 IRA / 1,100 IRA catch-up / 4,500 HSA self / 9,000 family / 1,000 HSA catch-up 55+.

**Canada 2027** (source `countries/canada/constants.ts`): TAX_DATA_YEAR 2027; federal 14% / 20.5% / 26% / 29% / 33% at 60,044 / 120,088 / 186,157 / 265,203; federal BPA 16,879. Provincial brackets (min–max: rate; BPA):
- AB: 0–62,424 8%; –157,344 10%; –188,813 12%; –251,750 13%; –377,625 14%; + 15%. BPA 23,225.
- BC: 0–50,363 5.6%; –100,728 7.7%; –115,648 10.5%; –140,430 12.29%; –190,405 14.7%; –265,545 16.8%; + 20.5%. BPA 13,216.
- MB: 0–47,000 10.8%; –100,000 12.75%; + 17.4%. BPA 15,780.
- NB: 0–53,693 9.4%; –107,388 14%; –198,902 16%; + 19.5%. BPA 14,019.
- NL: 0–46,152 8.7%; –92,303 14.5%; –164,792 15.8%; –230,710 17.8%; –294,734 19.8%; –589,469 20.8%; –1,178,938 21.3%; + 21.8%. BPA 15,495.
- NS: 0–32,080 8.79%; –64,160 14.95%; –100,827 16.67%; –162,624 17.5%; + 21%. BPA 12,350.
- NT: 0–54,381 5.9%; –108,765 8.6%; –176,827 12.2%; + 14.05%. BPA 18,672.
- NU: 0–57,252 4%; –114,503 7%; –186,156 9%; + 11.5%. BPA 20,170.
- ON: 0–55,023 5.05%; –110,049 9.15%; –150,000 11.16%; –220,000 12.16%; + 13.16%. BPA 13,261. Surtax 20% over 5,940 and 36% over 7,603 of basic ON tax.
- PE: 0–33,928 9.5%; –65,820 13.47%; –106,890 16.6%; –142,520 17.62%; –200,000 19%; + 20%. BPA 15,000.
- QC: 0–56,055 14%; –112,105 19%; –136,410 24%; + 25.75%. BPA 19,549. Federal abatement 16.5%.
- SK: 0–55,950 10.5%; –159,856 12.5%; + 14.5%. BPA 21,411.
- YT: 0–60,044 6.4%; –120,088 9%; –186,157 10.9%; –500,000 12.8%; + 15%. BPA 16,879.
CPP: max monthly 1,507.65 at 65 (Jan 2026), start 60–70, −0.6%/mo early, +0.7%/mo late, default 65. OAS: max monthly 765.55 (Jan–Mar 2027), start 65–70, +0.6%/mo deferral, +10% from 75, clawback threshold 97,801 (2027), rate 15%, elimination reference 159,045. RRIF: conversion at 71, first minimum at 72, table 71–95 (see §3.7). Capital gains inclusion 50%.

**Default profile/assumption values** (README table + code): current age 35, retirement 65, life expectancy 90, inflation 3%, SWR 4%, retirement return 5%, CPP $18,092/yr at 65 (i.e. 1,507.65 × 12), OAS $9,187/yr (765.55 × 12), start ages 65/65; account expected return 7%, contribution growth 3%, salary raise 3%, return spreads 2 pts; US default state CA at 5% MFJ; CA default province ON.

**Tests present** (`src/tests/`): `calculations.test.ts` — tax calcs, RMDs, accumulation, withdrawal phase, income continuity, edge cases, CG edge cases, withdrawal strategy, cost-basis tracking, RMD interaction, inflation consistency, depletion, federal tax integration, Canadian calcs, ON surtax/QC abatement/LIF, SS phase-in, bracket/threshold indexing, penalties, configurable start ages, withdrawal defaults, income stream calculator, number parsing, default ages follow retirement age, spending change rules, stream withdrawal integration, salary & employer contributions, US contribution limits, NIIT, US tax coverage, fixed streams, amount mode, return scenarios, already-retired, $0 saved, needed far above projection, early access penalty-free first, running out = falling short, RMDs from accounts set to start later, tables indexed from their own year, amount at very high marginal rates, Roth 401(k) employer balance start age, stream end age 0, Roth 401(k) employer money, couples (per-account salary/end age/limits), Canada taxed as couple, OAS 10% from 75, existing RRIF/LIF minimums before 71, CPP/OAS start clamped, provincial indexation, OAS gross & clawback reported, clawback tests income before repayment, clawback threshold in today's dollars, US state tax excludes SS, spending changes ≤ retirement ignored, RRIF/LIF start ages follow retirement, birth year follows pinned year. `invariants.test.ts` — seeded (mulberry32, seed 20261214, 400 plans) whole-pipeline property checks: row counts/ages/years, totals = Σ accounts, balance identity `next = (row × (1+r)) + contributions`, Roth employer money never in the Roth balance, no negative balances/taxes, withdrawal ≤ balance, `remaining = (before − w) × (1 + retirementReturn)`, gross = withdrawals + benefits + streams, total tax = fed + regional + penalties, after-tax = gross − tax, no Canadian penalties, shortfall either 0 or > $1, shortfall only when all balances are 0, amount mode after-tax ≥ target − $1.50, depletion age = first shortfall, lifetime taxes = Σ, determinism (same plan twice identical), required portfolio lasts at 100% and runs out at 98%, no non-finite numbers. `export.test.ts` — real conversion, CSV escaping/structure/numerics/precision, real columns, table builders, footer totals, accumulation growth, employer columns, country labels, Roth sub-account in exports, Canadian labels, full round trip, sanitization, salary/employer/couple/spending fields, return scenario in exports, print report inputs, scenario validation (types, values, country handling), country default plan, compact currency, storage all-or-nothing writes. `provinces.test.ts` — every province/territory 2027 ordinary income vs independent transcription, federal, ON surtax, QC abatement, 50% inclusion, income splitting. `benefits.test.ts` — CPP start ages, OAS deferral & 75+, RRIF factors, US RMD start ages, early fallback. `storage.test.ts` — profile without region, withdrawal ages through save/load, number parsing edges. `format.test.ts` — compact currency, axis ticks, nice ticks, couple predicate.

---

## FEATURES

*(Flat inventory of discrete capabilities. One line each, phrased as a requirement.)*

MJC-001: Provide a single-page retirement planner usable with no account or sign-in, all data kept in the browser.
MJC-002: Support two country modes (United States, Canada) selectable from the toolbar, with currency shown as USD or CAD.
MJC-003: On country switch, confirm in a modal, then reset accounts, profile and income streams to that country's defaults while keeping the economic assumptions and reloading the page.
MJC-004: Reset all data to the current country's default plan and default assumptions, keeping country and theme, after a confirmation modal.
MJC-005: Persist accounts, profile, assumptions and income streams to localStorage automatically on each change.
MJC-006: Reload a tab when another tab changes a plan key so a stale tab cannot overwrite a newer plan.
MJC-007: Write multi-key plan changes (import, reset, country switch) all-or-nothing with rollback on storage failure.
MJC-008: Show a "Couldn't save your plan" dialog once when the browser refuses to save, and re-arm after a later success.
MJC-009: Migrate a legacy US profile's `socialSecurityBenefit`/`socialSecurityStartAge` into a Social Security income stream once and clear the legacy fields.
MJC-010: Fill a missing profile `country`/`region` with the context country and that country's default region.
MJC-011: Model up to six US account types: Traditional 401(k), Roth 401(k), Traditional IRA, Roth IRA, Taxable Brokerage, HSA.
MJC-012: Model eight Canadian account types: RRSP, TFSA, RRIF, LIRA, LIF, FHSA, Non-Registered, Employer RRSP.
MJC-013: Add, edit and delete investment accounts, each with name, type, balance, contribution, contribution growth, expected return and a withdrawal start age.
MJC-014: Show account list rows with a tax-treatment colour dot, type label (prefixed "Spouse's" for a spouse's account), "from age N", balance, and this year's contribution including employer money.
MJC-015: Show a running total balance under the account list.
MJC-016: Model an expected return per account during accumulation and apply the single "Return in retirement" to every account after retirement.
MJC-017: Model annual dollar contributions that grow by a per-account contribution growth rate.
MJC-018: Offer "Stop contributing at age" per account (Advanced), stopping own and employer contributions from that age and ignoring it at or past retirement.
MJC-019: Model a taxable account's cost basis, defaulting to the balance, growing with contributions, and taxed only on the withdrawn gains portion.
MJC-020: Project the accumulation phase year by year as `balance × (1 + return) + contributions` to the effective retirement age.
MJC-021: Produce a "year-by-year data" accumulation table with Summary, Balances by account and Contributions views, each collapsible and CSV-exportable.
MJC-022: Show investment growth per accumulation year (balance change minus contributions) in the Summary view.
MJC-023: Show a lifetime-total contributions footer per account and overall.
MJC-024: Enter an optional profile salary and yearly raise; derive a projected salary per accumulation year.
MJC-025: Let workplace accounts (401(k), Roth 401(k), Employer RRSP) take contributions as a percent of pay, with the dollar value shown for this year.
MJC-026: Let workplace accounts carry their own salary and raise overriding the profile's (a spouse's account or second job).
MJC-027: Model salary-based employer contributions: a flat percent of salary, stacked match tiers, and an optional dollar cap on the match.
MJC-028: Show an employer formula readout of the percent and dollars added this year, and how much the employee must contribute for the full match.
MJC-029: Support the legacy contribution-based employer match (`matchPercent` of contribution up to a dollar limit) when no salary exists, and auto-convert it into an equivalent tiered formula when a salary is entered.
MJC-030: Validate that two match tiers do not end at the same share of pay.
MJC-031: Route a Roth 401(k)'s employer contributions into a generated pre-tax Traditional 401(k) sub-account by default (as most plans do), shown as "<name> – employer (pre-tax)".
MJC-032: Offer "Employer money goes in as Pre-tax / Roth" for Roth 401(k) accounts.
MJC-033: Give the generated pre-tax employer sub-account the parent's withdrawal start age only when it is 60 or later, otherwise the traditional 401(k) default of 60.
MJC-034: Warn (US) when contributions exceed the IRS 401(k) elective, total-additions (§415c), IRA or HSA limit in any working year, in today's dollars, showing the first offending year.
MJC-035: Index US 2027 contribution limits (401(k) 25,500, 415(c) 75,000, IRA 7,500, HSA 4,500/9,000) to each year by the inflation assumption, and apply 50+ catch-ups (8,500 deferral, 1,100 IRA), 60–63 catch-up (11,750) and the unindexed HSA 55+ catch-up (1,000).
MJC-036: Let an HSA account declare self-only or family coverage for its limit, and share one family limit between spouses' HSAs while giving each their own catch-up.
MJC-037: Check contribution limits per person: accounts marked as a spouse's are checked apart from the user's.
MJC-038: Keep contribution-limit checks as warnings only — contributions are still projected as entered.
MJC-039: Skip Canadian contribution-room checks entirely.
MJC-040: Support marking an account as "Your spouse's" in a couple's plan (US MFJ, or Canada taxed as a couple), changing limit grouping and wording only.
MJC-041: Support a Canada-only "Taxed as: One person / A couple, splitting income" setting with an explanatory hint.
MJC-042: When Canada is taxed as a couple, compute tax as twice the tax on half the household income (federal and provincial), double the bracket-fill target and halve the OAS means-test income.
MJC-043: Provide an income stream entity with name, monthly amount, start age, optional last age and a tax treatment.
MJC-044: Offer four income-stream tax treatments: Social Security (0–85% via provisional income; 85% for US SS in Canada under the treaty), Pension/Annuity (100% ordinary), Other Income (100% ordinary), Tax-Free (excluded).
MJC-045: Show a per-country description of each tax treatment in the stream form and a per-treatment colour dot in the list.
MJC-046: Model income streams in today's dollars rising with inflation by default, or as a fixed nominal payment when marked "Fixed payment, no increases".
MJC-047: Support an optional end age (last age paid, inclusive) and lifelong streams when blank; validate end age ≥ start age.
MJC-048: Count income streams and government benefits toward spending, reducing withdrawals rather than adding on top.
MJC-049: Show a stream total ("Total when all are paying") and an empty-state hint per country.
MJC-050: Model Canada CPP: annual amount at 65, start age 60–70 clamped, −0.6%/month early, +0.7%/month late, paid from the start age, 100% taxable.
MJC-051: Model Canada OAS: annual amount at 65 (undefined = full maximum, 0 = none), start age 65–70 clamped, +0.6%/month deferral, 10% higher from age 75, 100% taxable.
MJC-052: Apply the OAS recovery tax (clawback) of 15% of income above the 2027 threshold ($97,801), indexed, capped at the OAS received, using prior-year taxable income (clawback added back) with the first year estimated from spending.
MJC-053: Report OAS gross pension and clawback separately and still report a fully clawed-back OAS at 0.
MJC-054: Default the Canada plan to the 2026 CPP maximum and the 2027 OAS maximum, with hints that most people receive less.
MJC-055: Model US Social Security via income streams at the claiming-age amount (no early/late adjustment) and taxability via the provisional-income phase-in.
MJC-056: Compute US provisional income (other income + 50% of SS) against frozen thresholds (single 25,000/34,000; MFJ 32,000/44,000) with 0 / 50% / 85% phase-in.
MJC-057: Model US required minimum distributions from pre-tax accounts starting at 73 (born before 1960) or 75 (born 1960+), per account, using the IRS Uniform Lifetime Table (73 → 26.5 … 120 → 2.0).
MJC-058: Estimate birth year from current age and state that the RMD start age can be off by one year.
MJC-059: Model Canadian RRIF minimums: conversion at 71, first minimum at age 72 for RRSP-family accounts and LIRAs, every year for an existing RRIF/LIF, percentage keyed to age on January 1 (1/(90−age) below 71, CRA table 71–95, 20% from 95).
MJC-060: Model FHSA as a registered/pretax account subject to RRIF-style minimums after 71 and fully taxable on withdrawal.
MJC-061: Let each account set a withdrawal start age (default per type), stored only when it differs from the default, with validation against current age and the RMD/RRIF maximum.
MJC-062: Compute smart default withdrawal ages: penalty-free age 60 for US penalty accounts, retirement age (capped at the RMD/RRIF age) otherwise, retirement age for a RRIF/LIF.
MJC-063: Make an account with a minimum withdrawal always available from that minimum's start age regardless of a later configured start age.
MJC-064: Show withdrawal start age default/max hints and an early-withdrawal penalty warning in the account form.
MJC-065: Run the withdrawal phase year by year from the effective retirement age through life expectancy, using prior-year-end balances.
MJC-066: Implement the 7-step US withdrawal order: RMDs → fill the 12% bracket (standard deduction + top of 12%, indexed) → Roth → taxable (gains only) → HSA → more pre-tax → early access.
MJC-067: Implement the 6-step Canadian withdrawal order: RRIF minimum → fill the top of the first federal bracket (14%) → TFSA → non-registered (50% inclusion) → more registered → early access.
MJC-068: Never withdraw more than the year's remaining spending need in the bracket-fill step (no Roth conversions).
MJC-069: In the early-access fallback, draw accounts before their start age penalty-free first (Roth/TFSA, taxable, HSA, pre-tax past 59½) and penalized pre-tax accounts last.
MJC-070: Apply a 10% early-withdrawal penalty to every US pre-tax withdrawal before age 59½, wherever in the order it occurs, with per-account penalty detail.
MJC-071: Apply no early-withdrawal penalty in Canada.
MJC-072: Apply US 2027 federal brackets (single and MFJ, 10%–37%) scaled by an inflation index factor from 2027 to each simulated year.
MJC-073: Apply the US standard deduction (16,600 single / 33,200 MFJ in 2027) before brackets, indexed.
MJC-074: Apply US long-term capital gains rates (0/15/20%) by stacking gains on taxable ordinary income, with any unused standard deduction offsetting gains first.
MJC-075: Apply the 3.8% Net Investment Income Tax on the lesser of gains and MAGI above 200,000 (single) / 250,000 (MFJ), unindexed.
MJC-076: Compute US state tax as one flat rate on ordinary income excluding taxable Social Security plus capital gains, less the indexed federal standard deduction.
MJC-077: Let the user enter the US filing status (Single / Married filing jointly) and a flat state tax rate.
MJC-078: Apply Canada's 2027 federal brackets (14%/20.5%/26%/29%/33%) with the basic personal amount (16,879) as a non-refundable credit at the lowest rate, both indexed.
MJC-079: Apply provincial/territorial brackets and basic personal amounts for all 13 jurisdictions, indexed with Ontario's $150k/$220k thresholds fixed.
MJC-080: Apply the Ontario surtax (20% over 5,940 and 36% over 7,603 of basic provincial tax, thresholds indexed).
MJC-081: Apply the 16.5% Quebec federal abatement for Quebec residents.
MJC-082: Apply a flat 50% capital gains inclusion rate in Canada, stacked on ordinary income.
MJC-083: Index all tax tables, deductions, personal amounts, bracket-fill targets and contribution limits from the tables' own year (2027), not from today.
MJC-084: Keep US Social Security and NIIT thresholds and Ontario's two high-income thresholds fixed (not indexed).
MJC-085: Support two retirement spending modes: a % of the portfolio (SWR, pre-tax) and an after-tax amount in today's dollars.
MJC-086: Grow the spending target with inflation each year in both modes.
MJC-087: Support age-based spending changes (SpendingSteps) in amount mode: latest reached applies, steps at or before the retirement age are ignored, duplicates flagged in the form.
MJC-088: Add a spending change with one click, defaulting to 10 years after the latest (or retirement) at 80% of the preceding amount rounded to $1,000.
MJC-089: In amount mode, gross up each year's withdrawals iteratively until spending plus tax settles (≤ 40 passes, $0.50 tolerance, secant acceleration and bisection guard).
MJC-090: Record a spending shortfall per year and set the portfolio depletion age at the first year short by more than $1.
MJC-091: Treat an empty portfolio whose spending is covered by income as not depleted; track per-account depletion ages separately.
MJC-092: Compute and show "Portfolio at retirement" (or "Portfolio today" if already retired) with its real-dollar equivalent and per-group breakdown with shares.
MJC-093: Show the key figures: Monthly spending, Annual spending, Portfolio lasts, Taxes in retirement, and Early withdrawal penalties when any exist.
MJC-094: Show each key figure compact ($14.5k, $1.44M) with the exact value on hover and for screen readers, plus a pre-tax/after-tax note and an "≈ $X today" note.
MJC-095: Open a "how it's calculated" derivation (formula plus step-by-step detail) when a key figure or the headline figure is clicked/tapped.
MJC-096: Compute the portfolio needed in amount mode by binary-searching a scale on the projected account mix until spending lasts to life expectancy, returning null above 100× lifetime spending.
MJC-097: Show the portfolio needed beside the projected portfolio as a surplus, shortfall, or "on target" (within 0.5%).
MJC-098: Show the return-scenario switch (Conservative / Expected / Optimistic) above the results with a live note of the adjustment applied.
MJC-099: Shift every account return and the retirement return by the configured conservative/optimistic spreads (default 2 points each) and floor returns at −99%.
MJC-100: Keep the return scenario as a view only (not saved), while exports and the print report state which scenario they show.
MJC-101: Chart account growth as a stacked area by account, ordered by tax treatment, with a legend and a total in the tooltip.
MJC-102: Chart portfolio drawdown as a stacked area of remaining balances by account, with total portfolio and annual withdrawal in the tooltip.
MJC-103: Chart annual retirement income as stacked source bars (withdrawals, CPP/OAS, SS, pension, other, tax-free) with after-tax income and taxes lines.
MJC-104: Chart tax burden over time as stacked federal and state/provincial bars with an effective-rate line on a right % axis (minimum 0–20%).
MJC-105: Show two donut charts of the portfolio at retirement (by account type grouping and by account), each with a table of amounts and shares and labels for slices ≥ 5%.
MJC-106: Render all chart axes on a round, explicit scale with compact currency labels, and tooltips in a frosted-glass bubble.
MJC-107: Provide a retirement timeline marking Today, Retire, Plan ends, saving/retired spans, income stream starts, CPP, OAS, RMD/RRIF start, contribution-end milestones and an early "Money runs out" marker, stacking and merging labels.
MJC-108: Warn with a callout when life expectancy is not later than the retirement/current age.
MJC-109: Warn with a callout when the portfolio runs out early, with suggestions to fix it.
MJC-110: Provide a retirement-phase year-by-year data table with Income and spending, Withdrawals by account, Remaining balances, Tax details and Income streams views, collapsible and CSV-exportable.
MJC-111: Expand a per-account penalty breakdown row inside the Tax details view for years with penalties.
MJC-112: Show lifetime-total footer rows in the income, tax details and income-streams views (including a lifetime effective tax rate).
MJC-113: Display tax-treatment legends in country wording (Pre-tax / Roth / Taxable / HSA vs Registered / TFSA / Non-registered), with withdrawal descriptions, in the data tables.
MJC-114: Download the currently active table view as CSV with a UTF-8 BOM, CRLF, RFC 4180 quoting, raw unformatted numbers (currency to cents, rates to 10 decimals), a header row first and a metadata block after a blank line.
MJC-115: Neutralize spreadsheet formulas in user-supplied text cells (leading apostrophe) during CSV export.
MJC-116: Export nominal columns as primary with Real columns for headline figures and an Inflation Factor column in every relevant CSV table.
MJC-117: Print or save as PDF a full report: cover note, plan inputs (profile, assumptions, accounts table, income streams table), summary with charts, accumulation section, retirement section, taxes section and the full methodology.
MJC-118: Mount the print report off-screen at a fixed 720px in the light palette only during printing, with chart animations disabled, and open the browser print dialog after 400 ms.
MJC-119: Save the whole plan (country, profile, accounts, income streams, assumptions, schema version, timestamp) as a dated pretty-printed JSON file.
MJC-120: Load a plan JSON with per-field type and value validation and readable error messages, dropping unknown fields.
MJC-121: Refuse plan files larger than 1 MB before reading them.
MJC-122: Reject plan files from a newer schema version, and accept older ones (v1–v5) with optional fields defaulting.
MJC-123: Preview an incoming plan in a confirmation modal (country, account count, stream count, ages, saved date) and flag a cross-country switch before replacing storage.
MJC-124: Allow a plan saved in one country to be loaded in the other, and reject account types that don't exist in the target country.
MJC-125: Reject reserved or duplicate account/income-stream ids on import.
MJC-126: Provide a Methodology tab documenting how the calculator works, the current assumptions, accumulation formulas, the withdrawal order, tax formulas, brackets, RMD/RRIF tables, benefits and limitations.
MJC-127: Generate the methodology's bracket tables, rates, thresholds, BPA, RMD/RRIF tables and benefit facts from the engine constants rather than literals.
MJC-128: Document the country-specific limitations (US and Canada) and the couples simplification inside the app.
MJC-129: Show the tool's disclaimer in the footer (estimates only, 2027 tables indexed) and link to the source on GitHub.
MJC-130: Offer a System / Light / Dark theme (System default, following the OS live), applied before first paint and persisted.
MJC-131: Migrate a legacy `darkMode` boolean to the new theme preference, treating a value equal to the OS setting as System.
MJC-132: Update the browser `theme-color` meta to the current theme's page colour.
MJC-133: Install as a PWA with a manifest (standalone display, name, icons incl. maskable) and open offline via a service worker.
MJC-134: Serve pages network-first and assets stale-while-revalidate, caching the first visit's loaded URLs and pruning stale hashed assets.
MJC-135: Be responsive: stacked single column below `lg`, a mobile hamburger menu below `md`, horizontally scrollable tables with a sticky age column, and a fold-away toolbar tab row.
MJC-136: Fold the toolbar's tab row when scrolling down and reopen it on scroll up, tap on the bar, or keyboard focus, while reserving the header height.
MJC-137: Animate the results tab strip with a sliding glass lens (springing per-edge easing) and dim the previous tab while the new one mounts.
MJC-138: Delay heavy results rendering until the tab/scenario choice settles (340 ms, 0 with reduced motion) so taps are not lost and the lens does not freeze.
MJC-139: Activate tab options and key figures on finger-up (touch/pen) and ignore the synthesized click, for iOS Safari quick taps.
MJC-140: Ease every collapsible region, dialog, menu and tooltip open/closed, keeping content mounted until the exit finishes, and honor `prefers-reduced-motion` and `prefers-reduced-transparency`.
MJC-141: Use an accordion inputs panel with one section open at a time (Investment accounts, Personal profile, Income streams, Economic assumptions) and a summary readout per section, defaulting to Investment accounts.
MJC-142: Show tooltips (info icons) on the main input fields with a portalled glass bubble that flips and clamps to the viewport, toggled by tap/click and closed by Escape or outside tap.
MJC-143: Format number inputs with grouped thousands at rest, raw digits while focused, k/m/b suffix support, percentage display, blank = default or clear, invalid text keeping the previous value, and commit on blur/Enter.
MJC-144: Validate form inputs with inline errors and red outlines (name required, non-negative amounts, cost basis ≤ balance, end age after current age, spend step after retirement, unique step ages, unique tier bounds, withdrawal age within bounds).
MJC-145: Show an account limit hint per US account type (401(k), IRA, HSA) including catch-up ages and whether the account is a spouse's.
MJC-146: Show an empty state with "Add your first account" and hide the results tabs until an account exists.
MJC-147: Show modals with focus trapping, first-action focus, Escape and scrim-click close, and focus restoration.
MJC-148: Treat planning ages with no cross-field validation so an already-retired plan works, starting withdrawals today and labelling "Portfolio today"/"this year".
MJC-149: Let a plan with accounts but $0 projected balances still run the retirement phase (income still taxed, shortfalls shown).
MJC-150: Show a "Taxed as a couple" hint in Canada explaining the even-split best case and that a spouse's CPP/OAS go in as income streams.
MJC-151: Show the timeline milestone "Spouse stops contributing" when every account with a contribution end age is a spouse's, otherwise "Contributions end".
MJC-152: Display "Stopped at N" in the account list once the plan's age has reached an account's contribution end age.
MJC-153: Provide `README.md`, `CLAUDE.md`, and a shelved two-person household design doc (`docs/household-plan.md`) documenting architecture, formulas, simplifications and the design for a future full couple model.
MJC-154: Ship an automated test suite covering taxes, withdrawals, benefits, exports, CSV, scenario validation, storage, formatting, provincial fidelity and seeded randomized engine invariants.
MJC-155: Provide Docker (nginx) and GitHub Pages deployment configurations with a configurable base path.
MJC-156: Show a real-dollar ("today's dollars") version of the headline portfolio, spending, taxes and penalties, computed by deflating each year rather than the nominal total.
MJC-157: Compute the lifetime effective tax rate as lifetime taxes divided by lifetime gross income (dollar-weighted).
MJC-158: Keep the "Early withdrawal penalties" key figure and callouts hidden when no penalties occur.
MJC-159: Label the headline and figures as household-level and let the print report and exports name the country, currency, generated date and dollar basis.
