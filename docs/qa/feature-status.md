# QA feature verification status — BloodLoss

Independent verification record for every requirement in [`docs/features.md`](../features.md).
Owner: **thing4 (QA + CLI)**. `docs/features-status.md` (documenter) says *where* code lives;
this file says **whether it was independently verified to work**, with the evidence.

Status vocabulary (QA's, not the implementer's):

| Mark | Meaning |
|---|---|
| ✅ verified | QA reproduced the requirement's behaviour independently: a hand-computed fixture, a QA oracle test, or a manual CLI step recorded below all pass |
| ◐ partial | part of the requirement works and is verified, OR it is implemented but QA has no independent check yet (the note says which) |
| ✖ failing | implemented, but a QA check currently fails (open defect, see the register) |
| ⬜ not started | nothing to verify yet (no code, or a stub) |

Evidence kinds: **fixture** = `fixtures/<name>/` plan + hand arithmetic in `expected.json`, run by
`packages/qa/qa_tests.blood`; **oracle** = an exact assertion written in `packages/qa/qa_tests.blood`
from the published rule (source cited in the fixture / test); **invariant** = a property asserted
over every fixture projection; **cli test** = `packages/cli/cli_tests.blood`; **manual** = a command
run by hand with its output recorded here.

## How to run the QA suite

```sh
export PATH="$HOME/.blood/bin:$PATH"
cd <clone of bloodloss>
blood test packages/qa          # fixtures, invariants, US tax oracles
blood test packages/cli         # CLI unit tests (argv, formatting, table, CSV, commands)
blood run planner.cli.main -- run fixtures/rmd/plan.json        # end-to-end by hand
blood run planner.cli.main -- example > /tmp/demo.json && blood run planner.cli.main -- validate /tmp/demo.json
```

## Verification snapshot

Run on top of `547b2a3` (engine `d97f9b1`, core `43f0ec6`) on Blood 0.0.25, 2026-12-27:

| Suite | Result |
|---|---|
| `blood check` (workspace) | ok |
| `blood test` (whole workspace) | 134 picked · 130 passed · **4 failed** (3 QA + 1 UI empty-projection test, thing3) · 2 skipped |
| `blood test packages/cli` | 30 passed, 0 failed |
| `blood test packages/qa` | 19 passed, **3 failed**, 2 skipped (22 tests) |
| `blood run planner.cli.main -- run fixtures/zero-return-savings-drawdown/plan.json` | runs end-to-end; output wrong by cents (D1) |
| `blood run planner.cli.main -- example` / `validate` / `--json` / `--csv` / `export-csv` | works (manual) |
| `blood run planner.cli.main -- mc fixtures/rmd/plan.json` | exits 3 with an explicit "not available yet" message (as designed) |

QA tests that pass today:

- **Fixtures (7 of 10 pass; 3 fail on D1 / D7):** `rmd`, `rmd-with-returns`,
  `capital-gains-basis`, `employer-match`, `single-401k-contribution-growth`,
  `cash-vs-taxable-order`, `unpaid-tax-residual` pass; `zero-return-savings-drawdown`,
  `retirement-spend-down-order`, `shortfall-bankruptcy` fail only on cents of monthly-rounding
  drift (D1: residual shortfall -> premature Bankrupt / total shortfall off by 20c) and, in the
  first two, on the success definition (D7: engine requires a positive final balance).
- **Invariants (pass over all 10 fixtures):** determinism (same plan twice -> identical JSON);
  total balance = sum of account balances; no negative balances; tax parts add up to
  `total_tax_cents`; per-account conservation (`open + contributions + employer + growth −
  withdrawals = close` within 1 cent); years consecutive; rows = ages `start_age ..=
  life_expectancy − 1`; metrics agree with the rows.
- **Dividend character oracle (pass):** $25,000 ordinary + $10,000 qualified dividends -> $890
  tax (qualified in the 0% band, ordinary 8,900 at 10%) vs the same as interest -> $2,020.
- **Short return path (pass):** the same plan over two hand-made monthly paths — +10%/yr every
  month succeeds; a -40% first year then +10% runs out in 2032 (age 71) with explicit shortfall,
  Bankrupt phase, success false and no negative balance.
- **US tax oracles (pass):** SS provisional-income tiers (8 cases, Single + MFJ, exact base
  amounts); full `settle` case ($20,000 ordinary + $30,000 SS -> $535 taxable SS, AGI $25,350,
  taxable $9,250, tax $925, marginal 10%); standard deduction 2026 (16,100 / 32,200 / 24,150);
  single bracket boundaries (taxable $12,400 -> $1,240 at 10%; $12,410 -> $1,240.12 at 12%);
  0% LTCG band; early-withdrawal penalty rates; RMD table spot checks (75 -> 24.6, 80 -> 20.2,
  120 -> 2.0, below 73 -> 0) and RMD start ages (1959 -> 73, 1960 -> 75), `rmd_cents(20,000,000,
  75) = 813,008`.
- **Fixture integrity (pass):** every `plan.json` decodes and passes `planner.core.validate`;
  every `expected.json` parses and agrees with the plan's timeline.
- **CLI (30 tests pass):** argv parsing for all subcommands and errors; money/rate formatting;
  padding; real deflation; `metrics_of` against a hand-worked 4-row projection; exact
  `render_table` header and rows; `projection_csv` BOM/CRLF/header/row/metadata; CSV quoting and
  formula neutralisation (via Blood's `csv` package); `example` plan valid and 35 years old;
  validate errors incl. >1 MB document rejection (FR-151) and country/account-kind mismatch (US
  plan with RRSP, CA plan with 401(k)); run text/json/csv; mc exits 3.

## Defect register

| # | Owner | Severity | Status | Summary |
|---|---|---|---|---|
| D1 | thing1 (engine) | medium (numeric drift, wrong phase) | **open** — reported to thing1, decision asked by architect | Annual Amount-mode spending, salary, expense streams and DollarAmount rules are divided by 12 and rounded per month, so $20,000/yr spends $20,000.04/yr (12 × 166,667c). A 12–20c residual shortfall flips the phase to Bankrupt (`zero-return-savings-drawdown` 2030, `retirement-spend-down-order` 2028) and `shortfall-bankruptcy` totals 5,000,020 instead of 5,000,000. **QA position:** annual totals must reconcile exactly — the 12 monthly postings should sum to the annual figure (e.g. `round(a*(m+1)/12) − round(a*m/12)`); the oracle stays exact (tolerance 0) and goldens are not loosened. A small per-fixture tolerance is kept only for quantities that genuinely round monthly (cost-basis gains ≤ 12c; employer match ≤ 100c). |
| D7 | thing1 + architect + lead | low (definition) | **open** — raised | `planner.engine.analyze` defines `success = reached retirement && final_balance > 0 && no shortfall`. A plan that funds every year of its horizon, has no shortfall, and ends at exactly $0 on the last row is reported as failure (`zero-return-savings-drawdown`, `retirement-spend-down-order`). QA fixtures expect success = true for those (a $0.01 leftover would pass). Proposal: `success = reached retirement && no shortfall && no Bankrupt phase row` (or `final_balance >= 0`). |
| D5 | lead + architect | low (definition) | **open** — question | `YearRow.contributions_cents` (engine) = employee + employer + leftover routed to the auto "Extra savings" bucket, so `lifetime_contributions` includes leftover savings (employer-match fixture pins 53,500,000c over 5 years; unpaid-tax-residual pins income-spent-as-leftover). Decide whether "contributions" should mean retirement contributions only; if so QA flips the metric and fixture. |
| D2 | lead + core + engine | — | **resolved** (core 43f0ec6) | Percent convention: `flat_salary_percent` / `MatchTier.up_to_salary_percent` are percent points (3.0 = 3%), documented in the model; `demo_us` aligned. QA fixture `employer-match` passes on that reading. |
| D3 | lead (core) | — | **resolved** (core 43f0ec6) | `validate` no longer rejects an already-retired plan: retirement_age at or below the current age is allowed; only `retirement_age > life_expectancy` is an error. |
| D4 | lead (core) | — | **resolved** (core 43f0ec6) | Recurring income/expense may leave `end` empty (= lifelong); `validate` no longer requires an end point. |
| D6 | thing1 (engine) | info | note | `withdrawal_start_age` is not enforced (by design per current engine notes); the `rmd` fixture deliberately sets 80 on the IRA to prove an RMD is still due at 75 (FR-074/FR-076). |

## Fixtures (`fixtures/`)

Each fixture is `plan.json` + `expected.json` (hand arithmetic in `arithmetic`) + QA comparison in
`packages/qa/qa_tests.blood`.

| Fixture | Pins | Result |
|---|---|---|
| `zero-return-savings-drawdown` | $100,000 savings, $20,000/yr for 5 rows (ages 65..69), zero return/inflation; balances 8M/6M/4M/2M/0; success with zero final balance | ✖ D1 (spends 2,000,004/yr -> 2030 shortfall 20c, Bankrupt) |
| `single-401k-contribution-growth` | 401(k) $10,000 + $2,000/yr monthly for 5 years at 5% (bounds for end-of-month vs start-of-month posting), 10 retirement years of growth; auto savings bucket flat (cash 0%); lifetime growth bounds | ✅ (passes within the documented bounds) |
| `retirement-spend-down-order` | FR-071 order at 65+: bracket-fill pre-tax, then Roth (basis first), then taxable; exact per-account balances | ✖ D1 (success false, 2028 shortfall 12c) |
| `rmd` | RMD start age and Uniform Lifetime divisors; withdrawal_start_age 80 does not suppress RMD; exact RMD amounts and IRA balance path; RMD cash to the auto savings bucket; zero tax below the standard deduction | ✅ |
| `capital-gains-basis` | pro-rata cost basis (0.60 basis -> 0.40 gain on every withdrawal, ratio preserved), 0% LTCG band | ✅ (tolerance 12c for monthly rounding) |
| `employer-match` | flat 3% + 100% first 3% + 50% next 2% = $7,000/yr; $10,000/yr deferral; 2026 income tax + FICA on $100,000; leftover to savings; retirement at 40 stops contributions | ✅ (with D2 percent-point reading; tolerance 100c) |
| `shortfall-bankruptcy` | $50,000 vs $20,000/yr -> shortfall starts age 67, Bankrupt sticky, total shortfall 5,000,000, retirement spending (target over non-Accumulation rows) 10,000,000 | ✖ D1 (total shortfall 5,000,020) |
| `rmd-with-returns` | RMD is taken in January from the prior Dec-31 balance BEFORE that year's return (200,000 / 24.6 = 813,008c, not 200,000 x 1.09); IRA grows 10%/yr; next RMDs 890,536 / 971,034; RMD cash to savings bucket | ✅ |
| `cash-vs-taxable-order` | Retirement order: pre-tax bracket-fill -> Roth -> **Cash (Savings) -> taxable**; $10,000 savings + $20,000 taxable vs $15,000/yr -> savings, then taxable, then shortfall at 67 | ✅ |
| `unpaid-tax-residual` | Tax owed with no assets to pay it: $100,000/yr pension, nothing saved -> tax $13,170/yr recorded in `total_tax_cents` AND added to shortfall (3 x 13,170 = 39,510), Bankrupt from year 1, never negative | ✅ |
| `ss-taxation` (cases.json) | taxable Social Security tiers (IRC 86 / Pub 915), full settle case, standard deduction, bracket boundaries, penalties, RMD table | ✅ all oracle assertions pass |

## CLI (`packages/cli`, verified)

| Command | Verified by |
|---|---|
| `example` | cli test + manual: prints `planner.core.demo_us()` pretty JSON (valid, age 35, 401k + Roth IRA + taxable + savings, salary, expenses, retirement 65, life 90) |
| `validate <plan.json>` | cli tests (valid example; duplicate id; schema_version 2; broken JSON; life-expectancy cross-check) + manual |
| `run <plan.json>` (text) | cli tests: header, start/retirement/end line, rules line, exact yearly table columns, metrics lines; manual end-to-end on every fixture |
| `run <plan.json> --json` | cli test: output decodes back as `planner.core.Projection` |
| `run <plan.json> --csv` | cli test: BOM + header + metadata block |
| `export-csv <plan.json> <out.csv>` | cli test (same text as `run --csv`); manual: writes file, prints `wrote <path>` |
| `mc <plan.json> [--sims N] [--seed S]` | cli tests: exit code 3 with an explicit not-implemented message; args validated (1..10000, seed > 0) and plan validated first |
| `version` / `help` | manual + cli tests (help lists every command) |
| errors | exit 1 for invalid plan / unreadable file, 2 for usage errors (manual + cli tests) |

Metrics come from `planner.engine.analyze(plan, projection)`; the CLI's `planner.cli.metrics_of`
delegates to it, so the CLI, the UI and the QA fixtures read the same numbers. Definitions
(engine doc comment): success = reaches retirement age && final balance > 0 && total shortfall 0
(see D7); portfolio at retirement = closing balance of the last accumulation year, or the plan's
opening portfolio when retirement starts with the plan; bankruptcy age = age of the first Bankrupt
row; lifetime taxes/penalties = sums of row taxes; lifetime growth = sum of AccountYear growth;
lifetime contributions = sum of row `contributions_cents` (employee + employer + leftover saved,
see D5); lifetime withdrawals = sum of row `withdrawals_cents`; retirement spending = sum of
`spending_target_cents` over every non-Accumulation row (Bankrupt rows included).

CLI boundary (architect's review): `packages/cli/lib.blood` is pure (argv parsing, formatting,
table, CSV, command results — 30 unit tests, no host access); `packages/cli/main.blood` is the
only place that touches argv, files and stdio, through `std.sys.Host`; the package declares
`caps: [.Fs, .Stdio, .Env]` (Host needs the full capability list to wire, nothing else in the
workspace holds capabilities). CSV fields are quoted by Blood's `csv` package
(`csv.write_field`); the CLI does not re-implement RFC 4180 quoting.

## Requirement-by-requirement verification

| FR | Pri | Requirement (short) | QA status | Evidence / note |
|---|---|---|---|---|
| FR-001 | P0 | A plan is one self-contained, schema-versioned document: country, timeline/profile, accounts, income streams, … | ✅ verified | 7 fixture plans + the CLI `example` plan decode with `std.json` and pass `planner.core.validate`; core roundtrip test; `planner.cli validate` checks schema_version==1. |
| FR-002 | P1 | Plan management: list with status badge (In progress / Success / Failed from a fixed-returns run), create … | ⬜ not started | no plan list/clone/rename/delete anywhere yet. |
| FR-003 | P0 (model) / P1 (UI) | Household/couple data model from day one: members with own birth date, retirement, planning end; … | ◐ partial | household model exists (`Member`, `owner` fields) and ages are verified (core test + every fixture); engine only simulates `members[0]`; couple workflow absent. |
| FR-004 | P0 (Single) / D‑003 (MFJ) | Filing status: US Single / Married Filing Jointly / Head of Household; Canada single vs "taxed as a couple" … | ◐ partial | Single verified end-to-end (fixtures, tax oracles); MFJ verified only at tax-rule level (SS tiers, standard deduction); HOH enum only. |
| FR-005 | P1 | Country mode US (USD) / CA (CAD): switching country asks confirmation, resets country-specific entities to … | ◐ partial | Country enum + `account_matches_country` validation rule exist and both pass `blood test`; no country switch/reset flow. |
| FR-006 | P1 | Defaults & templates: per-country default profile/assumptions/accounts; demo templates ("Standard plan", … | ⬜ not started | no templates or per-country defaults; `demo_us`/`minimal_plan` are the only constructors. |
| FR-007 | P2 | Net-worth tracker (optional): list of assets (typed) and liabilities with value/balance, URL, updated date; … | ⬜ not started | P2, not started. |
| FR-008 | P0 | Validation: every input validated by typed schema with field ranges and cross-field rules (e.g. current age … | ◐ partial | `planner.core.validate` runs behind `planner.cli validate` (tested: duplicate account id, schema_version, >1 MB document, CA/US account-kind mismatch, broken JSON, retirement-age/life-expectancy cross-check); D3/D4 resolved in core 43f0ec6; remaining gap: duplicate expense/debt/asset-id checks. |
| FR-009 | P0 | Privacy / local-first: all data stays on the device by default; per-plan private flag; no telemetry required … | ◐ partial | no network, telemetry or account code exists (local-first by construction); storage/private flag pending. |
| FR-010 | P0 | Timeline: birth month/year (age derived from dates, not floats), life expectancy / planning end date, current … | ✅ verified | age-from-dates verified: core `member age` test, every fixture asserts year+age rows, and the row-count invariant checks rows == ages start..life_expectancy-1 for all 7 fixtures. |
| FR-011 | P1 | Retirement trigger: (a) fixed retirement age; (b) SWR target — retire when portfolio × SWR covers annual … | ◐ partial | FixedAge verified in all fixtures (retirement transition at age); SwrTarget falls back to FixedAge (not implemented). |
| FR-012 | P0 | Already-retired plans work: withdrawals start today, labels read "Portfolio today / this year"; ages have no … | ✅ verified | already-retired plans verified by fixtures zero-return-savings-drawdown, retirement-spend-down-order, rmd, rmd-with-returns, capital-gains-basis, cash-vs-taxable-order, unpaid-tax-residual, shortfall-bankruptcy (retirement_age == start age) and the $0-balance path by unpaid-tax-residual; `validate` allows retirement_age < current age after core 43f0ec6. UI labels pending. |
| FR-013 | P1 | Per-member contribution end age and retirement date support (spouse retires first; accounts stop contributing … | ⬜ not started | no per-member contribution end age / second earner. |
| FR-014 | P1 | Timeline visualisation: one line marking today, retirement, plan end, saving/retired spans, income-stream … | ⬜ not started | UI timeline not built at verification time. |
| FR-020 | P0 | US account types: 401(k), Roth 401(k), 403(b), Roth 403(b), Traditional IRA, Roth IRA, Taxable brokerage, … | ✅ verified | US kinds and tax treatments: 401(k), Traditional IRA, Roth IRA, taxable brokerage, savings exercised in fixtures; classification covered by core tests. |
| FR-021 | P0 | Common account fields: name, type, balance, owner (self/spouse), withdrawal start age, expected return … | ◐ partial | verified: balance, cost_basis (capital-gains-basis), contribution_basis (spend-down order), percent_bonds/100%-stock return (single-401k growth); `withdrawal_start_age` is NOT enforced (D-note, see FR-076); `expected_return` override not QA-checked. |
| FR-022 | P1 | Canadian account types: RRSP, Employer RRSP, TFSA, RRIF, LIRA, LIF, FHSA, Non-registered. | ◐ partial | enum values + `tax_treatment` pass core tests; no Canadian engine/rules. |
| FR-023 | P0 (USD/yr) / P1 (rest) | Contributions: annual dollar amount with growth rate; % of salary mode; per-account salary + raise override … | ◐ partial | annual DollarAmount rules verified by fixtures single-401k-contribution-growth ($2,000/yr) and employer-match ($10,000/yr); no growth rate or %-of-salary mode in the model yet. |
| FR-024 | P1 | Contribution waterfall / rules (Ignidash model): ordered rules (integer rank, drag-reorder), types dollar … | ◐ partial | rank order, max-balance, income-link not QA-exercised; leftover Save verified (RMD cash and salary surplus land in the auto 'Extra savings' bucket, fixtures rmd / employer-match); leftover Spend implemented, not in a QA fixture yet. |
| FR-025 | P1 | Employer contributions: flat % of salary (non-elective) + stacked match tiers ("100% of first 3%, then 50% of … | ✅ verified | employer-match fixture verifies flat 3% + 100%-of-first-3% + 50%-of-next-2% = $7,000/yr with percent-point inputs (3.0, 5.0); D2 resolved (core 43f0ec6 aligned demo + model comment); annual dollar cap not QA-exercised. |
| FR-026 | P1 | Roth 401(k) employer money goes to a generated pre-tax sub-account by default ("‹name› – employer … | ⬜ not started | Roth employer money is not split into a pre-tax sub-account. |
| FR-027 | P1 | Statutory contribution limits with catch-ups, indexed by the plan's inflation assumption from the table year: … | ◐ partial | limit tables exist in planner.us and pass the owner's tests; QA has no independent limit-boundary oracle yet; engine does not warn/enforce on plan inputs. |
| FR-028 | P0 | Accumulation projection: year-by-year `balance × (1 + r) + contributions` to the effective retirement age; … | ✅ verified | single-401k-contribution-growth checks balance bounds at 2026, 2030, 2031, 2040; employer-match checks the 5-year accumulation path exactly; conservation invariant holds for every fixture. |
| FR-029 | P2 | Glide path: enable toggle, end time point (date or age), target bond allocation; linear interpolation of the … | ⬜ not started | P2 glide path not started. |
| FR-030 | P0 | Income stream entity: name, amount (pre-tax), frequency (one-time, yearly, quarterly, monthly, biweekly, … | ◐ partial | salary and one living-expense stream verified; general income streams (frequency, withholding, time points) not QA-exercised. |
| FR-031 | P0 (wages, SS, other, tax-free) / P2 (SE, pension, rental) | Income tax treatments: wages (W‑2) with required withholding %, Social Security (withholding 0/7/10/12/22), … | ◐ partial | wages verified (employer-match: federal + FICA on $100,000); Social Security / pension / other-income streams have no QA fixture. |
| FR-032 | P0 | Inflation-adjusted vs fixed nominal income streams; optional end age (inclusive, ≥ start); lifelong when … | ◐ partial | model fields only; inflation-adjusted vs nominal not in a QA fixture. |
| FR-033 | P0 (basic) / P1 (caps) | Payroll: FICA 7.65% on wages (with SS wage-base cap and 0.9% Additional Medicare on high wages in roadmap), … | ◐ partial | FICA 7.65% verified inside employer-match's lifetime tax $93,100/yr-equivalent (test tax $18,620/yr = $10,970 income + $7,650 FICA); wage-base cap and Additional Medicare not QA-exercised. |
| FR-034 | P2 | Pensions & annuities: pension with survivor fraction; annuity with exclusion-ratio partly tax-free; pension … | ⬜ not started | P2 pensions/annuities not started. |
| FR-035 | P1 (CPP/OAS) / P2 (US claiming) | Jurisdiction-calculated benefits (see FR‑100..115): US Social Security benefit estimate from … | ⬜ not started | no benefit calculation (SS claiming, CPP/OAS). |
| FR-036 | P0 | Income pays for spending first: income streams and benefits count toward the year's spending need, reducing … | ◐ partial | verified for salary (single-401k growth: living expense paid from salary, no withdrawals) and RMD cash (rmd fixture: proceeds not re-withdrawn); SS/other income paths not exercised. |
| FR-037 | P2 | Social Security claiming explorer: compare claiming ages 62–70, breakeven, present-value estimate, couple … | ⬜ not started | P2. |
| FR-040 | P0 | Expense entity: name, amount, frequency, timeframe (same time points/frequencies as income), growth rate + … | ✅ verified | expense entity verified: single-401k-contribution-growth pays a $40,000/yr living expense from Start to Retirement exactly; unpaid-tax-residual exercises a lifelong income stream (end None, D4 resolved). |
| FR-041 | P0 (SWR) / P1 (amount+steps) | Spending modes: (a) SWR — spend SWR × portfolio at retirement (pre-tax); (b) target amount — annual spending … | ◐ partial | Amount mode verified by all 7 fixtures; age steps and WithdrawalRate (SWR) mode have no QA fixture yet. |
| FR-042 | P0 | Spending gross-up & shortfall: in amount mode gross up withdrawals iteratively until spending + tax settles … | ◐ partial | shortfall + bankruptcy + depletion age verified by shortfall-bankruptcy (5,000,000c total, age 67), cash-vs-taxable-order, short-return-path and unpaid-tax-residual (unpaid tax added to shortfall); ✖ D1: monthly rounding of the annual target leaves a 12–20c residual shortfall that flips the phase to Bankrupt (zero-return-savings-drawdown, retirement-spend-down-order). |
| FR-043 | P2 | Expense categories & budgeting: essential vs discretionary ("must spend" / "like to spend"), Basic vs … | ⬜ not started | P2 budgeting. |
| FR-044 | P1 (one-time) / P2 (periodic, phases) | One-time & periodic expenses: one-time (inheritances, windfalls, big purchases) and every‑N‑years expenses … | ⬜ not started | one-time streams and age-phased/periodic expenses have no QA fixture. |
| FR-045 | P2 | Healthcare costs: Medicare premiums & tiering, IRMAA surcharge (2-year MAGI lookback), ACA premium tax … | ⬜ not started | P2. |
| FR-046 | P2 | Charitable giving & QCDs: QCDs from IRAs (≥70½) count toward RMD, excluded from income; deductible charitable … | ⬜ not started | P2. |
| FR-047 | P2 | Property/local taxes and deductible expenses (SALT, mortgage interest, medical expense floor → itemized). | ⬜ not started | P2. |
| FR-048 | P1 | Savings rate per year displayed (savings ÷ income) and withdrawal rate per year (withdrawals ÷ reconstructed … | ⬜ not started | no savings-rate / withdrawal-rate output. |
| FR-050 | P1 | Debt entity: name, balance, APR (0–40%), interest type simple/compound, compounding frequency daily/monthly … | ◐ partial | debt model + validation exist; no QA fixture exercises debts. |
| FR-051 | P1 | Amortisation: monthly interest accrual; simple = interest carried forward, compound = capitalised; real … | ◐ partial | engine amortisation implemented (owner test); not independently verified by QA. |
| FR-052 | P1 | Debt in cash flow: payments are outflows reducing surplus available to contribute; debt start balance … | ◐ partial | payments work in owner test; no QA fixture; no lump sum / avalanche. |
| FR-053 | P2 | Link debt to net-worth liability and to a physical-asset loan (see FR‑060). | ⬜ not started | P2. |
| FR-060 | P1 (basic) | Physical asset entity: name, type (primary residence / other), purchase price, optional current market value, … | ◐ partial | model + validation only; engine does not simulate physical assets. |
| FR-061 | P1 | Sale & tax: sale proceeds become cash, gain taxed, Section 121 exclusion only for primary residences … | ◐ partial | model only. |
| FR-062 | P2/P3 | Real-estate scenarios: sell primary residence and buy/rent a new one, multiple relocations, relocate to an … | ⬜ not started | P2/P3. |
| FR-063 | P2 | Rental income modelling (with depreciation/passive rules simplified at first). | ⬜ not started | P2. |
| FR-070 | P0 | Month-by-month simulation loop with an explicit, documented, tested order of operations: advance month → RMDs … | ✅ verified | monthly loop verified through fixture outcomes (balances, withdrawals, growth, taxes) and invariants over all 7 fixtures: consecutive years, totals = sum of accounts, per-account conservation within 1c, tax parts = total. |
| FR-071 | P0 | Withdrawal ordering — US: RMDs → fill the low bracket (standard deduction + top of 12%) → Roth → taxable … | ◐ partial | retirement order verified by retirement-spend-down-order (bracket-fill pre-tax -> Roth -> taxable) and cash-vs-taxable-order (pre-tax/Roth absent -> Cash/Savings $10,000 then taxable $5,000 in 2026, taxable $15,000 in 2027, then shortfall); RMD-first in rmd / rmd-with-returns. Early-access (<60) branch has no QA fixture. |
| FR-072 | P1 | Withdrawal ordering — Canada: RRIF/LIF minimums → fill top of first federal bracket (14%) → TFSA → … | ⬜ not started | Canada. |
| FR-073 | P1 (order) / P2 (guardrails) | Configurable drawdown order / strategy: user-defined account order, proportional withdrawals, … | ⬜ not started | fixed default order only; not configurable. |
| FR-074 | P0 (US) | RMDs: SECURE 2.0 start age 73 (born <1960) / 75 (born ≥1960), IRS Uniform Lifetime Table (73→26.5 … 120→2.0), … | ✅ verified | rmd fixture: born 1951 -> RMD starts at 75 in this timeline, withdrawal_start_age=80 does not suppress it, amounts 813,008 / 809,578 / 802,507 / 798,859 / 795,073 and the IRA balance path exact; rmd-with-returns proves the January RMD uses the prior Dec-31 balance BEFORE that year's 10% return (813,008 not 886,178) and grows to 890,536 / 971,034; proceeds go to the auto savings bucket. |
| FR-075 | P1 | Canadian minimum withdrawals: RRSP/LIRA convert at 71, first minimum at 72, existing RRIF/LIF every year; … | ⬜ not started | Canada. |
| FR-076 | P1 | Withdrawal start ages: per-account start age (default per type, stored only when non-default, validated); … | ◐ partial | defaults exist in `planner.core`; engine does not enforce `withdrawal_start_age` (rmd fixture deliberately sets 80). |
| FR-077 | P0 | Cost basis & basis ordering: taxable withdrawals realise gains by pro-rata cost basis ratio; Roth withdrawals … | ✅ verified | capital-gains-basis fixture: pro-rata 0.60 basis -> 0.40 of each withdrawal is a realised gain (800,000c per $20,000, tolerance 12c for monthly rounding), basis path holds; retirement-spend-down-order exercises Roth contribution basis (no penalty, no tax) and pre-tax ordinary income. |
| FR-078 | P0 (US 10%) / P2 (SEPP) | Penalties: 10% early-withdrawal penalty on US pre-tax withdrawals before 59½ (wherever in the order), 10% on … | ◐ partial | penalty rates verified by QA oracle (10% Traditional/Roth at <60, HSA 20% <65, 0% taxable/savings); no QA fixture has an early withdrawal inside a projection. |
| FR-079 | P2 | Roth conversions: user-entered conversions and strategy modes (bracket-fill to top of a chosen bracket, fixed … | ⬜ not started | P2 Roth conversions. |
| FR-080 | P1 | Portfolio sufficiency: (a) show "portfolio at retirement / portfolio today" with real equivalent and … | ◐ partial | planner.cli metrics: portfolio at retirement, final balance (+ today's dollars), success, bankruptcy age verified against the hand-worked sample; portfolio-needed / sustainable-withdrawal not started. |
| FR-081 | P0 | Sequencing/ordering of phases: phase each year is Accumulation / Retirement / Bankrupt (sticky SWR … | ✅ verified | phases verified: Accumulation -> Retirement at age 40/65 in fixtures; Bankrupt from the first short year (shortfall-bankruptcy 2028 age 67). |
| FR-082 | P0 | Excess income / surplus handling: repay prior shortfall from surplus first, then contribute per contribution … | ◐ partial | leftover Save verified (rmd, employer-match, single-401k growth); shortfall carry repaid from later surplus not QA-verified. |
| FR-090 | P0 | Federal ordinary income tax from versioned, citable bracket tables by filing status (Single, MFJ, HOH), … | ✅ verified | independent QA oracles pass: 2026 single brackets at 10%/12% boundaries (taxable 1,240,000 -> 124,000; 1,241,000 -> 124,120 with marginal 0.12); settle case $20,000 ordinary + $30,000 SS -> 92,500 tax; employer-match fixture pins tax of 1,862,000/yr through the engine (income tax 1,097,000 + FICA). |
| FR-091 | P0 | Standard deduction (by filing status, indexed) applied before brackets, greedily to ordinary income then … | ✅ verified | oracle: 2026 standard deduction Single 16,100 / MFJ 32,200 / HOH 24,150; applied before brackets in the settle oracle; zero-tax results in capital-gains-basis and rmd rely on it. |
| FR-092 | P2 | Itemized deductions (P2): mortgage interest, SALT cap, charitable, medical above AGI floor; `max(standard, … | ⬜ not started | P2. |
| FR-093 | P0 | Long-term capital gains 0/15/20% stacked on taxable ordinary income (US), with qualified vs non-qualified … | ◐ partial | 0% LTCG band verified (capital-gains-basis: $8,000 gains taxed $0); dividend character oracle: qualified dividends $10,000 stack at 0% above $8,900 ordinary ($890 tax) while the same $10,000 as interest is ordinary ($2,020); 15%/20% bands not QA-checked. |
| FR-094 | P1 | Net Investment Income Tax 3.8% on the lesser of net investment income or MAGI above $200k/$250k/$200k … | ◐ partial | NIIT implemented in planner.us (owner tests); no QA oracle yet. |
| FR-095 | P0 | Taxable Social Security via provisional income: 0 / 50% / up to 85% tiers; thresholds frozen (Single/HOH … | ✅ verified | QA oracle: 8 cases across the 0 / 50% / 85% tiers for Single and MFJ (incl. exact base amounts 25,000 / 34,000 and 32,000 / 44,000) plus the full settle case (535,000 taxable SS) — all exact. |
| FR-096 | P1 (FICA), P2 (SE tax) | FICA & payroll (see FR‑033): 7.65% wages; wage-base cap and Additional Medicare tax 0.9% over $200k/$250k; … | ◐ partial | FICA verified via employer-match (7.65% of $100,000 = $7,650/yr); wage base, Additional Medicare and SE tax not QA-exercised. |
| FR-097 | P1 | Capital loss deduction capped at $3,000/yr with unlimited carry-forward, carry-over restored each tax … | ◐ partial | implemented (owner tests); no QA oracle. |
| FR-098 | P1 | Section 121 exclusion on primary residence sale applied as adjustment (see FR‑061). | ⬜ not started | requires physical-asset sales (not started). |
| FR-099 | P1 (flat placeholder) / P2 (50 states) | State & local income tax: state selection with state-specific bracket/retirement-income-exemption rules; SALT … | ◐ partial | flat state placeholder implemented; no QA fixture uses a non-zero state rate. |
| FR-100 | P3 | Tax credits (child, saver's, education) with refundable/non-refundable & phase-out; AMT; estate/gift tax; … | ⬜ not started | P3. |
| FR-101 | P0 | Annual tax settlement with iterative convergence: withdrawals used to pay tax can themselves create taxable … | ◐ partial | iterative settlement runs (employer-match: $1,862,000/yr tax raised from the savings bucket without touching the 401(k); unpaid-tax-residual: tax due with no assets is recorded as liability + shortfall, plan Bankrupt, never negative); convergence-check test is skipped until the engine exposes pass count/residual; see D1 for a residual-shortfall symptom. |
| FR-102 | P0 | Tax reporting aggregates: annual AGI, taxable income, ordinary income, capital gains, dividends, investment … | ◐ partial | TaxYear aggregates populated and asserted for total tax (fixtures); AGI/taxable/SS-taxable fields verified at planner.us level; per-type lifetime totals not displayed. |
| FR-103 | P1 (stream) / P2 (claiming) | Social Security benefit modelling: benefit entered at claiming age or computed from earnings; early-claim … | ⬜ not started | no benefit estimation. |
| FR-104 | P2 | IRMAA (2-year lookback MAGI surcharges, bracket/tier insight), ACA premium tax credits (MAGI vs FPL, cliff), … | ⬜ not started | P2. |
| FR-110 | P1 | Federal tax: indexed brackets (14 / 20.5 / 26 / 29 / 33%) with the basic personal amount as a non-refundable … | ⬜ not started | Canada not started. |
| FR-111 | P1 | Provincial/territorial tax for all 13 jurisdictions: brackets, BPAs, Ontario surtax (20%/36% tiers), Quebec … | ⬜ not started | Canada not started. |
| FR-112 | P1 | Capital gains inclusion at 50%, stacked on ordinary income (no separate CG brackets). | ⬜ not started | Canada not started. |
| FR-113 | P1 | RRIF/LIRA/LIF/FHSA minimum withdrawals (see FR‑075). | ⬜ not started | Canada not started. |
| FR-114 | P1 | CPP: annual amount at 65, start age 60–70 (clamped), −0.6%/mo early, +0.7%/mo late, 100% taxable. | ⬜ not started | Canada not started. |
| FR-115 | P1 | OAS: amount at 65, start 65–70 (+0.6%/mo deferral), +10% from 75, recovery tax (clawback) 15% of prior-year … | ⬜ not started | Canada not started. |
| FR-116 | P1 | Couple/splitting: "taxed as a couple" = twice the tax on half the household income; double bracket-fill … | ⬜ not started | Canada not started. |
| FR-117 | P1 | Tax-table indexation from the tables' own year; fixed (unindexed) thresholds exactly as law. | ⬜ not started | Canada not started. |
| FR-120 | P0 | Market assumptions: nominal stock return & dividend yield, bond return & yield, cash return, inflation rate; … | ◐ partial | stock return 5% verified (single-401k-contribution-growth bounds), cash return 0 and zero inflation verified; yields/dividends and validation rules only partially exercise. |
| FR-121 | P0 (fixed) / P1 (MC + historical) | Return providers (pluggable): (a) fixed/deterministic; (b) stochastic seeded — per-asset volatilities, … | ◐ partial | fixed deterministic path verified (project_fixed fixtures + determinism invariant) and any prepared monthly path via project_with_rates (short-return-path test: healthy vs crash path on the same plan); stochastic/historical providers not started. |
| FR-122 | P1 | Simulation modes: fixed returns · single stochastic · single historical · Monte Carlo stochastic · Monte … | ⬜ not started | no simulation modes / MC. |
| FR-123 | P1 | Deterministic RNG contract: engine-independent, seeded, versioned generator; path identity independent of … | ⬜ not started | no RNG. |
| FR-124 | P1 | Return scenarios (Conservative / Expected / Optimistic): shift every return by configurable spreads (default … | ⬜ not started | no scenarios. |
| FR-125 | P1 | Parallel execution: run Monte Carlo chunks in a worker pool (cores − 1), merge in a worker, progress count, … | ⬜ not started | no parallel MC. |
| FR-126 | P2 | Editable volatility/correlation assumptions (the references hard-code them). | ⬜ not started | P2. |
| FR-130 | P0 | Single-run key metrics: success, retirement age, years to retirement, portfolio at retirement, final … | ◐ partial | planner.cli.metrics_of verified against the hand-worked sample (retirement age, years to retirement, portfolio at retirement, final balance, bankruptcy age, lifetime taxes/penalties/growth/contributions/withdrawals, shortfall, retirement spending) and pinned by all 7 fixtures; required portfolio / sustainable withdrawal not started; UI metrics absent. |
| FR-131 | P1 | Multi-run metrics: probability of success (success definition stated, denominator stated), means, chance of … | ⬜ not started | no multi-run metrics. |
| FR-132 | P0 (core 3–4 charts) / P1 (rest) | Charts (selectable views, time range 10/20/30/full, reference lines): net worth/portfolio over time (stacked … | ⬜ not started | no charts (UI not built at verification time). |
| FR-133 | P0 (single-run yearly) / P1 (rest) | Tables: single-run year-by-year tables by category (net worth, cash flow, taxes, returns, contributions, … | ◐ partial | single-run yearly table verified (planner.cli.render_table exact columns/rows in tests), CSV year rows verified; UI category tables and footers pending. |
| FR-134 | P1 | Monte Carlo exploration: sort runs by final value / retirement age / bankruptcy age / mean stock return / … | ⬜ not started | no Monte Carlo exploration. |
| FR-135 | P0 (headline "today's dollars") / P1 (full) | Real vs nominal: every figure produced in nominal dollars; real ("today's dollars") equivalent for headline … | ◐ partial | today's-dollars lines in the CLI report and Real + Inflation Factor CSV columns verified; UI real columns pending. |
| FR-136 | P1 | Explainability: click a key figure/headline → formula + step-by-step derivation + context; methodology tab … | ⬜ not started | no explainability UI. |
| FR-137 | P0 (checklist) / P1 | Warnings & callouts: life expectancy ≤ current/retirement age; portfolio runs out early with fix suggestions; … | ⬜ not started | no checklist / warnings. |
| FR-138 | P1 | Results chrome: footer disclaimer; date/dollar-basis/currency/country stamps; state the active return … | ⬜ not started | no results chrome. |
| FR-140 | P1 (clone plan) / P2 (true compare) | Scenarios: create scenario variants of a plan (override facts like retirement date, spending, allocation, … | ⬜ not started | no scenarios. |
| FR-141 | P2 | Undo history: full-plan snapshot before each mutation (max ~10), undo with ⌘Z/Ctrl+Z, restore newest. | ⬜ not started | P2. |
| FR-142 | P2 | Onboarding: first-run tour explaining dashboard / simulator / insights / resources; demo plan shortcut; Help … | ⬜ not started | P2. |
| FR-150 | P0 | Local persistence with autosave on change, schema version + migrations, all-or-nothing multi-key writes with … | ⬜ not started | no local persistence (UI). |
| FR-151 | P0 | JSON save/load: dated pretty-printed file of the whole plan + schema version + timestamp; load validates … | ◐ partial | JSON decode/encode + validation verified (CLI `validate`, 10 fixture plans, `example` roundtrip); documents over 1 MB rejected (cli test), schema_version != 1 rejected, country-incompatible account kinds rejected both ways; UI file save/load + preview pending. |
| FR-152 | P1 | CSV export of the active table view: RFC 4180, UTF‑8 BOM, CRLF, header first, raw numbers (currency to cents, … | ◐ partial | planner.cli export-csv verified by tests: UTF-8 BOM, CRLF only, RFC 4180 quoting through Blood's csv package, formula neutralisation, raw cents + 10-dp rates, real balance + inflation factor columns, metadata block after blank line, deterministic metadata; UI active-view export + file naming pending. |
| FR-153 | P1 | Print / Save-as-PDF report: cover, plan inputs, summary with charts, accumulation, retirement, taxes, … | ⬜ not started | no PDF report. |
| FR-154 | P3 | Sync / sharing (not local-first): accounts, multi-device sync, view-only plan sharing with spouse/advisor, … | ⬜ not started | P3. |
| FR-161 | P0 | Input editing: accordion sections with summary readouts (accounts, profile, income streams, assumptions), … | ◐ partial | formatting/parsing helpers verified (core tests); no UI. |
| FR-162 | P0 (responsive) / P1 (polish) | Results presentation: tabs/category selector, collapsible regions, chart tooltips, responsive (stacked single … | ⬜ not started | no UI. |
| FR-163 | P1 | Theme: System / Light / Dark following OS live, applied before first paint and persisted; theme-color meta. | ⬜ not started | no UI. |
| FR-164 | P1 | Accessibility: focus-trapped modals with restore, keyboard operable controls, screen-reader values for key … | ⬜ not started | no UI. |
| FR-165 | P1 | PWA / offline: installable manifest, service worker caching the app shell, network-first pages, … | ⬜ not started | no UI. |
| FR-166 | P2 | Keyboard shortcuts (undo, leave drill-down), feedback drawer, help centre. | ⬜ not started | P2. |
| FR-167 | P0 (static) / P1 (Docker) | Deployment: static hosting (GitHub Pages / any host with base path) and/or Docker; optional self-host server … | ⬜ not started | no deployment. |
| FR-170 | P2 | AI chat per plan: streamed markdown answers grounded in plan data, key metrics and (toggleable) full … | ⬜ not started | P2. |
| FR-171 | P2 | AI insights: generate a streamed analysis with an optional supplemental prompt (≤250 chars) and a disclaimer; … | ⬜ not started | P2. |
| FR-172 | P2 | Cost controls: AI usage limits (daily cost, weekly/monthly budget, max insights per day), self-host bypass; … | ⬜ not started | P2. |
| FR-173 | P3 | Programmatic access: local MCP server / JSON API so an external assistant can read the plan, run … | ⬜ not started | P3. |

## Known gaps in QA coverage (what QA has not yet checked even where code exists)

1. Early-access withdrawal order (<60) and early-withdrawal penalties inside a projection (no
   fixture): FR-071 early branch, FR-078 engine wiring.
2. Income streams other than salary (Social Security, pension, other, tax-free, one-time) and
   frequencies (monthly/quarterly/biweekly/weekly): FR-030–032, FR-036, FR-044.
3. Contribution waterfall edge cases: rank order across several rules, `max_balance_cents`,
   `income_id` cap, `PercentRemaining`, `Unlimited`, annual cap on employer money, §415(c).
4. Contribution limit tables (independent oracle) and engine warnings: FR-027.
5. Debts and physical assets in projections: FR-050–052, FR-060–061.
6. Spending: WithdrawalRate (SWR) mode and Amount-mode age steps: FR-041.
7. Iterative tax settlement convergence (pass count, residual warning, gross-up to fund tax
   beyond the simple savings-bucket case): FR-101.
8. Capital gains 15%/20% bands, NIIT, capital-loss carryover through the engine, flat state tax,
   wage-base cap / Additional Medicare: FR-093/094/096/097/099.
9. Monte Carlo / stochastic / historical providers and seeded repeatability: FR-121–125, FR-131.
10. UI, persistence, web/native builds: not present on `main` at verification time — to be
    smoke-tested when thing3 lands (FR-014, 132–138, 150–153, 160–167).
11. Performance (FR-184) and a behaviour-level parity report against the reference apps (FR-183).
12. UI smoke (native/web build, headless UI tests): UI landed at `bbcc8ab` while this snapshot was
    being written; one UI empty-projection test fails on `main` (owner: thing3) — to be verified here.

## Re-verification checklist (for QA as things land)

- [ ] D1 fixed -> re-run `blood test packages/qa` (expect 22 passed, 0 failed).
- [ ] D7 decided -> align `analyze.success` and the zero-return-savings-drawdown / retirement-spend-down-order expectations.
- [ ] D5 decided -> align `contributions_cents` / `lifetime_contributions` and the employer-match / unpaid-tax-residual fixtures.
- [ ] thing1 adds `project_many` -> replace the skipped seeded-MC test and implement `planner.cli mc`.
- [ ] engine exposes settlement pass count / residual -> un-skip the convergence test.
- [ ] thing3's UI empty-projection test (initial_state carries a demo projection) -> smoke build `packages/ui`, `apps/native`, `apps/web` and record commands/output here.
