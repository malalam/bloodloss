# Ignidash — Exhaustive Feature & Calculation Inventory

Source: cloned repo `/tmp/ref/ignidash` (read-only). All facts below are taken from source code unless marked `(check)`.
License: AGPL-3.0. Repo: github.com/schelskedevco/ignidash. Version: beta (README "Q1 2026" roadmap, help page "Last updated: January 23, 2026").

---

## 1. Product overview

**What it is.** A web-based, US-focused, long-horizon retirement/financial-independence planner (not a budgeting or expense-tracking app). Users define a *plan* (timeline, incomes, expenses, accounts, contribution rules, debts, physical assets, glide path, market assumptions, tax settings, simulation settings) and the app runs month-by-month projections producing yearly data points, then extracts charts, tables and key metrics. Three simulation families: single deterministic projection, single stochastic/historical projection, and Monte Carlo (500 runs) in stochastic or historical flavor. US federal tax estimation (2026 parameters). AI chat that knows the user's plan and AI "insights" reports. Net-worth tracker (assets/liabilities) on the dashboard, with optional one-way sync into plans.

**Routes / screens** (`src/app/**`):
- Marketing (public): `/` (hero, features, insights/AI-chat sections, FAQ, logo cloud, CTA), `/pricing`, `/about`.
- Legal: `/privacy`, `/terms`.
- Auth: `/signin`, `/signup`, `/forgot-password`, `/reset-password` (Better-Auth, email+password and Google OAuth).
- App (protected, `/dashboard` layout with desktop/mobile sidebar + secondary column):
  - `/dashboard` — plans list + net-worth tracker (`Finances`).
  - `/dashboard/simulator/[planId]` — the simulator: Numbers column (Incomes, Expenses, Net Worth, Contribution Order) and Results column.
  - `/dashboard/insights` — AI insights per selected plan.
  - `/dashboard/compare` — placeholder "Coming soon" page.
- `/settings` — profile info (name, email, email verification), change password, data settings (delete app data, delete account), billing (Starter / Pro).
- `/help` — Help Center (FAQ + Known limitations list).
- `/success` — post-checkout subscription overview.
- API: `/api/auth/[...all]` (Better-Auth), `/api/health`, `robots.ts`, `sitemap.ts`.

**Tech stack & architecture (10 lines).**
1. Next.js 16 App Router, React 19, TypeScript, Tailwind CSS 4; shadcn/ui + "Catalyst" UI kits; Recharts 3 charts; Lucide/Heroicons.
2. Convex is the database + server functions (`convex/*.ts`): per-user plan documents, plan snapshots (undo), finances, conversations, messages, insights, onboarding, user feedback; Better-Auth + Google OAuth; Stripe billing/webhooks in `convex/http.ts`; PostHog analytics.
3. Forms: React-Hook-Form + Zod 4; one Zod schema per entity under `src/lib/schemas/inputs/`, composed into `simulatorSchema` (`SimulatorInputs`).
4. Convex docs → Zod types via `src/lib/utils/data-transformers.ts` (`simulatorFromConvex`, `*ToConvex`).
5. Simulation engine `src/lib/calc/` — pure TS, monthly loop, annual tax reconciliation; processors: Portfolio, Returns, Incomes, Expenses, Debts, PhysicalAssets, Tax; plus ContributionRules, PhaseIdentifier.
6. Returns strategy pattern: `FixedReturnsProvider`, `StochasticReturnsProvider`, `LcgHistoricalBacktestReturnsProvider`; seeded LCG RNG (glibc constants), Box-Muller normals.
7. Heavy work in Web Workers via Comlink: worker pool (`simulation-worker-api.ts`, one worker per core minus one) + a merge worker that aggregates partial results and computes derived data; SWR caches merge results by content hash.
8. Zustand store (`simulator-store.ts`) with slices `numbers`, `results`, `preferences`, `chat`, `insights`, `nux`; only `preferences` and `nux` persisted to localStorage.
9. Data extractors turn `SimulationResult` into chart points, table rows, key metrics; multi-simulation analyzer sorts runs and computes percentiles.
10. Everything is modelled in **real (inflation-adjusted) dollars**: returns are converted nominal→real with the Fisher equation; debts/loan payments are deflated monthly by inflation; there is no nominal/real display toggle.

---

## 2. Data model inventory (Zod schemas, `src/lib/schemas/inputs/`)

Common field helpers (`src/lib/utils/zod-utils.ts`): currency fields coerce numbers, max `99,999,999,999` ("Whoa there, Bezos!"), either `nonnegative` or `positive`; percentage fields take percent units (e.g. `3` = 3%) with per-field min/max; empty string → `undefined` for optional fields. All names: min 2, max 50 chars. All currency is USD, displayed with `$` (`src/lib/config/currency.ts`). Amounts are entered as **today's (real) dollars** (growth rates are explicitly "inflation-adjusted annual growth rate"; 0% growth means growth keeps up with inflation).

### 2.1 Root: `simulatorSchema` → `SimulatorInputs`

| Field | Type | Notes |
|---|---|---|
| `timeline` | `TimelineInputs \| null` | required non-null to simulate |
| `incomes` | `Record<string, IncomeInputs>` | keyed by id |
| `accounts` | `Record<string, AccountInputs>` | ≥1 required to simulate |
| `glidePath` | `GlidePathInputs \| undefined` | optional, toggleable |
| `expenses` | `Record<string, ExpenseInputs>` | ≥1 required to simulate |
| `debts` | `Record<string, DebtInputs>` | optional, usually empty |
| `physicalAssets` | `Record<string, PhysicalAssetInputs>` | optional |
| `contributionRules` | `Record<string, ContributionInputs>` | ordered by `rank` |
| `baseContributionRule` | `{ type: 'spend' \| 'save' }` | what to do with leftover cash |
| `marketAssumptions` | `MarketAssumptionsInputs` | |
| `taxSettings` | `{ filingStatus }` | |
| `privacySettings` | `{ isPrivate: boolean }` | stored only; not surfaced in UI (check) |
| `simulationSettings` | `SimulationSettingsInputs` | |

### 2.2 Timeline (`timeline-form-schema.ts`)

| Field | Type / validation | Semantics |
|---|---|---|
| `birthMonth` | int 1–12 | |
| `birthYear` | int 1925–2025 | current age must be 18–100 |
| `lifeExpectancy` | int 50–110 | must be > current age; simulation ends here |
| `retirementStrategy` | discriminated union on `type` | see below |

`retirementStrategy`:
- `{ type: 'fixedAge', retirementAge }` — int 19–73; must be ≥ current age and < lifeExpectancy.
- `{ type: 'swrTarget', safeWithdrawalRate }` — percent 2–6.
Helpers: `calculateAge` (integer age), `calculatePreciseAge` (years + months/12).

### 2.3 Account (`account-form-schema.ts`)

Base fields: `id` (string), `name` (2–50), `balance` (≥0 currency), `syncedFinanceId?` (links a dashboard finance asset).
Investment accounts add `percentBonds` (percent 0–100; remainder is stocks; cash is 0 for investment accounts).
`savings` account is NOT an investment account (100% cash).

Discriminated union on `type` — **8 account types**:
- `savings` — cash savings; tax category `cashSavings`; no returns beyond cash rate; no RMDs.
- `taxableBrokerage` — plus `costBasis?` (≥0); tax category `taxable`; tracks cost basis for capital gains.
- Roth types `roth401k | roth403b | rothIra` — plus `contributionBasis?` (≥0); tax category `taxFree`.
- Traditional types `401k | 403b | ira` — tax category `taxDeferred`.
- `hsa` — tax category `taxDeferred` (all withdrawals taxed as ordinary income in this model; HSA-qualified treatment is only the penalty cutoff, see §3.6).

Display labels: Savings, Taxable, Roth 401(k), Roth 403(b), Roth IRA, 401(k), 403(b), IRA, HSA. Tax-category display: "Cash Savings", "Taxable", "Tax-Free", "Tax-Deferred". Type guards `isRothAccount`, `isTraditionalAccount`, `isInvestmentAccount`; `taxCategoryFromAccountType`.
Account dialog groups: "Taxable Accounts" → Taxable Brokerage; "Tax-Deferred Accounts" → 401(k), 403(b), IRA, HSA; "Tax-Free Accounts" → Roth 401(k), Roth 403(b), Roth IRA. Separate `SavingsDialog` creates `savings`.

### 2.4 Contribution rule (`contribution-form-schema.ts`)

Shared: `id`, `accountId` (non-empty), `rank` (int ≥0, sort priority), `maxBalance?` (>0 currency — stop contributing once account balance reaches this), `incomeId?` (link to an income → limit contributions to that income's remaining amount), `disabled?`, `employerMatch?` (>0 currency), `enableMegaBackdoorRoth?` (boolean).
Discriminated on `contributionType`:
- `dollarAmount` + `dollarAmount` (>0 currency) — per-year target; contributes `max(0, dollarAmount − YTD employee)`.
- `percentRemaining` + `percentRemaining` (percent 0–100) — share of the remaining surplus each month.
- `unlimited` — no desired cap (limits still apply).

Base contribution rule: `{ type: 'spend' | 'save' }` — what happens to surplus left after all rules. UI: "Spend anything left" / "Save anything left".

**IRS limits hard-coded (2026 values, no inflation indexing):**
`getAnnualContributionLimit(limitKey, age)`:
- `401kCombined` (401k, 403b, Roth 401k, Roth 403b share one limit): 60–63 → **35,750** (super catch-up); ≥50 → **32,500**; else **24,500**.
- `iraCombined` (ira, rothIra share): ≥50 → **8,600**; else **7,500**.
- `hsa`: ≥55 → **5,400**; else **4,400**.
- anything else (savings, taxableBrokerage): unlimited (`Infinity`).
`getAnnualSection415cLimit(age)` (only used when `enableMegaBackdoorRoth`): 60–63 → **83,250**; ≥50 → **80,000**; else **72,000** (employee + employer combined).
Capability flags: `supportsMaxBalance` → only `savings`; `supportsIncomeAllocation` → all investment accounts (not savings); `supportsEmployerMatch` → roth401k, roth403b, 401k, 403b, hsa; `supportsMegaBackdoorRoth` → roth401k, roth403b. `sharedLimitAccounts` groups: 401k/403b/Roth 401k/Roth 403b together; ira/rothIra together; hsa alone; savings/taxableBrokerage have no entry (unlimited).

### 2.5 Income (`income-form-schema.ts` + `income-expenses-shared-schemas.ts`)

`incomeFormSchema`: `id`, `name`, `amount` (>0 currency), `growth?` (`growthSchema`), `taxes` (`incomeTaxSchema`), `disabled?`, plus `frequencyTimeframeSchema`.

`incomeTaxSchema`: `incomeType` ∈ `wage | socialSecurity | exempt | selfEmployment | pension`; `withholding?` (percent 0–50).
- `wage`: withholding **required** (UI default 20%).
- `socialSecurity`: withholding optional and must be one of **0, 7, 10, 12, 22** (UI default 0).
- `selfEmployment` and `pension`: **rejected by a refine** ("This income type is not yet supported"); UI renders both `<option disabled>` ("Self-Employment Income", "Pension"). `supportsWithholding` → wage, socialSecurity only.
Income type labels in dialog: "Wages & Salary (W-2)", "Social Security", "Tax-Free (gifts, inheritances, etc.)", disabled self-employment and pension options.
- Refines: if `growthLimit` set, must be > `amount` for positive growth, < `amount` for negative growth; `growthLimit` requires `growthRate`.

`growthSchema`: `growthRate?` (percent −50…50, **real** growth), `growthLimit?` (currency ≥0) — cap on the annualized amount.

`timePointSchema` (TimePoint): `type` ∈ `now | atRetirement | atLifeExpectancy | customDate | customAge`; `month` 1–12, `year` 1900–2100, `age` 0–120; refine enforces month+year for `customDate` (and no age), age for `customAge` (and no date).

`frequencySchema`: `yearly | oneTime | quarterly | monthly | biweekly | weekly`.

`frequencyTimeframeSchema`: `frequency` + `timeframe: { start: TimePoint, end?: TimePoint }`. Refine: `oneTime` must have **no** end; recurring frequencies must have an end. UI start options: now / atRetirement / customDate / customAge (income dialog default start `now`, end `atRetirement`; expense dialog default start `now`, end `atLifeExpectancy`; end options: atRetirement / atLifeExpectancy / customDate / customAge).

### 2.6 Expense (`expense-form-schema.ts`)

`id`, `name`, `amount` (>0), `growth?`, `disabled?`, `frequency`, `timeframe`. **No category field exists** — expenses are free-form named items (a "discretionary/Extra Spending" pseudo-expense is injected by the engine). Same growth-limit refines as income.

### 2.7 Debt (`debt-form-schema.ts`)

| Field | Type / validation | Notes |
|---|---|---|
| `id`, `name` | | |
| `balance` | >0 currency | also the original principal |
| `apr` | percent 0–40 | nominal APR |
| `interestType` | `simple \| compound` | |
| `compoundingFrequency?` | `daily \| monthly` | required iff compound (UI default `daily`) |
| `startDate` | TimePoint | UI options: now / atRetirement / customDate / customAge (default `now`) |
| `monthlyPayment` | >0 currency | nominal; deflated by inflation each month |
| `disabled?` | boolean | |
| `syncedFinanceId?` | string | link to net-worth tracker liability |

Debt dialog shows a payoff estimate (`estimatePayoffMonths`): simulated month-by-month with simple or compound (daily/monthly) interest; returns "Never (payment too low)" if payment ≤ first-month interest; formats as "X yrs, Y mo".

### 2.8 Physical asset (`physical-asset-form-schema.ts`)

| Field | Type / validation | Notes |
|---|---|---|
| `id`, `name` | | |
| `assetType` | `primaryResidence \| other` | UI labels "Primary Residence", "Other" |
| `purchaseDate` | TimePoint | UI labels: `now` = "Already Owned", atRetirement, customDate, customAge |
| `purchasePrice` | >0 currency | cost basis for gain on sale |
| `marketValue?` | >0 currency | defaults to purchasePrice; current value if already owned |
| `appreciationRate` | percent −30…20 | **real** annual appreciation (UI label "Real Annual Appreciation") |
| `saleDate` | TimePoint | UI labels: atLifeExpectancy = "Never Sold", atRetirement, customDate, customAge |
| `paymentMethod` | discriminated union on `type`: `cash \| loan` | cash = "Paid in Full", loan = "Financed" |
| `paymentMethod.downPayment?` | ≥0 currency | required when loan and purchaseDate ≠ now |
| `paymentMethod.loanBalance` | >0 currency | (required for loan) |
| `paymentMethod.apr` | percent 0–25 | |
| `paymentMethod.monthlyPayment` | >0 currency | |
| `syncedAssetId?`, `syncedLiabilityId?` | string | link to net-worth tracker asset/liability |

Refines: for loan with future purchase, `downPayment + loanBalance` must equal `purchasePrice` (±0.01).

### 2.9 Glide path (`glide-path-form-schema.ts`)

`id`, `enabled` (boolean, default false), `endTimePoint` (`customDate` with month+year, or `customAge` with age), `targetBondAllocation` (percent 0–100). UI text: "Enable glide path — Prioritizes tax-advantaged accounts when possible."

### 2.10 Market assumptions (`market-assumptions-form-schema.ts`)

All nominal annual percents:
| Field | Range | Default (new plan) |
|---|---|---|
| `stockReturn` | 0–20 | 10 |
| `stockYield` | 0–10 | 3.5 (qualified dividend yield) |
| `bondReturn` | 0–15 | 5 |
| `bondYield` | 0–15 | 4.5 |
| `cashReturn` | 0–10 | 3 |
| `inflationRate` | 0–8 | 3 |
Refines: `stockYield ≤ stockReturn`, `bondYield ≤ bondReturn`. Drawer shows computed "x.x% real" next to stock/bond/cash return via Fisher. Descriptions: stock return "including reinvested dividends"; stock yield "received as qualified dividends annually, used to calculate preferentially taxed income"; bond yield "received as interest annually, used to calculate taxable ordinary income"; cash return "annual interest rate for cash savings and money market accounts"; inflation "used to calculate real returns".

### 2.11 Tax settings (`tax-settings-form-schema.ts`)

`filingStatus`: `single | marriedFilingJointly | headOfHousehold` (UI: Single, Married Filing Jointly, Head of Household). Default `single`.

### 2.12 Simulation settings (`simulation-settings-form-schema.ts`)

- `simulationSeed`: number >0, ≤99999 (default 9521).
- `simulationMode`: one of `fixedReturns | stochasticReturns | historicalReturns | monteCarloStochasticReturns | monteCarloHistoricalReturns` (default `fixedReturns`).
- `historicalStartYearOverride?`: int 1928–2024.
- `historicalRetirementStartYearOverride?`: int 1928–2024.
- Refine: the two overrides only allowed when `simulationMode === 'historicalReturns'`.
UI labels: Single Simulation group — Fixed Returns, Stochastic Returns, Historical Returns; "Monte Carlo (500 Simulations)" group — Stochastic Returns, Historical Returns. Seed field shown for every mode except fixedReturns. Notable historical years card: 1929–1932 Great Depression, 1966–1982 Stagflation, 1973–1974 Oil crisis, 2000–2002 Dot-com, 2008–2009 Financial Crisis.

### 2.13 Privacy settings (`privacy-settings-form-schema.ts`)

`isPrivate: boolean`. Default true on new plans. Only stored/transformed (`privacySettingsToConvex`); no UI control found and no engine effect (check — appears dormant).

### 2.14 Plan metadata (`plan-metadata-schema.ts`)

`name` (2–50), `clonedPlanId?` (plan id, `template1`, `template2`, or `jsonImport`), `jsonImport?` (required non-empty when `clonedPlanId === 'jsonImport'`). UI: With Template select — "Blank plan", previous plans (clone), Demo Plans: "Standard Plan" (`template1`), "Early Retirement Plan" (`template2`), Import: "Import from JSON".

### 2.15 Net-worth tracker entities (`src/lib/schemas/finances/*`) — separate from simulator plans

Finance asset: `id`, `name` (2–50), `value` (≥0 currency), `updatedAt` (number), `url?` (http/https), `type` ∈ `savings | checking | taxableBrokerage | roth401k | roth403b | rothIra | 401k | 403b | ira | hsa | realEstate | vehicle | preciousMetals | other`.
Finance liability: `id`, `name`, `balance` (≥0), `updatedAt`, `url?`, `type` ∈ `mortgage | autoLoan | studentLoan | personalLoan | creditCard | medicalDebt | other`.
Display labels/icons for each type; assets/liabilities can be synced into simulator accounts (`syncedFinanceId`) and physical assets (`syncedAssetId`, `syncedLiabilityId`); on plan clone/import, dangling sync IDs are stripped (`removeDanglingSyncIds`).

### 2.16 Enumerations summary

- Account types: savings, taxableBrokerage, roth401k, roth403b, rothIra, 401k, 403b, ira, hsa.
- Asset classes: `stocks`, `bonds`, `cash`. Tax categories: `taxable`, `taxDeferred`, `taxFree`, `cashSavings`.
- Income types: wage, socialSecurity, exempt, selfEmployment (disabled), pension (disabled).
- Expense categories: none (free-text items only).
- Filing statuses: single, marriedFilingJointly, headOfHousehold (no married filing separately).
- Frequencies: yearly, oneTime, quarterly, monthly, biweekly, weekly.
- TimePoint kinds: now, atRetirement, atLifeExpectancy, customDate, customAge.
- Contribution types: dollarAmount, percentRemaining, unlimited. Base rule: spend | save.
- Debt interest: simple | compound; compounding: daily | monthly.
- Physical asset types: primaryResidence | other; payment: cash | loan.
- Return strategies (simulation modes): fixedReturns, stochasticReturns, historicalReturns, monteCarloStochasticReturns, monteCarloHistoricalReturns.
- Monte Carlo sort modes: finalPortfolioValue, retirementAge, bankruptcyAge, meanStockReturn, earlyRetirementStockReturn.
- Chart timeframes: tenYears, twentyYears, thirtyYears, fullPlan.
- Single-simulation result categories: Net Worth, Cash Flow, Taxes, Returns, Contributions, Withdrawals. Multi-simulation categories: Portfolio, Phases.
- Quick-select percentiles: p10, p25, p50, p75, p90, null.
- Phase names in engine: `accumulation`, `retirement` (a `bankrupt` phase is only implied in the UI/analysis by portfolio ≤ $0.10 — no third engine phase).
- Chart data views: see §5.

---

## 3. Calculation semantics

### 3.1 Engine skeleton (`simulation-engine.ts`)

- Context: `startAge = calculatePreciseAge(birthMonth, birthYear)` (fractional), `endAge = lifeExpectancy`, `yearsToSimulate = ceil(endAge − startAge)`, `startDate = new Date()` (the run date, month start), `endDate = start + yearsToSimulate years`. `rmdAge = 73` if birthYear < 1960, else **75** (SECURE 2.0, birthYear ≥ 1960).
- State: `time { date, age (fractional), year (monthsElapsed/12), month (months elapsed counter) }`, `portfolio`, `phase`, `annualData { expenses[], debts[], physicalAssets[] }` (used by SWR retirement phase).
- Output: array of `SimulationDataPoint` — an initial point (date = today, age = startAge, portfolio snapshot, debts/assets snapshot, no incomes/expenses/taxes/returns) then one point per completed 12-month block: `{ date (ISO yyyy-mm-dd, 1st of month), age, portfolio, incomes, expenses, debts, physicalAssets, phase, taxes, returns }`.
- Loop (while `time.date < endDate`):
  1. `incrementSimulationTime` (+1 month; date = start + monthsElapsed months, day 1; age += 1/12; year = monthsElapsed/12).
  2. If `age ≥ rmdAge` and `time.month % 12 === 1` (i.e. first month of each simulation year): `portfolioProcessor.processRequiredMinimumDistributions()` — RMDs happen before anything else that month.
  3. `returnsProcessor.process()` — compute monthly inflation rate; apply yields, then returns, to every account.
  4. `incomesProcessor.process()` — active incomes for this month.
  5. `expensesProcessor.process()` — active expenses for this month.
  6. `physicalAssetsProcessor.process(monthlyInflationRate)` — purchases, appreciation, loan payments.
  7. `debtsProcessor.process(monthlyInflationRate)` — payments/interest.
  8. `portfolioProcessor.processContributionsAndWithdrawals(incomes, expenses, debts, physicalAssets)` — computes net cash flow; contributes or withdraws; rebalances; if surplus remains and base rule = spend → discretionary expense; that discretionary expense is then added to this month's expense data (`processDiscretionaryExpense`, pseudo-item id `4ad31cac-…`, name "Extra Spending").
  9. At `time.month % 12 === 0` (year end): gather annual portfolio/incomes/returns/debts/physicalAssets; settle taxes with iterative convergence; add year-end discretionary expense (from refund) if any; build annual expenses; update phase; push `SimulationDataPoint`; reset all monthly accumulators (and `ContributionRules.resetYTD()` so IRS limits restart).
- Net cash flow (monthly): `incomes.totalIncomeAfterPayrollDeductions + physicalAssetSaleProceeds − expenses.totalExpenses − (debts.totalPayment + physicalAssets.totalLoanPayment) − physicalAssets.totalPurchaseOutlay`. Surplus > 0 → contributions; deficit < 0 → withdrawals; `= 0` → neither.
- `totalIncomeAfterPayrollDeductions` per income = gross income − amountWithheld − FICA.

### 3.2 Returns, volatility, inflation (`returns.ts`, `returns-providers/*`)

- Providers yield **annual real returns** as decimals, **nominal yields** as decimals, and an **annual inflation rate**.
- `ReturnsProcessor` caches rates per simulation year: it re-asks the provider when `floor(currentYear) > lastYear + 1` (year changes), so one draw per simulation year.
- Monthly conversion: `monthly = (1 + annual)^(1/12) − 1` for stocks, bonds, cash and inflation (geometric). Yields are simply `annualYield / 12` (arithmetic).
- Per month, `portfolio.applyYields(yieldRates)` is called **before** `applyReturns(returnRates)`:
  - Yields are tax-accounting amounts only (they do **not** add to balances; dividends/interest are assumed automatically reinvested and are part of total return). `InvestmentAccount.applyYields`: stock yield on stock value, bond yield on bond value; `SavingsAccount.applyYields`: cash yield on balance. Aggregated by tax category (`taxable`, `taxDeferred`, `taxFree`, `cashSavings`).
  - `applyReturns` grows balances: `SavingsAccount` by `cash` rate; `InvestmentAccount` splits balance into bonds (currPercentBonds) and stocks (1 − currPercentBonds), grows each by its rate, recombines and drifts `currPercentBonds = newBondsValue / newBalance` (so asset mix drifts naturally; it is not rebalanced monthly unless the glide path is enabled).
- Annual `ReturnsData` = last month's snapshot fields (rates, cumulative amounts) + sums across months of `returnAmounts`, `yieldAmounts`, and per-account `returnAmounts`.

### 3.3 Fixed returns provider

Fisher: `realReturn = (1 + nominal/100) / (1 + inflation/100) − 1` for stock/bond/cash. Yields: `{ stocks: stockYield/100, bonds: bondYield/100, cash: cashReturn/100 }` (note: cash "yield" is set to the **nominal cash return**, not a separate field). Inflation = `inflationRate/100`. Same values every year.

### 3.4 Stochastic (Monte Carlo) returns provider

- Seeded RNG: `SeededRandom` LCG (a = 1103515245, c = 12345, m = 2^31, same as glibc; `next()` → [0,1)); `nextGaussian()` via Box-Muller. Seed normalized `floor(abs(seed)) % 2^31`; 0 → 1.
- Hard-coded volatility (annualized SD, "derived from NYU Stern 1928–2024"): stock 0.18, bond 0.06, cash 0.03, inflation 0.04, bondYield 0.015, stockYield 0.01.
- 6 correlated standard normals from one Cholesky factor of `MODERN_CORRELATION_MATRIX` (1990–2024 order: StockReturn, BondReturn, CashReturn, Inflation, BondYield, StockYield):
  `[1.0, -0.1, 0.07, -0.02, 0.02, -0.27]`, `[-0.1, 1.0, 0.21, -0.33, 0.04, 0.23]`, `[0.07, 0.21, 1.0, 0.31, 0.81, 0.14]`, `[-0.02, -0.33, 0.31, 1.0, 0.26, 0.01]`, `[0.02, 0.04, 0.81, 0.26, 1.0, 0.36]`, `[-0.27, 0.23, 0.14, 0.01, 0.36, 1.0]`.
  A full-period (1928–2024) matrix `_CORRELATION_MATRIX` is defined but unused.
- Distributions per year (user's expected values used as means):
  - stocks: log-normal on gross return (mean = 1+E[R], variance = 0.18²), σ²log = ln(1 + var/mean²), μlog = ln(mean) − σ²/2, `R = exp(μ + σ z) − 1`.
  - bonds, cash, inflation: normal `E + σ z`.
  - bond/stock yields: log-normal, always ≥ 0 (`exp(μ + σ z)`); if expected ≤ 0 → 0.
  - `cash` "yield" returned = nominal cash return.
- Real returns via Fisher against the drawn inflation.
- Phase data is ignored (same process in accumulation and retirement).

### 3.5 Historical backtest provider (`LcgHistoricalBacktestReturnsProvider`)

- Data: NYU Stern annual series 1928–2024 (`nyu-returns.ts` from `nyu-returns.csv`): real S&P 500 total return (with dividends), real 10-yr T-bond return, real 3-mo T-bill return, CPI inflation. Yields from Shiller data 1928–2024 (`shiller-yields.ts`, Dec observations): S&P dividend yield, 10-yr Treasury yield (GS10). `getNyuDataRange()` returns {startYear, endYear}.
- Start year: `startYearOverride` or seeded random pick from the year range (`floor(rng.next() * nYears)`).
- Each call to `getReturns`: if a `retirementStartYearOverride` is set and the phase just transitioned into `retirement`, reset `currentHistoricalYear` to that year; else if current year ≤ endYear, continue; else wrap to startYear. Returns `{stocks, bonds, cash}` = historical real returns; yields: stocks & bonds from Shiller, cash nominal yield = `(1 + realCashReturn) * (1 + inflation) − 1`; inflation = historical CPI. Then advance the year pointer.
- Tracks `historicalRanges: [{startYear, endYear}, …]` (one range per contiguous run; used for table "Historical Year" column via `getHistoricalYear`). Wrap-around or retirement reset starts a new range.

### 3.6 Taxes (`taxes.ts` + `tax-data/*`) — annual, federal-only, 2026 parameters (OBBBA incl.)

Tax data constants:
- Ordinary brackets (7), filing-status-specific (single): 10% to 12,400; 12% to 50,400; 22% to 105,700; 24% to 201,775; 32% to 256,225; 35% to 640,600; 37% above. MFJ: 24,800 / 100,800 / 211,400 / 403,550 / 512,450 / 768,700. HOH: 17,700 / 67,450 / 105,700 / 201,750 / 256,200 / 640,600.
- LTCG brackets (3): single 0% to 49,450, 15% to 545,500, 20% above; MFJ 98,900 / 613,700; HOH 66,200 / 579,600.
- Standard deduction: single 16,100; MFJ 32,200; HOH 24,150. (No inflation indexing, no itemized deductions.)
- NIIT: 3.8% on the lesser of net investment income or MAGI above thresholds: single 200,000; MFJ 250,000; HOH 200,000.
- Social Security thresholds (provisional income): single/HOH 25,000 / 34,000; MFJ 32,000 / 44,000 at 0% / 50% / 85% tiers.
- Section 121 exclusion: single/HOH 250,000; MFJ 500,000.

**Income assembly (`getTaxableIncomeData`)** for the year:
- Per-account withdrawals (annual, from `perAccountData`):
  - Roth (roth401k/roth403b/rothIra): if age < 59.5, `earningsWithdrawn` → early Roth earnings.
  - 401k/403b/ira: all withdrawals → `taxDeferredWithdrawals`; if age < 59.5 also early 401k/IRA.
  - hsa: all withdrawals → `taxDeferredWithdrawals`; if age < 65 also early HSA.
  - savings & taxableBrokerage: not ordinary income (taxable withdrawals only matter via realized gains).
- `taxableRetirementDistributions = taxDeferredWithdrawals + earlyRothEarningsWithdrawals`.
- Realized gains & capital loss: `realizedGains + physicalAssetRealizedGains(after Sec 121) + capitalLossCarryover`.
  - If ≥ 0: carryover → 0; that's the year's `realizedGains`.
  - If < 0: capital loss deduction = `min(3000, −loss)` (annual cap $3,000); remaining loss becomes `capitalLossCarryover` (unlimited carryforward).
  - Section 121: for `primaryResidence` assets with positive realizedGains, excludes `min(gain, maxExclusion)` (summed across such assets); exclusion is an above-the-line adjustment; the remainder is taxed as capital gain.
- Dividends: `taxableDividendIncome = returns.yieldAmounts.taxable.stocks` (qualified dividend yield on **taxable** account stock value; all dividends taxed at LTCG rates — no non-qualified split).
- Interest: `taxableInterestIncome = returns.yieldAmounts.taxable.bonds + returns.yieldAmounts.cashSavings.cash` (taxable bond yield + cash-savings interest).
- Income from income sources: `earnedIncome = totalIncome − totalSocialSecurityIncome − totalTaxFreeIncome`; tax-free (exempt) income tracked separately.
- `incomeTaxedAsOrdinaryExceptSocSec = earnedIncome + taxableRetirementDistributions + taxableInterestIncome`.
- `incomeTaxedAsLtcg = realizedGains + taxableDividendIncome`.
- Above-the-line adjustments: `taxDeductibleContributions` = employee contributions to 401k/403b/ira/hsa (sum of account contributions minus employer match for those types) + `capitalLossDeduction`. Adjustments apply to ordinary income first, excess to LTCG income.
- AGI (excluding SS) = adjusted ordinary (ex-SS) + adjusted LTCG income.
- `provisionalIncome = AGI_exSS + 0.5 * socialSecurityIncome`.
- Taxable SS (`getTaxablePortionOfSocialSecurityIncome`):
  - provisional ≤ tier1.max → 0 taxable (0%).
  - tier1.max < provisional ≤ tier2.max → `min(0.5 * (provisional − tier2.min), 0.5 * SS)`, max% = 0.5.
  - else tier1Amount = `min(0.5*(tier1(excess range)), 0.5*SS)` + `0.85*(provisional − tier2.min)`, capped at `0.85 * SS`, max% = 0.85.
- `adjustedIncomeTaxedAsOrdinary = adjustedOrdinaryExSS + taxableSS`; AGI = that + adjusted LTCG.

**Deductions & brackets:**
- Standard deduction is applied greedily: first to ordinary income (`min(stdDed, adjustedOrdinary)`), remainder to LTCG income; taxable ordinary = max(0, adjustedOrdinary − used); taxable LTCG income = max(0, adjustedLTCG − remaining deduction).
- Federal income tax: progressive over ordinary brackets (loop summing `min(taxable, max) − min` × rate). Reports `federalIncomeTaxAmount`, `effectiveFederalIncomeTaxRate = tax / totalIncome`, `topMarginalFederalIncomeTaxRate`, and the bracket list.
- Capital gains tax with **bracket stacking** (IRC §1(h)): total taxable = ordinary + gains; for each CG bracket, income in bracket minus ordinary income occupying that bracket = gains taxed at that rate. Reports amount, `effectiveCapitalGainsTaxRate = tax / adjustedIncomeTaxedAsCapitalGains`, top marginal CG rate, bracket list.
- NIIT: `otherInvestmentIncome = max(0, dividends + interest − capitalLossDeduction)`; `netInvestmentIncome = realizedGains + otherInvestmentIncome`; `incomeSubjectToNiit = min(NII, max(0, AGI − threshold))`; `niit = 3.8% × that`.
- Early withdrawal penalties: `10% × early401kAndIra + 20% × earlyHSA + 10% × earlyRothEarnings`.
- Total tax liability (excl. FICA) = federal income + capital gains + NIIT + penalties. `difference = liability − annualIncomesData.totalAmountWithheld` → `totalTaxesDue` if > 0, `totalTaxesRefund = |difference|` if < 0. FICA is computed inside `IncomesProcessor` (7.65% of wage income) and is **not** part of taxes due/refund (already deducted from cash).
- Output `TaxesData`: `federalIncomeTaxes`, `capitalGainsTaxes`, `niit`, `earlyWithdrawalPenalties`, `socialSecurityTaxes` (taxable SS, max %, actual %, provisional income), `incomeSources` (all the intermediates above incl. `earlyWithdrawals {rothEarnings, '401kAndIra', hsa}`), `totalTaxesDue`, `totalTaxesRefund`, `totalTaxableIncome = taxableOrdinary + taxableLTCG`, `adjustments { taxDeductibleContributions, capitalLossDeduction, section121Exclusion }`, `deductions { standardDeduction }`.

**Tax settlement & convergence (`settleTaxes`)**
1. `taxProcessor.saveCarryoverSnapshot()` (so the year's capital-loss carryover starts from prior year's value each iteration).
2. Compute taxes; `processTaxes(portfolioData, {totalTaxesDue, totalTaxesRefund})`: a refund is fed through `processContributions(refund, null)` (subject to contribution rules; leftover becomes discretionary expense or extra savings); taxes due are withdrawn via `processWithdrawals(−taxesDue)` (withdrawal waterfall can realize more gains / create taxable income, and can create a shortfall).
3. If taxes due > 0, iterate up to 10 times: restore carryover snapshot, recompute taxes on the updated portfolio, `remainingTaxesDue = newTotalDue − totalPaid`; stop when `|remaining| < TAX_CONVERGENCE_THRESHOLD (1 dollar)`; otherwise withdraw `remainingTaxesDue` more and repeat.
4. Returned `discretionaryExpense` (from refund surplus, spend-mode) is added to the year's expenses after tax settlement.
Small residuals (<$1) are rounded to 0 for display (`roundNearZero`).

### 3.7 Incomes (`incomes.ts`)

- Disabled incomes are dropped at construction.
- Active check: start satisfied AND end not passed. Start: `customAge` → age ≥; `customDate` → simDate ≥ 1st of month; `now` → true; `atRetirement` → phase is retirement; `atLifeExpectancy` → false. End (if present): `customAge` → age ≤; `customDate` → simDate ≤; `now` → false; `atRetirement` → phase ≠ retirement; `atLifeExpectancy` → true.
- Frequency → times per year: yearly 1, oneTime 1 (only once), quarterly 4, monthly 12, biweekly 26, weekly 52. Monthly share = timesPerYear/12 (oneTime = 1 in its month).
- Annual amount = `amount × timesPerYear`. Growth: applied **once per simulation year** (when `floor(year)` changes), `annualAmount *= 1 + growthRate/100`; clamped to `growthLimit` (min for positive growth, max for negative growth); stored back as `amount = max(annualAmount / timesPerYear, 0)`. Growth is real (in today's dollars).
- Monthly `income = max((annualAmount/timesPerYear) × timesPerMonth, 0)`.
- Treatment by type:
  - `wage`: `amountWithheld = income × withholding%`; `ficaTax = income × 7.65%` (6.2% SS + 1.45% Medicare; **no wage-base cap and no additional 0.9% Medicare tax**).
  - `socialSecurity`: `amountWithheld = income × withholding%`; `socialSecurityIncome = income`.
  - `exempt`: `taxFreeIncome = income`.
  - default (should not occur; selfEmployment/pension blocked).
- `incomeAfterPayrollDeductions = income − amountWithheld − ficaTax`.
- Annual aggregation: sums totals and each per-income field.

### 3.8 Expenses (`expenses.ts`)

Same frequency/growth/timeframe mechanics as income (no tax handling). Annual aggregation: `totalExpenses` + per-expense. `processDiscretionaryExpense` injects/accumulates the "Extra Spending" pseudo-expense into the latest month and current annual data.

### 3.9 Contribution rules & employer match (`contribution-rules.ts`, `portfolio.ts`)

- Rules are filtered (enabled) and sorted ascending by `rank` each month.
- Only applied when monthly net cash flow > 0. First, surplus repays `outstandingShortfall`: `shortfallRepaid = min(netCashFlow, outstandingShortfall)`; remaining is contributed.
- For each rule in rank order while `remainingToContribute > 0`:
  - `remainingToMaxBalance = max(0, maxBalance − account.balance)` (∞ if no max).
  - `maxContribution = min(remainingToMaxBalance, remainingToContribute, remainingAccountTypeLimit, incomeLimit)`.
  - `desiredContribution`: dollarAmount → `max(0, dollarAmount − YTD employee for this rule)`; percentRemaining → `remainingToContribute × pct`; unlimited → ∞.
  - `contributionAmount = min(desired, max)`.
  - `employerMatchAmount` = if rule has `employerMatch`: `min(contributionAmount, max(0, employerMatch − YTD employer match for this rule))` — i.e. dollar-for-dollar up to the specified annual dollar cap (no match-rate formula).
  - Account type limit (`calculateRemainingAccountTypeLimit`): if `enableMegaBackdoorRoth` and account is Roth 401k/403b: remaining 415(c) limit = `section415c(age) − (employee + employer across shared 401k/403b/Roth group)`; else `annualContributionLimit(limitKey, age) − employee YTD across the shared group`. Shared 401k/403b/Roth group; shared ira/Roth ira group; hsa alone.
  - Income limit: if rule has `incomeId`: `max(0, that income's income this month(?) annual data − employee YTD attributed to that income)`. (In `calculateIncomeLimit` the `incomesData` passed is the monthly `IncomesProcessor` result of the same month for the monthly pass, so acting as a monthly income cap; `ContributionTracker.resetMonthly()` clears per-income YTD each month while `resetYTD()` clears everything each simulation year.) (check on monthly/annual semantics — the code resets `employeeByIncome` monthly and `employeeByType`/`rule YTD` yearly.)
- Funding: `contributeToAccount` applies `applyContribution(contributionAmount, 'self', allocation)` and, if match > 0, `applyContribution(match, 'employer', allocation)`. Contributions are allocated across stocks/bonds toward the target allocation (see §3.11).
- If surplus remains after all rules:
  - base rule `spend` → the leftover becomes a discretionary expense for the month (reduces recorded savings; recorded under "Extra Spending").
  - base rule `save` → leftover goes into an auto-created hidden `savings` account named "Extra Savings" (id `54593a0d-7b4f-489d-a5bd-42500afba532`, cash allocation), added to the portfolio on first use; it then appears in charts/tables as an account.
- Contribution rule dialog fields: To Account, From Income (optional; "Any income"), Type (Dollar Amount / % Remaining / Unlimited), Dollar Amount, % Remaining, Maximum Balance (optional), Employer Match (optional), "Enable mega-backdoor Roth" (only shown for Roth 401k/403b).

### 3.10 Withdrawal / drawdown order, shortfall, RMDs (`portfolio.ts`, `account.ts`)

- Only when monthly net cash flow < 0: `remainingToWithdraw = |netCashFlow|`.
- Withdrawal order by age (**not user-configurable** despite roadmap):
  - **age < 59.5**: savings → taxableBrokerage → Roth 401k (contributions only) → Roth 403b (contributions only) → Roth IRA (contributions only) → 401k → 403b → ira → Roth 401k (rest) → Roth 403b (rest) → Roth IRA (rest) → hsa.
  - **age ≥ 59.5**: savings → 401k → 403b → ira → taxableBrokerage → Roth 401k → Roth 403b → Roth IRA → hsa.
- Within each type, accounts are iterated in insertion order (object values order of `accounts`).
- Per account: `maxWithdrawable = balance`, capped at `contributionBasis` for Roth "contributionsOnly" step. Withdraw `min(remaining, maxWithdrawable)`.
- Account withdrawal mechanics:
  - `SavingsAccount`: balance −= amount; no gains.
  - `InvestmentAccount.applyWithdrawalShared`: splits into bond/stock portions using `withdrawalAllocation` (pro-rata to size); `bondWithdrawal = min(amount × alloc.bonds, currentBonds)`, floored at `amount − currentStocks`; balance = max(0, balance − amount); `currPercentBonds` updated; if withdrawal type `'rmd'` → `cumulativeRmds += amount`.
  - `TaxableBrokerageAccount`: **pro-rata cost basis**: `basisProportion = costBasis / balance`; `basisWithdrawn = min(amount × basisProportion, costBasis)`; `realizedGains = amount − basisWithdrawn`; reduces costBasis; tracks cumulative realized gains; `earningsWithdrawn = 0`.
  - `TaxDeferredAccount`: no gains, no basis; all `contributions`/`withdrawals` flow to tax-deferred income (see taxes).
  - `TaxFreeAccount` (Roth): withdrawals consume `contributionBasis` first (tax/penalty-free), remainder is `earningsWithdrawn` (taxable + 10% penalty if age < 59.5).
- Any amount that cannot be withdrawn is a **shortfall**: `shortfall = remainingToWithdraw`, added to `outstandingShortfall` (carried forward; repaid automatically from future monthly surplus before contributions). Shortfall is also a "failure" signal for success metrics and is charted/table-listed.
- **RMDs**: processed at the start of each simulation year when `age ≥ rmdAge` (73, or 75 if born ≥1960). For every account with `getHasRMDs()` (ira, 401k, 403b — NOT hsa, NOT Roth, NOT savings/taxable), if balance > 0: `rmdAmount = balance / uniformLifetimeMap[min(floor(age),120)]` (IRS Uniform Lifetime Table ages 72–120: 72→27.4, 73→26.5, 74→25.5, 75→24.6 …). Withdrawal type `'rmd'` (counts in `rmds`, `withdrawals`, taxed as ordinary income). Total RMD is deposited into an auto-created hidden `savings` account named "RMD Savings" (id `d7288042-1f83-4e50-9a6a-b1ef7a6191cc`), added on first positive RMD. There is **no RMD shortfall/penalty modelling** (no 25%/10% excise).
- **Glide path rebalancing** (`processRebalance`): runs each month after contributions/withdrawals when `glidePath.enabled`. Target allocation = linear interpolation between initial weighted allocation and `{stocks: 1 − targetBondAllocation%, bonds: targetBondAllocation%, cash: 0}`; progress = elapsed fraction of age span (customAge) or date span (customDate) from simulation start to glide-path end, clamped 0..1. Computes stocksExcess / bondsExcess vs target of total value; rebalances in order 401k → 403b → ira → hsa → Roth 401k → Roth 403b → Roth IRA → taxableBrokerage (tax-advantaged first), each `InvestmentAccount.applyRebalance(stocksExcess, bondsExcess)` sells up to the excess in stocks/bonds alternately (sells stocks to buy bonds; updates `currPercentBonds`); taxable brokerage rebalancing realizes proportional gains and adds them back to costBasis. Stop when both excesses < $1. `rebalanceOccurred` is reported.
- Extra/RMD savings accounts and their contributions/withdrawals are included in `perAccountData`, charts and tables (they have stable ids; names "Extra Savings", "RMD Savings").

### 3.11 Allocation of contributions/withdrawals

- `getTargetAssetAllocation()`: glide-path interpolation (see above); default 60/40 stocks/bonds if initial allocation is null.
- `getAllocationForContribution(amount)`: compute dollar "needs" per class given current asset values and post-contribution target; normalize needs into percents (if no needs → target allocation).
- `getAllocationForWithdrawal(amount)`: compute excesses vs post-withdrawal target; normalize excesses into percents (if none → target allocation).
- Account-level asset split: savings = 100% cash; investment accounts = `currPercentBonds` bonds / rest stocks (no cash slice).

### 3.12 Debts (`debts.ts`)

- Disabled debts skipped. A debt becomes active once its `startDate` is reached (`now` → immediately; `customAge` age ≥; `customDate` date ≥ 1st of month; `atRetirement` phase retirement; `atLifeExpectancy` never) and until `balance ≤ 0`.
- On the first active month the unpaid starting balance is reported as `unsecuredDebtIncurred` (`incurUnsecuredDebt`).
- Monthly real interest (`calculateMonthlyInterest`) uses the Fisher equation, `interest` may be negative when inflation > APR:
  - simple: `interest = principal × ((1 + APR/12) / (1 + monthlyInflation) − 1)` — computed on `principal` only.
  - compound: periods/year = 365 (daily) or 12 (monthly); `periodsPerMonth = periodsPerYear/12`; `periodicInflation = (1+monthlyInflation)^(1/periodsPerMonth) − 1`; `periodicRate = (1 + APR/periodsPerYear)/(1 + periodicInflation) − 1`; `interest = balance × (1 + periodicRate)^periodsPerMonth − balance`.
- Payment due = `min(monthlyPayment, balance + interest)` (never overpays). Monthly payment is nominal and is **deflated each month**: `monthlyPayment /= (1 + monthlyInflation)` (real purchasing power lost).
- `applyPayment`:
  - simple: payment pays current interest → prior unpaid interest (`max(0, balance − principal)`) → principal; `balance = principal + unpaid prior interest + unpaid current interest`.
  - compound: if payment ≥ interest → reduce balance by (payment − interest) floored at 0; else unpaid interest capitalizes into balance.
- Reported per debt: balance, payment, interest, principalPaid = max(0, payment − interest), unpaidInterest = max(0, interest − payment), debtPaydown = payment − interest, isPaidOff. Aggregates: totalDebtBalance (all debts incl. inactive, `debts.getTotalBalance`), totalPayment, totalInterest, totalPrincipalPaid, totalUnpaidInterest, totalDebtPaydown, totalUnsecuredDebtIncurred. Debts data is snapshotted monthly with flow fields summed annually (balance from last month).

### 3.13 Physical assets (`physical-assets.ts`)

- Lifecycle: `pending` (purchaseDate ≠ now) → `owned` → `sold`. Already owned when `purchaseDate.type === 'now'` (no purchase outlay; secured debt counted as already incurred).
- Each month:
  1. Purchases: assets whose purchase date is reached transition to owned; `purchaseOutlay = downPayment` (loan) or `purchasePrice` (cash); `purchaseMarketValue = marketValue` at purchase. Purchase outlay is part of net cash flow (can force withdrawals).
  2. Owned assets: `securedDebtIncurred` (once, the starting loanBalance) is reported; monthly appreciation (real) `monthlyRate = (1 + appreciationRate)^(1/12) − 1`, `appreciation = marketValue × monthlyRate`, added to market value; loan payment/interest using the same Fisher/fisher-deflated-payment logic as debts (simple interest on **loanPrincipal**): interest = `loanPrincipal × ((1 + APR/12)/(1 + monthlyInflation) − 1)`; payment due = `min(monthlyLoanPayment, loanBalance + interest)`; payment split interest → prior unpaid interest → principal; `loanBalance = loanPrincipal + unpaidInterest`; `monthlyLoanPayment /= (1 + monthlyInflation)`.
  3. Sales: assets whose sale date is reached: `saleMarketValue = marketValue`, `debtPayoff = loanBalance`, `saleProceeds = marketValue − loanBalance`, `realizedGains = marketValue − purchasePrice`; ownership → sold; proceeds enter net cash flow. `getMarketValue/getLoanBalance/getEquity` return 0 unless owned (equity = max(0, MV − loan)).
- Per-asset output: id, name, assetType, marketValue, loanBalance, equity, paymentType (loan/cash), appreciation, loanPayment, original purchase outlay/market value, saleProceeds, saleMarketValue, realizedGains, interest, principalPaid, unpaidInterest, debtPaydown, securedDebtIncurred, debtPayoff, isSold. Totals mirror these + `totalMarketValue`, `totalLoanBalance`, `totalEquity`.

### 3.14 Phases (`phase.ts`)

- `PhaseName = 'accumulation' | 'retirement'` (no explicit `bankrupt` phase in the engine; UI derives "bankrupt" from portfolio ≤ $0.10).
- `fixedAge`: retirement once `age ≥ retirementAge`.
- `swrTarget`: sticky — once retirement is reached it never reverts. Before that: retirement iff `meanAnnualExpenses + meanAnnualDebtPayments < totalPortfolioValue × SWR%`, where means are over the accumulated `annualData.expenses` and (`annualData.debts.totalPayment` + `annualData.physicalAssets.totalLoanPayment`) years; with no expense years yet → accumulation. Phase is evaluated at the end of each simulation year (after taxes/expenses) and stored on the data point; it drives income/expense `atRetirement` timepoints, `atRetirement` debt starts, and historical retirement-start-year resets.

### 3.15 Real vs nominal dollars

- Everything is simulated in **real** (today's) dollars: market assumptions are nominal inputs converted to real returns with Fisher; income/expense growth rates are real; physical-asset appreciation is real; debts and loan payments are deflated monthly by inflation (so their burden shrinks in real terms); tax brackets, standard deduction, IRS limits, SS thresholds are fixed nominal 2026 numbers applied to real-dollar incomes (i.e. no bracket inflation indexing across the projection — a modelling simplification).
- All outputs (portfolio, income, taxes, charts, tables, metrics) are in real dollars. There is no UI toggle for nominal/real; the only nominal→real conversion shown is the "x.x% real" hints in the Expected Returns drawer.

### 3.16 Cash-flow / surplus handling summary

Monthly net cash flow = after-payroll income + asset sale proceeds − expenses − (debt payments + physical-asset loan payments) − asset purchase outlays.
- Positive → repay outstanding shortfall first, then contribution waterfall (rank order, IRS limits, employer match, income limits, max balance), then leftover: spend (discretionary expense) or save (hidden "Extra Savings" account).
- Negative → withdrawal waterfall by age (see §3.10); unfunded remainder → shortfall (carried forward, repaid from future surplus).
- Year end: taxes settled iteratively; refund → contribution waterfall (extra savings/discretionary spending); additional tax due → extra withdrawals.
- `getCashFlowData` derived view: `surplusDeficit = totalIncome − totalExpenses − totalTaxesAndPenalties − totalDebtPayments`; `netCashFlow = totalIncome + amountLiquidated + assetSaleProceeds − totalExpenses − totalTaxesAndPenalties − totalDebtPayments − amountInvested − assetPurchaseOutlay` (rounded near zero); `savingsRate = max(0, (surplusDeficit + employerMatch) / (totalIncome + employerMatch − totalTaxesAndPenalties))` (null if denominator ≤ 0); `withdrawalRate = annualWithdrawals / beginningOfYearPortfolio` where beginning value is reconstructed as `endValue − (returns + contributions − withdrawals)`.

---

## 4. Simulation modes, analyzers & metrics

### 4.1 Modes

`simulationModes` (enum in `simulator-store.ts`, used in settings schema):

| Mode | Engine | Runs | Returns source |
|---|---|---|---|
| `fixedReturns` | `FinancialSimulationEngine` + `FixedReturnsProvider` | 1 | Constant user nominal assumptions |
| `stochasticReturns` | same engine + `StochasticReturnsProvider(seed)` | 1 | Correlated random (seed) |
| `historicalReturns` | same engine + `LcgHistoricalBacktestReturnsProvider(seed, startOverride, retirementStartOverride)` | 1 | Actual historical sequence from one start year |
| `monteCarloStochasticReturns` | `MonteCarloSimulationEngine` | **500** | Stochastic per-run seed |
| `monteCarloHistoricalReturns` | `LcgHistoricalBacktestSimulationEngine` | **500** | Historical sequence from random start year per run |

### 4.2 Seeding & run orchestration

- Settings hold one `simulationSeed` (1–99999, default 9521). UI "Regenerate Simulation" button picks `Math.floor(Math.random() * 1000)` as new seed (hidden for `fixedReturns`).
- Single simulations: seed = settings seed (or a seed override from quick-percentile / table selection). Historical overrides are ignored when a seed override is used.
- Monte Carlo (in `useMultiSimulationResult`): 500 runs split into **50 chunks of 10**; chunk `i` uses `seed = simulationSeed + i * 9973`; a chunk of `size` runs with `MonteCarloSimulationEngine.runMonteCarloSimulation(size)` which uses run seeds `baseSeed + j * 1009` (prime spacing "avoids seed correlation"). Chunks are distributed across a worker pool of `max(1, hardwareConcurrency − 1)` workers (Comlink, warm workers reused for 60 s idle); each worker sends partial `MultiSimulationResult`s directly to the merge worker over a MessageChannel; progress ticks go to the main thread (`completedSimulations`).
- Results are cached in the merge worker keyed by a UUID handle; the UI keys on `JSON.stringify(inputs)` + `planId` + mode via SWR, so any input edit reruns all simulations. Cancelled runs are terminated (a new run supersedes/cancels the previous).
- Re-run on server/Convex: key metrics + single simulation result are stored transiently in the Zustand store (`cachedKeyMetrics`, `cachedSimulationResult`) for AI chat/insights context; insights also persist the result passed to `insights.generate`.

### 4.3 Historical backtest methodology

- Uniform random start year over the dataset range (1928–2024, 97 years) when no override; years advance chronologically year by year; wrap back to 1928 when the dataset end is passed (multiple passes possible for long horizons). Overrides allowed: simulation start year and retirement start year (scenario tooling for sequence-of-returns risk, e.g. start retirement in 1929 or 2008).
- Returns: NYU real annual returns (S&P 500 total return, 10-yr Treasury, 3-mo T-bill) and CPI inflation. Yields: Shiller dividend yield (Dec) and GS10 (Dec). Cash nominal yield derived: `(1 + realCash) × (1 + inflation) − 1`.
- `context.historicalRanges` records the calendar spans used; `getHistoricalYear` maps simulation year index → historical calendar year for display in the "Historical Year" table column.

### 4.4 Statistics (`StatsUtils`)

- Percentiles: index = `floor(p/100 × N)` clamped to last element over sorted arrays — p10, p25, p50, p75, p90.
- mean (returns −1 for empty), sample standard deviation (n−1), min/max, normalize to 0..1 with optional invert, `getRange`.
- `MultiSimulationAnalysis = { success: number (0..1), results: Percentiles<{seed, result}> }`.
- **Multi-simulation success** (analyzer): a run is successful iff its final data point has `portfolio.totalValue > 0.1` **and** final phase is `retirement`. (The per-row table "success" uses `retirementAge !== null && final > 0.1`, without the phase condition — slight inconsistency worth noting.)
- **Single-simulation key-metric success**: `retirementAge !== null && finalPortfolio > 0.1 && no shortfall in any year` (0 or 1).
- **Multi key metrics**: success = mean of per-run successes; retirement/bankruptcy age & years, portfolioAtRetirement, finalPortfolio, lifetime taxes, progressToRetirement as means over non-null values; plus `chanceOfRetirement` = fraction of runs with a retirement age, `chanceOfBankruptcy` = fraction with a bankruptcy age, and min/max retirement ages and bankruptcy ages.
- Sorting runs (`MonteCarloSortMode`) — score = normalized metric: `finalPortfolioValue` (last totalValue, normal 0..1), `retirementAge` (normalized **inverted** so earlier retirement ranks higher), `bankruptcyAge` (normalized with fallback 1, no inversion), `meanStockReturn`, `earlyRetirementStockReturn`. Sort ascending by score; user sort mode selects which metric (weight 1, others 0). The sorted order defines percentile positions (so "P50" is the median by the chosen sort criterion).
- Milestones (`getMilestonesData`): first year phase is retirement → `retirementAge = floor(age)`, `yearsToRetirement = retirementAge − floor(startAge)`; first year `totalValue ≤ 0.1` → `bankruptcyAge`, `yearsToBankruptcy`. Treated as bankruptcy threshold ($0.10 residual tolerance).
- Returns statistics (`getMeanReturnsData`): geometric mean of annual stock/bond/cash real return and inflation over years 1..n (data point 0 excluded), min/max annual stock return, and `earlyRetirementStockReturn` = geometric mean of stock returns in the 5 years **after** retirement age (`retirementAge < age < retirementAge + 5`) — used as a SORR measure.
- Phase distribution per year (`getPercentInPhaseForYear`): counts runs where `totalValue ≤ 0.1` as "bankrupt" (checked first), else phase null/accumulation → accumulation, phase retirement → retirement; returns counts and percentages.

---

## 5. Outputs & analytics

### 5.1 Single-simulation key metric cards (`simulation-metrics.tsx`)

Cards shown above results: **Success** (Yes!/No/percentage; colour thresholds ≥80% green, ≥60% blue, ≥40% yellow, ≥20% pink, else red), **Progress to Retirement** (ring widget, `min(initialPortfolio/portfolioAtRetirement, 1)`), **Retirement Age**, **Bankruptcy Age**, **Lifetime Taxes** (hidden below 2xl), **Retirement Portfolio** (portfolioAtRetirement), **Final Portfolio**. Multi-simulation prefixes names with "Mean ". Null ages display "∞"; missing portfolio "N/A"; currency compact formatting ($K/$M/$B via `formatNumber`).

### 5.2 Chart cards & selectable data views

Single simulation has, per results category, a line/area chart card and a bar chart card, each with a data-view `<select>` (plus optional "By Account / By Physical Asset / By Debt / By Income / By Expense" custom series picks):

- **Net Worth** — area chart (title "Net Worth", subtitle "Time Series") + pie chart; selectable views: Net Worth (`netWorth`), Net Worth Change (`netWorthChange`), Investment Portfolio group: Asset Class (`assetClass`), Tax Category (`taxCategory`), Net Portfolio Change (`netPortfolioChange`); Physical Assets group: Asset Equity (`assetEquity`), Net Asset Change (`netAssetChange`); Debts group: Debt Balance (`debts`), Net Debt Reduction (`netDebtReduction`); By Account (each account), By Physical Asset, By Debt. Pie chart shows a single value breakdown (`dataKey="value"`) with active-shape highlight. Default view: `taxCategory`.
- **Cash Flow** — line + bar; views: Cash Flow (`cashFlow`), Surplus/Deficit (`surplusDeficit`), Incomes (`incomes`), Expenses (`expenses`), Savings Rate (`savingsRate`), By Income, By Expense, By Debt. Default `surplusDeficit`. Line chart supports sign-stacked areas with a y=0 reference line; age reference lines for retirement age and selected age (gated by `showReferenceLines` preference).
- **Taxes** — line + bar; views: Tax Amounts group: Annual Taxes (`annualAmounts`), Cumulative Taxes (`cumulativeAmounts`), Adjustments & Deductions (`adjustmentsAndDeductions`); Tax Rates: Top Marginal Rates (`marginalRates`), Effective Rates (`effectiveRates`); Income Calculations: Adjusted Gross Income (`adjustedGrossIncome`), Taxable Income (`taxableIncome`); Income Sources: Ordinary Income (`ordinaryIncome`), Capital Gains & Dividends (`capitalGainsAndDividends`), Investment Income (`investmentIncome`), Retirement Distributions (`retirementDistributions`), Tax-Free Income (`taxFreeIncome`); Issues & Penalties: Early Withdrawal Penalties (`earlyWithdrawalPenalties`); Social Security: Social Security Income (`socialSecurityIncome`), Taxable % of Social Security (`socialSecurityTaxablePercentage`). Default `annualAmounts`. Reference-line modes: taxable-income overlays `marginalFederalIncomeTaxRates` | `marginalCapitalGainsTaxRates` | `hideReferenceLines`; AGI overlays `niitThreshold` | `hideReferenceLines`.
- **Returns** — line + bar; views: Return Rates: Real Annual Rates (`rates`), Real CAGR (`cagr`); Return Amounts: Annual Gains (`annualAmounts`), Cumulative Gains (`cumulativeAmounts`), Tax Category (`taxCategory`); Appreciation Amounts: Asset Appreciation (`appreciation`); By Account; By Physical Asset. Default `rates`. Data per year: real stock/bond/cash return rates, inflation rate, real CAGRs (running geometric), annual/cumulative gains by asset class and by tax category, annual/cumulative physical-asset appreciation, per-account returns, per-asset appreciation.
- **Contributions** — line + bar; views: Tax Category (`taxCategory`), Annual Contributions (`annualAmounts`), Cumulative Contributions (`cumulativeAmounts`), Employer Match (`employerMatch`), Shortfall Repaid (`shortfall`), By Account. Default `taxCategory`. Data: annual/cumulative totals & stock/bond/cash splits, annual/cumulative employer match, by-tax-category amounts (cashSavings/taxable/taxDeferred/taxFree), per-account data, annual shortfall repaid, outstanding shortfall.
- **Withdrawals** — line + bar; views: Tax Category (`taxCategory`), Annual Withdrawals (`annualAmounts`), Cumulative Withdrawals (`cumulativeAmounts`), Required Minimum Distributions (`requiredMinimumDistributions`), Withdrawal Rate (`withdrawalRate`); Taxable Brokerage group: Realized Gains (`realizedGains`); Issues & Penalties group: Early Withdrawals (`earlyWithdrawals`), Shortfall (`shortfall`); By Account. Default `taxCategory`. Line chart additionally draws an RMD reference line at the year's `rmdAge` (x axis age ≥ rmdAge annotated); data includes rmdAge, annual/cumulative RMDs, Roth earnings withdrawals, early withdrawals, realized gains, withdrawal rate, annual shortfall, outstanding shortfall, per-account data.
- Shared chart controls: chart time frame dropdown (10/20/30 years or full plan — slices the first N data points of the chart series) for both single and Monte Carlo results; reference-lines preference is global (`preferences.showReferenceLines`, default true).
- Chart x-axis: age (integer floor). Chart tick interval hook aims for ~12 labels.

### 5.3 Single-simulation tables (table type: per category)

One table per category with all row columns selectable through a column formatter; years are row index 0..n. All single-simulation tables include `year`, `age`, `phaseName` (capitalized), and `historicalYear` (only in historical mode; else null).

- **Net Worth table columns**: totalPortfolioValue, annualReturns, annualContributions, annualWithdrawals, netPortfolioChange, stockHoldings, bondHoldings, cashHoldings, taxableValue, taxDeferredValue, taxFreeValue, cashSavings, assetValue, assetEquity, securedDebtBalance, unsecuredDebtBalance, totalDebtBalance, netWorth, annualAssetAppreciation, annualPurchasedAssetValue, annualSoldAssetValue, netAssetChange, annualDebtIncurred, annualDebtPaydown, annualDebtPayoff, netDebtReduction, netWorthChange (netPortfolioChange + netAssetChange + netDebtReduction). Row 0 shows only snapshot values (flows null). `netWorth = portfolio.totalValue + assetMarketValue − (securedDebt + unsecuredDebt)`.
- **Cash Flow table columns**: earnedIncome, employerMatch, socialSecurityIncome, taxFreeIncome, federalIncomeTax, ficaTax, capitalGainsTax, niit, earlyWithdrawalPenalties, totalTaxesAndPenalties, expenses, debtPayments, surplusDeficit, amountInvested (stock+bond contributions − employer match), amountLiquidated (stock+bond withdrawals), assetPurchaseOutlay, assetSaleProceeds, netCashFlow, savingsRate.
- **Taxes table columns**: grossIncome, adjustedGrossIncome, taxableIncome, earnedIncome, annualFicaTax, cumulativeFicaTax, taxableRetirementDistributions, taxableInterestIncome, annualFederalIncomeTax, cumulativeFederalIncomeTax, effectiveFederalIncomeTaxRate, topMarginalFederalIncomeTaxRate, socialSecurityIncome, taxableSocialSecurityIncome, provisionalIncome, maxTaxablePercentage, actualTaxablePercentage, realizedGains, taxableDividendIncome, annualCapitalGainsTax, cumulativeCapitalGainsTax, effectiveCapitalGainsTaxRate, topMarginalCapitalGainsTaxRate, netInvestmentIncome, incomeSubjectToNiit, annualNiit, cumulativeNiit, annualEarlyWithdrawalPenalties, cumulativeEarlyWithdrawalPenalties, annualTotalTaxesAndPenalties, cumulativeTotalTaxesAndPenalties, taxFreeIncome, taxDeductibleContributions, standardDeduction, capitalLossDeduction.
- **Returns table columns**: totalAnnualGains, totalCumulativeGains, taxableGains, taxDeferredGains, taxFreeGains, cashSavingsGains, stockReturnRate (Real), stockCagr (Real), stockHoldings, annualStockGain, cumulativeStockGain, bondReturnRate, bondCagr, bondHoldings, annualBondGain, cumulativeBondGain, cashReturnRate, cashCagr, cashHoldings, annualCashGain, cumulativeCashGain, inflationRate, annualAssetAppreciation, cumulativeAssetAppreciation.
- **Contributions table columns**: annualContributions, cumulativeContributions, stockContributions, bondContributions, cashContributions, taxableContributions, taxDeferredContributions, taxFreeContributions, cashSavingsContributions, annualEmployerMatch, cumulativeEmployerMatch, totalPortfolioValue, surplusDeficit, savingsRate, annualShortfallRepaid, outstandingShortfall.
- **Withdrawals table columns**: annualWithdrawals, cumulativeWithdrawals, stockWithdrawals, bondWithdrawals, cashWithdrawals, taxableWithdrawals, taxDeferredWithdrawals, taxFreeWithdrawals, cashSavingsWithdrawals, annualRealizedGains, cumulativeRealizedGains, annualRequiredMinimumDistributions, cumulativeRequiredMinimumDistributions, annualEarlyWithdrawals, cumulativeEarlyWithdrawals, annualRothEarningsWithdrawals, cumulativeRothEarningsWithdrawals, totalPortfolioValue, surplusDeficit, withdrawalRate, annualShortfall, outstandingShortfall.
- Column formats: `number | currency | percentage | string | historicalRanges`.

### 5.4 Single-simulation data list (selected age)

Clicking an age on a chart (or selecting via state) shows a data-list panel (`single-simulation-data-list-section.tsx`) break-down of the chosen year for the active category (net worth, cash flow, taxes, returns, contributions or withdrawals: income/expense items, tax lines, account values, debt and asset lines, contribution/withdrawal items, shortfall etc.). Selection is shared with charts (`selectedAge` from `useResultsState`, initialised to startAge).

### 5.5 Multi-simulation (Monte Carlo) outputs

- **Portfolio charts**: fan/percentile area chart (mean, min, max, stdDev, p10/p25/p50/p75/p90 portfolio value per age) + bar chart for the selected age (distribution at that age).
- **Phases charts**: phase distribution area + bar per age: percentAccumulation / percentRetirement / percentBankrupt with counts, plus chanceOfRetirement, chanceOfBankruptcy, mean/min/max years and ages to retirement and bankruptcy (repeated per point for tooltip/reference).
- Multi-simulation data list for selected age (`multi-simulation-data-list-section`).
- **Tables** (table-type toggle "All Simulations" | "Yearly Results"):
  - All Simulations (one row per run): seed, success, retirementAge, bankruptcyAge, finalPhaseName, finalPortfolioValue, minStockReturn, maxStockReturn, meanStockReturn, "Mean Early Retirement Stock Return (SORR)", meanBondReturn, meanCashReturn, meanInflationRate, lifetimeFederalIncomeTax, lifetimeFicaTax, lifetimeCapitalGainsTax, lifetimeNiit, lifetimeEarlyWithdrawalPenalties, lifetimeTaxesAndPenalties, lifetimeReturns, lifetimeContributions, lifetimeWithdrawals, lifetimeRealizedGains, lifetimeRequiredMinimumDistributions (RMDs), historicalRanges (formatted spans). Rows are clickable → drill down into that full single simulation (seed shown in breadcrumb, Esc/⌘Esc returns).
  - Yearly Results (aggregate): year, age, % Accumulation Phase, % Retirement Phase, % Bankrupt, p10/p25/p50/p75/p90 portfolio value.
- Quick-select percentile control (p10/p25/p50/p75/p90) picks the run at that percentile (per current sort mode) and opens it as a single-simulation drill-down. Default quick percentile p50; sort mode default finalPortfolioValue.
- Table pagination component exists (`src/components/ui/pagination.tsx`).

### 5.6 Other derived/meta analytics

- `getSavingsRate`, `getWithdrawalRate` (as above).
- `getTaxAmountsByType` (federal income, FICA, capital gains, NIIT, total taxes, early penalties, total taxes & penalties).
- `getLifetimeTaxesAndPenalties` (lifetime totals per tax type).
- `getContributionsByTaxCategory`, `getWithdrawalsByTaxCategory`, `getPortfolioValueByTaxCategory`, `getGainsByTaxCategory`, `getHoldingsByAssetClass` (dollar holdings computed from allocation × total value).
- `getAssetsAndLiabilitiesData`: marketValue, equity, securedDebtBalance, unsecuredDebtBalance, debtBalance, netWorth, appreciation, debtIncurred, debtPaydown, purchasedAssetValue, soldAssetValue, debtPayoff, netAssetChange (`appreciation + purchased − sold`), netDebtReduction (`debtPaydown + debtPayoff − debtIncurred`).
- `getMeanReturnsData`, `getMilestonesData`, `getPercentInPhaseForYear` (see §4.4).

---

## 6. UI/UX features, dialogs, screens & workflows

### 6.1 Layout / navigation

- Protected dashboard layout with a collapsible desktop sidebar and mobile sidebar/header; sidebar links: Dashboard, Insights, Compare (coming soon), Help; account dropdown (Settings, Privacy policy, Terms, Sign out). Theme toggle (light/dark/system via `theme-provider` + `mode-toggle`). Cookie banner. User-feedback drawer accessible from headers ("Share Feedback": text 25–1000 chars, stored in Convex `userFeedback`). App logo, PostHog analytics events throughout (posthog.capture on saves, category selects, regenerate, AI chat open, insights generate, etc.).

### 6.2 Dashboard (`/dashboard`)

- **Plans list**: each plan row shows name, status badge derived from a *fixed-returns* projection: "In progress" (missing timeline / accounts / incomes / expenses), "Success" (key metric success) or "Failed"; created date; "Default plan" marker. Actions: **View** (opens simulator), dropdown: **Edit** (rename), **Clone**, **Delete** (guard: can't delete only plan or the default plan), **Set as default**, **Copy JSON** (copies plan data as JSON to clipboard — the export path). "Create" button opens Plan dialog. Plan limit: **maximum 10 plans** (Convex error "Maximum of 10 plans reached").
- **Plan dialog**: Name, "With Template" select — Blank plan; existing plans (clone); Demo Plans group: "Standard Plan" (template1), "Early Retirement Plan" (template2); Import group: "Import from JSON" (textarea "JSON Plan Data" – paste JSON copied from a plan; requires non-empty JSON; name is taken from the dialog; `isDefault`/`name` in JSON are dropped). Importing/cloning strips sync IDs that don't match the user's finances.
- **Onboarding dialog** (`onboarding-dialog.tsx`, shown once; Convex `onboarding.onboardingDialogCompleted`): disclosure sections Dashboard ("Home base & net worth tracking", tip: Create → Demo Plan under With Template), Simulator ("Detailed financial projections", explains Numbers → Results, Ask AI button, Monte Carlo tip, drill-down), Insights ("AI-generated plan analysis"), Resources (source code, self-hosting, Discord).
- **Net worth tracker (`Finances`)**: two lists, Assets and Liabilities (empty-state buttons "Add asset"/"Add liability", tooltip buttons, delete confirmation alerts). Asset dialog fields: name, value, type (14 types with icons), url (http/https), updatedAt; Liability dialog: name, balance, type (7 types), url, updatedAt. Totals and per-item entries can be **synced into a plan**: synced finance IDs appear on simulator accounts/debts/physical assets (select "Sync with NW tracker" in account/savings/debt/physical-asset dialogs; `sync-with-nw-tracker-select.tsx`; `use-linkable-finances`, `use-already-synced-ids`).
- Convex finance functions: getAssets, getLiabilities, upsertAsset, upsertLiability, deleteAsset, deleteLiability, deleteAllAssets, deleteAllLiabilities, deleteAllFinances.

### 6.3 Simulator (`/dashboard/simulator/[planId]`)

**Columns**: Numbers column (inputs) | Results column (outputs). Header per column with buttons. When inputs are incomplete the results column shows a "Prepare Your Simulation" checklist with 5 steps (Set up your timeline; Verify your tax filing status; Add at least one income; Add at least one expense; Add at least one account), each clickable to open its editor; check/cross icons show completion.

**Numbers column sections** (`numbers-column-sections.tsx`):
1. **Incomes** — list + add button; each income has description line (timeframe/growth/tax treatment), dropdown with Edit, Disable/Enable (keeps data, excludes from simulation), Delete, sync badge.
2. **Expenses** — list + add; same dropdown (Edit / Disable-Enable / Delete).
3. **Net Worth** — accounts (Savings and Investment) list, physical assets list, glide path status + "Set Glide Path" dialog; add buttons: account (opens Account or Savings dialog), physical asset; delete confirmations; sync-with-NW-tracker badges.
4. **Contribution Order** — base contribution rule select ("Spend anything left" / "Save anything left"), ordered list of contribution rules (drag/reorder via sortable items; rank), add/edit/delete/disable rules.

**Input dialogs/drawers**:
- **Timeline drawer**: birth month (Combobox Jan–Dec), birth year (Combobox 1925–2025), life expectancy, Retirement Trigger select (Fixed Age / SWR Target), retirement age or safe withdrawal rate; Reset/Save.
- **Tax Settings drawer**: Filing Status select; description "determines your tax rates and standard deduction".
- **Expected Returns drawer**: stock return (with live "x.x% real" hint), dividend yield, bond return (+real), bond yield, cash return (+real), inflation rate; descriptions per field; Reset/Save. (Only *nominal* inputs; real computed via Fisher preview.)
- **Income dialog**: name, "Pre-tax Amount" (placeholder 85,000), frequency (one-time/yearly/quarterly/monthly/biweekly/weekly), Time Frame disclosure (start: now/atRetirement/customDate/customAge with month/year comboboxes or age; end: atRetirement/atLifeExpectancy/customDate/customAge; hidden when one-time), Growth disclosure (growth rate %, "The inflation-adjusted annual growth rate of your income. A rate of 0% assumes income growth will keep up with inflation." + growth limit), Tax Treatment disclosure (Income Type select: Wages & Salary (W-2), Social Security, Tax-Free (gifts, inheritances, etc.), disabled Self-Employment, disabled Pension; withholding % when supported; default wages 20%, SS 0%; SS allowed 0/7/10/12/22). Reset/Save.
- **Expense dialog**: name, Amount (placeholder 50,000), frequency, Time Frame (start now/atRetirement/customDate/customAge; end atRetirement/atLifeExpectancy/customDate/customAge), Growth (rate + limit).
- **Account dialog**: name, account type select (grouped), balance, cost basis (taxable only; tooltip "What you originally paid for your taxable investments. Optional—helps calculate taxes owed when you sell."), contribution basis (Roth only; "sum of your direct contributions (not earnings)… withdrawn without penalty"), percent bonds (placeholder 20%), sync-with-NW-tracker select; delete-in-use protection (`accountsInUse` from contribution rules).
- **Savings dialog**: name, balance, sync-with-NW-tracker.
- **Contribution rule dialog**: To Account, From Income ("Any income" or a specific income), Type (Dollar Amount / % Remaining / Unlimited), Dollar Amount or % Remaining, Maximum Balance (optional), Employer Match (optional), Enable mega-backdoor Roth (Roth 401k/403b only); dynamic visibility of fields.
- **Debt dialog**: name, balance, monthly payment, APR %, interest type (Simple/Compound), compounding frequency (Daily/Monthly, shown for compound), start time (now/atRetirement/customDate/customAge), payoff estimate display ("X yrs, Y mo" / "Never (payment too low)").
- **Physical asset dialog**: name, purchase price, market value (optional), real annual appreciation %, purchase time (Already Owned / At Retirement / Custom Date / Custom Age), sale time (Never Sold / At Retirement / Custom Date / Custom Age), payment method (Paid in Full / Financed), loan balance, monthly payment, APR %, down payment (required for financed future purchase), asset type (Primary Residence / Other), sync selects.
- **Glide path dialog**: "Enable glide path" switch with description "Prioritizes tax-advantaged accounts when possible.", Glide Path End Time (Custom Date: month/year; Custom Age), Target Bond Allocation %.
- Each dialog has Reset/Save with Convex mutation; save errors shown via ErrorMessageCard (ConvexError message) or field validation messages; input validation errors shown inline (`invalid-input-error`, `ErrorMessage`).

**Results column** (`results-column-header.tsx`, `results-sections.tsx`):
- Header title depends on mode: "Results" (fixed), "Results | Seed #9521" (single stochastic/historical), Monte Carlo breadcrumb "Monte Carlo Results › Seed #N" with ⌘/Ctrl+Esc to go back.
- Header icon buttons: **Undo** (⌘Z/Ctrl+Z outside inputs; restores from plan snapshot; up to 10 snapshots; every plan mutation via `patchPlanWithSnapshot`), **Ask AI** (chat drawer; pulsing icon until first opened), **Regenerate Simulation** (random new seed; hidden/disabled for fixedReturns), **Simulation Settings** drawer, **Share Feedback** drawer.
- Single-simulation results: metric cards, category selector (Net Worth / Cash Flow / Taxes / Returns / Contributions / Withdrawals), charts section, data list, data table (table type single), footer disclaimer.
- Multi-simulation results: metric cards (Mean …), category selector (Portfolio / Phases; other categories "Coming soon..."), percentile quick-select, sort-mode dropdown (Final Portfolio Value / Retirement Age / Bankruptcy Age / Mean Stock Return / Early Retirement Stock Return), charts, data list, tables (All Simulations / Yearly Results), footer disclaimer.
- **Simulation Settings drawer**: Simulation Mode (optgroups, per-mode descriptions), Simulation Seed (1–9999 inputs, schema allows to 99999), Historical Start Year / Historical Retirement Start Year (only in `historicalReturns`), "Notable Historical Years" reference card (only in historical modes).
- **AI Chat drawer**: "Ask AI Anything" — conversation list with delete (dropdown: Delete / "Delete now — This cannot be undone."), new chat, messages markdown-rendered from streaming AI, input placeholder "Ask me something about your plan..." / "Reply...", send button; empty state "Your AI Assistant" with checkboxes for what to include: "Inputs & results summary" (implied always sent) and **"Full simulation results"** toggle (`includeSimData`, default true; "Send detailed simulation results to the AI for in-depth analysis. Disabling reduces token usage for general questions."); conversations persisted per plan with title, updatedAt, systemPrompt, includeSimData; per-message usage tokens; loading flags; guard "An AI chat is already in progress."
- **Footer disclaimer** on results (`footer-disclaimer.tsx`).
- **Keyboard shortcuts**: ⌘/Ctrl+Z undo plan change, ⌘/Ctrl+Esc leave drill-down.
- **Mobile/desktop variants**: dedicated `mobile-main-area`/`desktop-main-area` for dashboard, simulator, insights; secondary column area for desktop.

### 6.4 Insights (`/dashboard/insights`)

- Plan selector (list of plans incl. default badge; requires calculation-ready plan), paginated list of generated insights (per plan, newest first), "Generate insights" empty state + Generate dialog: optional "Supplemental prompt" (max 250 chars, placeholder "What's the impact of taking a lower-paying job I'd enjoy more?"), disclaimer "AI insights are for educational purposes only and do not provide professional financial advice.", Generate/Generating… button. Streamed markdown output (`ai-output.tsx`), regenerate, delete, usage tokens stored. Convex: `canUseInsights`, `list`, `getCountOfInsights`, `generate`, internal `setContent`, `setUsage`, `setIsLoading`; guard "An AI insight is already in progress".
- Insights system prompt built from plan data, key metrics, simulation result, and optional user prompt (`getInsightsSystemPrompt`).
- Limits (hosted): AI features require Pro subscription (`canUseAIFeatures`); self-hosted bypasses (`SELF_HOSTED=true` → admin). Rate limits via Convex rate limiter: daily AI cost $1.00 (micro-dollar cost model: uncached input 1.75 $/Mtok, cached input 0.175, output 14.0), weekly $2.50 during trial / monthly $5.00 for active subscription, and **max 3 insights per day**. Stripe subscription states active/trialing; admin type.
- Model: Azure OpenAI — chat uses `gpt-5.2-chat`, insights uses `gpt-5.2`, streaming with usage; `convex/use_openai.ts`: `streamChat`, `streamInsights`.
- Chat system prompt (`sys_prompt_utils.ts`): educational assistant role; explicitly lists modelled inputs (timeline strategies, incomes, expenses, debts, physical assets, accounts, glide path, contribution order, market assumptions, tax settings, simulation modes) and outputs; explicitly lists **not modelled**: 529/ABLE, annuities, pensions, Roth conversions, self-employment income, rental/business income, state taxes, itemized deductions, tax credits, spousal SS strategies, 72(t) SEPP, estate planning, dependents; boundaries (no advice, ≤4 paragraphs, markdown, $K/$M formatting), formatting rules for numbers (B/M/k), time point labels; injects user's plan data, key metrics and (optionally) full simulation data.

### 6.5 Compare (`/dashboard/compare`)

Placeholder page: "Coming soon — Compare two plans and their results side-by-side." No data comparison implemented.

### 6.6 Settings (`/settings`)

- Profile info (name, email; email verification flow), change password (current, new), data settings — delete app data (checkbox to create a blank plan; confirms "cannot be undone") and delete account (email confirmation), billing — Starter (not active) vs Pro (active/cancelling badges, link to billing portal via Stripe), descriptions "Upgrade to Pro to access AI chat and insights." Subscription overview page after checkout (`/success`).
- Convex `app_data.deleteAppData(shouldCreateBlankPlan)` wipes conversations, insights, snapshots, plans, finances (and recreates a blank plan if requested).

### 6.7 Help Center (`/help`)

FAQ entries: getting started (demo plans/templates; use Fixed Returns first; Monte Carlo drill-down tip), sequence-of-returns risk (historical mode with retirement start year 1929; or Monte Carlo 500-sim success % then drill into failed runs via sorting by Success), workaround for lack of debt modeling (outdated — debts now modelled), disabling incomes/expenses/contributions, no option to not reinvest dividends/interest (always reinvested), why investment income isn't in Cash Flow, contact info. "Known limitations" table (with target quarters): Configurable drawdown order (Q1 2026), Modeling debt (Q1 2026, already shipped), Modeling physical assets (Q1 2026, shipped), State & local taxes, IRMAA (Q1 2026), Roth conversions & SEPP (Q1 2026), Custom financial goals & milestones (Q2 2026), Planning as a couple (Q2 2026), Track NW with real-time data (Q2 2026).

### 6.8 Templates / plan management details

- Demo templates: `basicTemplate` ("Standard Plan"): birth 1/1994, life expectancy 82, SWR target 4%, wages $87.5k/yr + freelance $1k/mo wage, living expenses $55k/yr, plus accounts/rules etc.; `earlyRetirementTemplate` ("Early Retirement Plan"): birth 1/1997, life expectancy 87, SWR 3.5%, salary $145k with 5% growth capped $250k, RSU vesting $8,750 quarterly age 30–36, etc.
- New plans default: timeline null; base rule save; market assumptions {10, 3.5, 5, 4.5, 3, 3}; filingStatus single; isPrivate true; simulationSeed 9521; mode fixedReturns; `isDefault: true` only for auto-created default plan.
- Clone plan copies all data blocks (structuredClone); deleting a plan deletes its conversations, insights and snapshots; setting default flips others off; `getOrCreateDefaultPlan` auto-creates "`${userName}'s Plan`".
- Undo: `patchPlanWithSnapshot` stores a full-plan snapshot before each mutation, keeps newest 10, undo restores newest and deletes it.

### 6.9 Privacy / data features

- Plans are per-user, gated by Better-Auth (`getUserIdOrThrow` on every query/mutation; `getPlanForCurrentUserOrThrow` ownership checks).
- `privacySettings.isPrivate` exists on every plan (default true) but no UI toggle and no read site other than data-transformers (check — effectively reserved).
- Self-hosting: Docker Compose, env sync, SELF_HOSTED flag disables AI subscription checks.
- PostHog + Vercel analytics events; cookie banner; feedback drawer.

---

## 7. Explicit gaps / unimplemented roadmap items

From `docs/tax-support-roadmap.md` "Known gaps":
- FICA does not cap the 6.2% Social Security portion at the wage base (~$176,100) — currently flat 7.65% on all wages.
- FICA does not include the 0.9% Additional Medicare Tax on wages above $200k single/HOH, $250k MFJ.
- All dividends taxed at LTCG rates (no qualified vs non-qualified split; `stockYield` is implicitly all qualified).

Planned / not implemented (roadmap docs, README, help known limitations, code-disabled options):
- **Pensions** (income type blocked by validation refine; dialog option disabled; no withholding or Simplified Method basis recovery).
- **Self-employment income & SE tax** (blocked by refine; no 12.4%/2.9% SE tax, no half-SE-tax AGI deduction).
- **Property tax** on physical assets (no `propertyTaxRate` field).
- **Medicare IRMAA surcharges**; **Medicare premiums**; **ACA premium subsidies**.
- **Itemized deductions** (only standard deduction; no SALT, mortgage interest, medical, charitable); `deductions` record only holds standard deduction.
- **State/local income taxes** (no state selection, no StateTaxProcessor).
- **Roth conversions** (no conversion step, no 5-year holding tracking, no bracket-filling strategy), **Roth conversion ladder**.
- **Tax credits** (Child Tax Credit, Saver's Credit, AOTC/LLC, refundable vs non-refundable, phase-outs), **dependents**.
- **72(t) / SEPP distributions**, Rule of 55, early-withdrawal exceptions.
- **Rental/passive income** (depreciation, passive loss rules, QBI §199A).
- **529/ABLE accounts** (new account types).
- **Qualified vs non-qualified dividends** (`qualifiedDividendRatio`).
- **Social Security claiming optimization**, spousal/survivor benefits, delayed retirement credits (SS is a plain income stream with a start timepoint).
- **Short-term vs long-term capital gains** (all realized gains at LTCG; pro-rata cost basis, no lots).
- **Charitable giving / QCDs**.
- **AMT**.
- **Annuities**.
- **Step-up in basis at death**, **estate/gift tax**.
- **Married Filing Separately** (only single/MFJ/HOH; single-taxpayer model; no "planning as a couple" — Q2 2026).
- **Configurable drawdown order** (withdrawal waterfall fixed by age; Q1 2026).
- RMD **penalties** (no excise for missed RMD); basis step-up harvesting; tax-loss harvesting; HSA receipt-saving strategy; asset-location optimization beyond glide path rebalancing; "Better drawdown order" strategies in `docs/plan.md` (most listed under "Strategies" not implemented).
- **Compare plans** side-by-side page (placeholder).
- **Custom financial goals & milestones** (Q2 2026).
- **Track NW with real-time data (by ticker?)** (Q2 2026) — net-worth tracker is manual entries only.
- **International / multi-country support** (feature feasibility doc: UK/DE/EU not implemented; USD/$ hardcoded; 60+ files with `$`; en-US `Intl.NumberFormat`; account types/tax US-only).
- Not modelled (stated in the AI system prompt): the list above plus "Roth conversions, state taxes, itemized deductions, tax credits, spousal Social Security strategies, 72(t) SEPP distributions, estate planning, dependents".
- Other code-level gaps observed: no dividend-reinvestment toggle (always reinvested); no nominal/real display toggle; no expense categories/tags; no plan comparison; no export-to-file (only Copy JSON + Import from JSON); no married-filing-separately; bank/ticker integrations absent; no budget tracking; privacy setting not wired to UI; single-simulation tables show RMD age line only (no Roth-conversion/RMD markers beyond that); taxes are computed annually only (no quarterly estimates).


---

## 8. FEATURES

Requirement-style flat list. Each line is one discrete capability / use case observed in the source.

IGN-001: Define a plan timeline with birth month and birth year and derive current age (precise fractional age from today's date).
IGN-002: Validate that the user's current age is between 18 and 100 and that life expectancy is 50–110 and greater than current age.
IGN-003: Support a "Fixed Age" retirement trigger with a retirement age between current age and life expectancy (19–73).
IGN-004: Support an "SWR Target" retirement trigger (safe withdrawal rate 2–6%) where retirement begins once portfolio × SWR covers mean annual expenses plus mean debt/loan payments.
IGN-005: Support a cash savings account type (balance only, cash-rate growth, no RMDs, no realized gains).
IGN-006: Support a taxable brokerage account type with optional cost-basis tracking for capital-gains calculation.
IGN-007: Support Roth account types (Roth 401k, Roth 403b, Roth IRA) with optional contribution-basis tracking.
IGN-008: Support traditional tax-deferred account types (401(k), 403(b), IRA).
IGN-009: Support HSA accounts (tax-deferred treatment, penalty before 65).
IGN-010: Support per-account stock/bond allocation via a percent-bonds field (0–100, remainder stocks).
IGN-011: Allow accounts and savings to be linked ("synced") to an asset in the net-worth tracker.
IGN-012: Define ordered contribution rules with an integer rank that is applied in ascending order in the contribution waterfall.
IGN-013: Support fixed-dollar contribution rules (annual dollar target, contributed in monthly increments).
IGN-014: Support percentage-of-remaining-surplus contribution rules.
IGN-015: Support unlimited contribution rules (only IRS/account limits and optional caps bind).
IGN-016: Support a per-rule maximum-balance cap that stops contributions once the target account balance is reached.
IGN-017: Support linking a contribution rule to a specific income so contributions are limited to that income's amount.
IGN-018: Support disabling/enabling a contribution rule without deleting it.
IGN-019: Support an employer match defined as an annual dollar cap matched dollar-for-dollar against the employee contribution.
IGN-020: Support enabling Mega Backdoor Roth contributions on Roth 401(k)/Roth 403(b) using the annual Section 415(c) limit (72,000 / 80,000 age 50+ / 83,250 ages 60–63).
IGN-021: Enforce IRS annual contribution limits: 401(k)/403(b)/Roth 401(k)/Roth 403(b) combined 24,500 / 32,500 (50+) / 35,750 (60–63); IRA/Roth IRA combined 7,500 / 8,600 (50+); HSA 4,400 / 5,400 (55+).
IGN-022: Enforce shared contribution limits across grouped account types (401k/403b/Roth variants share one limit; IRA/Roth IRA share one limit).
IGN-023: Provide a base rule for leftover cash: "spend anything left" vs "save anything left".
IGN-024: When the base rule is "save", route unattributed surplus into an automatically created cash savings account ("Extra Savings").
IGN-025: When the base rule is "spend", record unattributed surplus as a discretionary "Extra Spending" expense.
IGN-026: Define income sources with name, amount, frequency, timeframe and optional disabled flag.
IGN-027: Support income/expense frequencies: one-time, yearly, quarterly, monthly, biweekly (26/yr), weekly (52/yr) with correct monthly proration.
IGN-028: Support timeframes using start/end time points: Now, At Retirement, At Life Expectancy, Custom Date (month/year), Custom Age.
IGN-029: Support one-time incomes/expenses that fire only once and must not define an end date; recurring items must define an end.
IGN-030: Support real (inflation-adjusted) growth rates on incomes and expenses with an optional dollar growth limit (validated above/below the amount based on sign).
IGN-031: Support a wage income type with a required withholding percentage (0–50%, UI default 20%).
IGN-032: Support a Social Security income type with withholding restricted to 0/7/10/12/22%.
IGN-033: Support a tax-free ("exempt") income type for gifts/inheritances.
IGN-034: Block (disable) self-employment and pension income types as "not yet supported".
IGN-035: Apply 7.65% FICA (6.2% Social Security + 1.45% Medicare) to wage income with no wage-base cap.
IGN-036: Disable/enable individual incomes and exclude disabled ones from simulation.
IGN-037: Disable/enable individual expenses and exclude disabled ones from simulation.
IGN-038: Define expenses with name, amount, frequency, timeframe and optional growth rate/limit (no category field).
IGN-039: Define debts with name, balance, APR (0–40%), monthly payment and start time point.
IGN-040: Support simple and compound debt interest, with compounding frequency Daily or Monthly (required for compound).
IGN-041: Show an estimated payoff time ("X yrs, Y mo" or "Never (payment too low)") in the debt dialog.
IGN-042: Deflate monthly debt payments each month by inflation (real-terms erosion).
IGN-043: Carry forward unpaid interest (simple) or capitalize it into the balance (compound), and permit negative real interest when inflation exceeds APR.
IGN-044: Add a debt's starting balance as unsecured debt incurred on its start date and stop processing it once paid off.
IGN-045: Link debts to net-worth tracker liabilities.
IGN-046: Define physical assets with purchase price, optional current market value and real annual appreciation rate (−30%…20%).
IGN-047: Support physical-asset lifecycle time points: purchase ("Now" = already owned, At Retirement, Custom Date, Custom Age) and sale ("Never Sold"/At Life Expectancy, At Retirement, Custom Date, Custom Age).
IGN-048: Support physical-asset payment method cash (full price outlay) or loan (down payment, loan balance, APR 0–25%, monthly payment), validating down payment + loan balance = purchase price for future purchases.
IGN-049: Support physical-asset types Primary Residence and Other, with Section 121 exclusion applied only to primary residences.
IGN-050: Sync physical assets to net-worth tracker assets/liabilities.
IGN-051: Support a glide path with enable toggle, end time point (custom date or age) and target bond allocation (0–100%).
IGN-052: Compute apportioned asset returns monthly from annual rates using geometric conversion and let account bond/allocation percentages drift with returns.
IGN-053: Compute yields (dividend/interest) as separate from returns (reinvested) and track them per tax category for taxation.
IGN-054: Provide market assumptions for nominal stock return/yield, bond return/yield, cash return, and inflation, with validation that yields do not exceed total returns.
IGN-055: Convert nominal assumptions to real returns with the Fisher equation and display the implied real return in the UI.
IGN-056: Provide tax settings with filing status: Single, Married Filing Jointly, Head of Household.
IGN-057: Provide simulation settings: simulation mode (5 modes), simulation seed (1–99,999) and historical start-year overrides (1928–2024).
IGN-058: Provide a stored per-plan privacy setting (isPrivate) defaulting to true.
IGN-059: Run the simulation month-by-month with the fixed order: time increment → RMDs (first month of year) → returns/yields → incomes → expenses → physical assets → debts → contributions/withdrawals → year-end tax settlement and data capture.
IGN-060: Simulate everything in real (inflation-adjusted) dollars.
IGN-061: Compute monthly net cash flow = after-payroll income + asset sale proceeds − expenses − debt and loan payments − asset purchase outlays.
IGN-062: Repay outstanding shortfall from future monthly surplus before making new contributions.
IGN-063: Apply contributions only in months with positive net cash flow and stop when the remainder is exhausted.
IGN-064: Implement the withdrawal order before age 59.5: savings → taxable → Roth contributions → 401k → 403b → IRA → Roth earnings → HSA.
IGN-065: Implement the withdrawal order at age 59.5+: savings → 401k → 403b → IRA → taxable → Roth accounts → HSA.
IGN-066: Restrict the under-59.5 Roth withdrawal step to contribution basis only, then withdraw remaining Roth balance in a later step.
IGN-067: Compute realized capital gains on taxable brokerage withdrawals using a pro-rata cost basis ratio.
IGN-068: Withdraw Roth contributions before earnings and count the remainder as earnings withdrawn.
IGN-069: Record any unfunded withdrawal amount as shortfall, carry it forward, and chart/table shortfall.
IGN-070: Process Required Minimum Distributions at the start of each year from age 73 (75 if born 1960+) for 401k/403b/IRA accounts using the IRS Uniform Lifetime Table (balance / factor).
IGN-071: Deposit RMD proceeds into an auto-created "RMD Savings" account and treat RMDs as ordinary income and as withdrawals.
IGN-072: Never model RMD penalties or missed-RMD excise.
IGN-073: Implement glide-path rebalancing with linear interpolation of the target allocation between the initial allocation and target bond allocation over the glide-path end time point.
IGN-074: Rebalance in tax-advantaged-first order (401k, 403b, IRA, HSA, Roths, then taxable brokerage) and stop when excesses are under $1.
IGN-075: Realize proportional capital gains when rebalancing a taxable brokerage account and add them to cost basis.
IGN-076: Allocate contributions and withdrawals across asset classes toward the target allocation using dollar-need/dollar-excess normalization.
IGN-077: Assemble annual taxable income from earned income, tax-deferred withdrawals (401k/403b/IRA/HSA), early Roth earnings, taxable dividends (stock yield in taxable accounts) and taxable interest (bond yield in taxable + cash-savings interest).
IGN-078: Compute federal ordinary income tax from 2026 brackets (10/12/22/24/32/35/37%) per filing status with effective and top-marginal rates reported.
IGN-079: Compute long-term capital gains tax with 0/15/20% brackets stacked on top of ordinary income.
IGN-080: Compute Net Investment Income Tax at 3.8% on the lesser of net investment income or MAGI above 200k/250k/200k.
IGN-081: Compute taxable Social Security using the provisional-income method (0% / 50% / up to 85% tiers; 25k/34k single & HOH, 32k/44k MFJ).
IGN-082: Apply pre-tax deductions for employee 401k/403b/IRA/HSA contributions (excluding employer match) as above-the-line adjustments before capital-gains income.
IGN-083: Apply the standard deduction (16,100 single / 32,200 MFJ / 24,150 HOH) greedily to ordinary income then to capital gains.
IGN-084: Cap the annual capital-loss deduction at $3,000 and carry forward unlimited excess losses, restoring the carryover snapshot each tax convergence iteration.
IGN-085: Apply the Section 121 gain exclusion on primary residence sales ($250k single/HOH, $500k MFJ) as an adjustment.
IGN-086: Apply early-withdrawal penalties: 10% on 401k/IRA withdrawals before 59.5, 20% on HSA withdrawals before 65, 10% on Roth earnings before 59.5.
IGN-087: Settle annual taxes iteratively (up to 10 passes, $1 convergence threshold) because tax-payment withdrawals can create more taxable income.
IGN-088: Feed tax refunds (withholding exceeding liability) back through the contribution waterfall, and withdraw additional funds for amounts due.
IGN-089: Credit income tax withholding against total liability and report taxes due vs refund.
IGN-090: Determine the simulation phase each year: Fixed Age phase by age, or SWR Target phase (sticky once entered).
IGN-091: Identify bankruptcy when portfolio value falls to ≤ $0.10 and report bankruptcy age/years.
IGN-092: Report per-year phases (Accumulation/Retirement/Bankrupt percentages) across Monte Carlo runs.
IGN-093: Run a deterministic Fixed Returns simulation (single projection using fixed assumptions).
IGN-094: Run a single Stochastic Returns simulation with a seeded random return path.
IGN-095: Run a single Historical Returns simulation replaying real NYU/Shiller market data from a seeded random start year (1928–2024).
IGN-096: Allow overriding the historical start year for a single simulation (e.g., 1929) to test sequence-of-returns risk.
IGN-097: Allow overriding the historical retirement start year so retirement begins in a chosen crash year.
IGN-098: Wrap the historical dataset back to 1928 when the end is reached and record the historical year ranges used.
IGN-099: Run Monte Carlo Stochastic simulation with 500 correlated-random runs.
IGN-100: Run Monte Carlo Historical simulation with 500 runs from random historical start years.
IGN-101: Use a linear congruential generator (glibc params) plus Box-Muller normals seeded per run so results are reproducible; seed offset per run within a chunk (+1009) and per chunk (+9973, 50 chunks of 10).
IGN-102: Regenerate a simulation with a random new seed via a toolbar button.
IGN-103: Generate correlated stock/bond/cash/inflation/yield draws via Cholesky decomposition of a 1990–2024 correlation matrix with hard-coded volatility (stock 18%, bond 6%, cash 3%, inflation 4%, yields 1.5%/1%).
IGN-104: Draw stock returns and yields log-normally and bond/cash returns and inflation normally around the user's expected values.
IGN-105: Run Monte Carlo chunks across a worker pool (CPU cores − 1 Web Workers) and merge partial results in a dedicated merge worker.
IGN-106: Show simulation progress via completed simulation count while Monte Carlo runs.
IGN-107: Cancel a superseded simulation run by terminating its workers.
IGN-108: Sort Monte Carlo runs by final portfolio value, retirement age, bankruptcy age, mean stock return, or early-retirement stock return (SORR) and recompute percentiles accordingly.
IGN-109: Provide quick-select percentile navigation (P10/P25/P50/P75/P90) that opens the run at that percentile.
IGN-110: Drill down from a Monte Carlo table row (or percentile) into a complete single simulation and return with a breadcrumb (⌘/Ctrl+Esc).
IGN-111: Report probability of success (fraction of runs ending with portfolio > $0.10 and retirement phase) for Monte Carlo results.
IGN-112: Compute single-simulation key metrics: success (retires, ends > $0.10, no shortfall), retirement age, years to retirement, bankruptcy age, years to bankruptcy, portfolio at retirement, lifetime taxes & penalties, final portfolio, progress to retirement.
IGN-113: Compute multi-simulation key metrics as means and add chance of retirement, chance of bankruptcy, min/max retirement age, min/max bankruptcy age.
IGN-114: Compute progress to retirement as initial portfolio / portfolio at retirement (capped at 1) with a ring widget.
IGN-115: Compute lifetime taxes and penalties by type (federal income, FICA, capital gains, NIIT, early withdrawal penalties) for the whole simulation.
IGN-116: Show Success color bands (green ≥80%, blue ≥60%, yellow ≥40%, pink ≥20%, red below).
IGN-117: Chart net worth over time with selectable views: net worth, net worth change, asset class, tax category, net portfolio change, asset equity, net asset change, debt balance, net debt reduction, and per-account/per-asset/per-debt breakdowns.
IGN-118: Show a net-worth pie chart breakdown for the selected age/asset.
IGN-119: Chart cash flow with selectable views: cash flow, surplus/deficit, incomes, expenses, savings rate, and by income/expense/debt.
IGN-120: Chart taxes with selectable views: annual/cumulative taxes, adjustments & deductions, top marginal/effective rates, AGI, taxable income, ordinary income, capital gains & dividends, investment income, retirement distributions, tax-free income, early withdrawal penalties, Social Security income and taxable % of Social Security.
IGN-121: Overlay tax bracket thresholds (marginal federal income tax rates or marginal capital gains rates) or the NIIT threshold as chart reference lines, with hide options.
IGN-122: Chart investment returns with selectable views: real annual rates, real CAGR, annual/cumulative gains, tax category gains, asset appreciation, per-account and per-asset returns, plus inflation rate.
IGN-123: Chart contributions with selectable views: tax category, annual/cumulative contributions, employer match, shortfall repaid, per-account breakdown.
IGN-124: Chart withdrawals with selectable views: tax category, annual/cumulative withdrawals, RMDs, withdrawal rate, realized gains, early withdrawals, shortfall, per-account breakdown, with an RMD-age reference line.
IGN-125: Render background/fan portfolio percentile charts (mean, min, max, std dev, p10/p25/p50/p75/p90) for Monte Carlo results.
IGN-126: Render phase distribution area/bar charts (percent and count accumulation/retirement/bankrupt per age) for Monte Carlo results.
IGN-127: Provide full year-by-year tables for each single-simulation category with all columns format-annotated (number/currency/percentage/string/historicalRanges).
IGN-128: Provide a Monte Carlo "All Simulations" table (seed, success, ages, final phase/value, min/max/mean stock return, mean early-retirement stock return, mean bond/cash return/inflation, lifetime federal/FICA/capital-gains/NIIT/penalty/total taxes, lifetime returns/contributions/withdrawals/realized gains/RMDs, historical ranges).
IGN-129: Provide a Monte Carlo "Yearly Results" aggregate table (phase percentages and P10–P90 portfolio value per year).
IGN-130: Show a data-list breakdown for the age selected on charts.
IGN-131: Show a "Historical Year" column mapping simulation years to historical calendar years in backtest mode.
IGN-132: Provide chart time frame selection: 10 years, 20 years, 30 years, full plan.
IGN-133: Persist a "show reference lines" preference (retirement age / selected age reference lines on charts).
IGN-134: Compute and show savings rate per year and withdrawal rate per year (withdrawals / reconstructed beginning-of-year portfolio).
IGN-135: Format currency compactly ($K/$M/$B) and show "$" US formatting throughout.
IGN-136: Show a results footer disclaimer.
IGN-137: Show a "Prepare Your Simulation" checklist when inputs are incomplete (timeline, tax filing status, income, expense, account), each step opening its editor.
IGN-138: List plans on the dashboard with a computed status badge (In progress / Success / Failed) from a fixed-returns run.
IGN-139: Cap users at 10 plans and auto-create a default "‹name›'s Plan" plan on first use.
IGN-140: Create a blank plan, clone an existing plan, rename, delete (not the only or default plan), and set a default plan.
IGN-141: Offer demo templates ("Standard Plan", "Early Retirement Plan") in the plan creation dialog.
IGN-142: Export a plan by copying its JSON to the clipboard and import a plan from pasted JSON (dropping sync IDs that don't exist for the user).
IGN-143: Support undo of plan changes via full-plan snapshots (max 10) triggered by each mutation, with ⌘Z/Ctrl+Z.
IGN-144: Maintain a per-user net-worth tracker with assets (14 types) and liabilities (7 types), each with name, value/balance, optional URL and updatedAt.
IGN-145: Sync net-worth tracker assets/liabilities into simulator accounts, debts and physical assets and show a synced badge.
IGN-146: Show an onboarding dialog once per user explaining Dashboard, Simulator, Insights and Resources.
IGN-147: Provide a Help Center with FAQ and a Known Limitations list.
IGN-148: Provide settings: profile name/email with email verification, change password.
IGN-149: Provide data settings: delete all app data (optionally recreate a blank plan) and delete account by email confirmation.
IGN-150: Provide billing (Starter/Pro) with Stripe checkout portal, subscription status badges, and Pro gating of AI features.
IGN-151: Provide AI chat per plan with streamed markdown responses using plan data, key metrics and (optionally) full simulation results.
IGN-152: Provide a checkbox to include/exclude full simulation results from AI chat context to reduce token usage.
IGN-153: Persist AI conversations per plan (titles, timestamps, system prompt, includeSimData) with delete and a single in-flight guard.
IGN-154: Inject a system prompt describing modelled vs not-modelled features, input descriptions and output lists so the AI stays educational and bounded.
IGN-155: Generate AI insights for a plan with an optional supplemental prompt (≤250 chars) and a disclaimer.
IGN-156: Persist and paginate generated insights per plan, allow regeneration and deletion.
IGN-157: Enforce AI usage limits: $1/day AI cost, $2.50/week while trialing or $5/month for active subscriptions, and max 3 insights/day; bypass when self-hosted.
IGN-158: Use Azure OpenAI gpt-5.2-chat for chat and gpt-5.2 for insights with streaming and token usage capture.
IGN-159: Show a "Compare" page placeholder for future side-by-side plan comparison.
IGN-160: Provide light/dark/system theme toggle.
IGN-161: Provide responsive desktop and mobile layouts with separate main-area components for dashboard, simulator and insights.
IGN-162: Provide a share-feedback drawer (25–1000 characters) stored per user.
IGN-163: Provide sidebar navigation between Dashboard, Insights, Compare and Help with sign-in/account menu.
IGN-164: Provide marketing pages (home, pricing, about), legal pages (privacy, terms), cookie banner, sitemap/robots.
IGN-165: Track product analytics events (PostHog + Vercel) on saves, category selection, regenerate, AI chat, insights generation, etc.
IGN-166: Validate all entity names to 2–50 characters and currency fields to non-negative/positive values up to $99,999,999,999.
