# Retirement planner — unified feature & use-case specification

Status: **draft v0.1 (2026‑12‑27)** — the master feature list the new implementation is built against.

## 0. Sources and how to read this

| Tag | Meaning |
|---|---|
| **IGN-nnn** | Requirement observed in [`schelskedevco/ignidash`](https://github.com/schelskedevco/ignidash) (AGPL‑3.0) — see `docs/research/ignidash-features.md` (166 items) |
| **MJC-nnn** | Requirement observed in [`mjcrepeau/retirement-planner`](https://github.com/mjcrepeau/retirement-planner) (no license — all rights reserved) — see `docs/research/mjcrepeau-retirement-planner-features.md` (159 items) |
| **BOLD** | Commercial benchmark [Boldin](https://www.boldin.com) (closed source) — see `docs/research/boldin-features.md` |
| **ARCH** | Architecture proposal from the `architect` session — `ARCHITECTURE.md`, `DECISIONS.md` |

**License note (ARCH §"Clean-room", DECISIONS D-002):** this list is a *behavior inventory*. Do not copy source, tests, tax tables, CSVs, UI copy or wording from either repo. Tax tables and historical market data must come from authoritative primary sources with attribution.

**Priorities**

- **P0** — must be in the first usable release (MVP). Without it the tool cannot answer "will my money last?" credibly.
- **P1** — should be in the first public version; the references already do it and it materially changes answers or trust.
- **P2** — v2 / roadmap; benchmark-level breadth (Boldin parity, reference roadmaps).
- **P3** — later / backlog.

Use cases referenced as `UC-nn` live in `docs/use-cases.md`.

---

## 1. Product scope & principles

1. **A plan → projection → analysis loop**, local-first, no account needed (MJC‑001, ARCH D‑008).
2. **The calculation core is pure and deterministic**: `plan + scenario + jurisdiction rules + return stream (+ seed) → projection`. No I/O, clock or RNG outside versioned providers (ARCH).
3. **Two jurisdictions from the requirements**: US first, Canada second; country modules own all tax/benefit/account-type rules (MJC‑002/003, ARCH D‑004).
4. **Monthly ledger, annual tax settlement** (IGN‑059, ARCH D‑005).
5. **Every number is explainable**: formula + derivation + versioned tax year shown in the UI.
6. **Both references are feature *sources*, not code templates** (see §0 license note).

---

## 2. Feature requirements (unified, deduplicated)

Coverage columns: ✅ has it, ◐ partial/different, — absent. Priority in the last column.
§3 lists the places where the two references disagree and a decision is needed.

### A. Plan, household & data model

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-001 | A **plan** is one self-contained, schema-versioned document: country, timeline/profile, accounts, income streams, expenses, debts, physical assets, contribution rules, market assumptions, tax settings, simulation settings. It is the unit that is saved, loaded, cloned, validated and simulated. | ✅ | ✅ | ✅ | P0 |
| FR-002 | **Plan management**: list with status badge (In progress / Success / Failed from a fixed-returns run), create blank, clone, rename, delete (guard: not the last or default plan), set default, auto-create a default "‹name›'s Plan" on first use; sensible plan-count cap. | ✅ IGN‑138‑140 | — | ✅ | P1 |
| FR-003 | **Household/couple data model from day one**: members with own birth date, retirement, planning end; accounts/incomes owned by a member; filing unit. v1 may ship a single-member workflow but must not need a redesign for couples (ARCH D‑003). | — (roadmap Q2) | ◐ spouse flag | ✅ | P0 (model) / P1 (UI) |
| FR-004 | **Filing status**: US Single / Married Filing Jointly / Head of Household; Canada single vs "taxed as a couple" (even-income-split best case, documented as such). **Scope open (D-003):** Single is P0; whether MFJ / even-split ships in M0 or M1 is decided by D-003 (M0 is a single-person US flow). | ✅ IGN‑056 | ✅ MJC‑041/042/077 | ✅ | P0 (Single) / D‑003 (MFJ) |
| FR-005 | **Country mode** US (USD) / CA (CAD): switching country asks confirmation, resets country-specific entities to that country's defaults, keeps economic assumptions; a plan saved in one country can be loaded in the other with validation and a warning. | — | ✅ MJC‑002/003/124 | — | P1 |
| FR-006 | **Defaults & templates**: per-country default profile/assumptions/accounts; demo templates ("Standard plan", "Early retirement plan"); one-click reset to defaults (keeps country & theme) after confirmation. | ✅ IGN‑141 | ✅ MJC‑004 | ✅ | P1 |
| FR-007 | **Net-worth tracker** (optional): list of assets (typed) and liabilities with value/balance, URL, updated date; totals shown; items can be **synced** into plan accounts, debts and physical assets (synced badge; import strips sync ids that don't exist). | ✅ IGN‑011/144/145 | — | ✅ | P2 |
| FR-008 | **Validation**: every input validated by typed schema with field ranges and cross-field rules (e.g. current age 18–100, life expectancy 50–110 & > age, yield ≤ return, retirement age between current age and life expectancy, one-time items have no end date, duplicate ids rejected); readable error messages; import validation independent of form limits. | ✅ IGN‑001‑003/029/166 | ✅ MJC‑119‑125/144 | ✅ | P0 |
| FR-009 | **Privacy / local-first**: all data stays on the device by default; per-plan private flag; no telemetry required (analytics opt-in if hosted). | ◐ (server DB) | ✅ | — | P0 |

### B. Timeline & retirement trigger

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-010 | **Timeline**: birth month/year (age derived from dates, not floats), life expectancy / planning end date, current age derived precisely. | ✅ IGN‑001/002 | ✅ | ✅ | P0 |
| FR-011 | **Retirement trigger**: (a) **fixed retirement age**; (b) **SWR target** — retire when portfolio × SWR covers annual spending + debt payments (sticky once entered). | ✅ IGN‑003/004/090 | ◐ fixed age only | ◐ | P1 |
| FR-012 | **Already-retired plans** work: withdrawals start today, labels read "Portfolio today / this year"; ages have no cross-field blocking validation; a $0-balance plan still runs income/tax/shortfall. | — | ✅ MJC‑148/149 | ✅ | P0 |
| FR-013 | Per-member **contribution end age** and retirement date support (spouse retires first; accounts stop contributing at an age before retirement). | — | ✅ MJC‑018/026/152 | ✅ | P1 |
| FR-014 | **Timeline visualisation**: one line marking today, retirement, plan end, saving/retired spans, income-stream starts, benefit start ages, RMD/RRIF start, contribution end, and an early "money runs out" marker with label stacking. | — | ✅ MJC‑107/151 | — | P1 |

### C. Accounts, asset allocation & contributions (accumulation)

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-020 | **US account types**: 401(k), Roth 401(k), 403(b), Roth 403(b), Traditional IRA, Roth IRA, Taxable brokerage, HSA, Cash savings. Each maps to a tax category: tax-deferred / tax-free / taxable / cash. | ✅ IGN‑005‑009 | ✅ MJC‑011 (6 types) | ✅ | P0 |
| FR-021 | **Common account fields**: name, type, balance, owner (self/spouse), withdrawal start age, expected return (accumulation), % bonds allocation, cost basis (taxable, default = balance), contribution basis (Roth), HSA coverage (self/family), enabled/sync. | ✅ IGN‑006‑010 | ✅ MJC‑013‑020/036 | ✅ | P0 |
| FR-022 | **Canadian account types**: RRSP, Employer RRSP, TFSA, RRIF, LIRA, LIF, FHSA, Non-registered. | — | ✅ MJC‑012 | — | P1 |
| FR-023 | **Contributions**: annual dollar amount with growth rate; **% of salary** mode; per-account salary + raise override (second job / spouse); contribution end age; enabled/disabled. Dollar value of this year shown in the list. | ◐ rules | ✅ MJC‑017/018/024‑026 | ✅ | P0 (USD/yr) / P1 (rest) |
| FR-024 | **Contribution waterfall / rules** (Ignidash model): ordered rules (integer rank, drag-reorder), types **dollar amount / % of remaining / unlimited**, per-rule **max balance** cap, **income linkage**, enable/disable; plus a **base rule** for leftover cash — "save anything left" (into an auto "Extra savings" account) or "spend anything left" (discretionary expense). | ✅ IGN‑012‑018/023‑025 | — | ✅ | P1 |
| FR-025 | **Employer contributions**: flat % of salary (non-elective) + **stacked match tiers** ("100% of first 3%, then 50% of next 2%") + optional annual dollar cap; per-account salary; a simple contribution-based match (% of contribution up to $ limit) when no salary exists, auto-converted to tiers when a salary appears; formula readout ("$X this year; contribute Y% for full match"). | — | ✅ MJC‑027‑030 | ◐ | P1 |
| FR-026 | **Roth 401(k) employer money** goes to a generated pre-tax sub-account by default ("‹name› – employer (pre-tax)"); optional "employer money as Roth"; sub-account withdrawal start age rule. | — | ✅ MJC‑031‑033 | — | P1 |
| FR-027 | **Statutory contribution limits** with catch-ups, indexed by the plan's inflation assumption from the table year: 401(k)/403(b) elective deferral (50+ and 60–63 catch-ups), IRA (50+), HSA (self/family, 55+), §415(c) total additions, **mega-backdoor Roth** on Roth 401(k)/403(b); **shared-limit groups** (401k/403b & Roth variants; IRA/Roth IRA); per-person checks using the spouse flag + family HSA sharing. Behavior: **warn** when exceeded, project inputs as entered. | ✅ IGN‑020‑022 (enforce) | ✅ MJC‑034‑039/145 (warn) | ✅ | P1 |
| FR-028 | **Accumulation projection**: year-by-year `balance × (1 + r) + contributions` to the effective retirement age; per-account return during accumulation, single retirement return after retirement; contributions grow; cost basis grows with contributions. | ✅ | ✅ MJC‑016/019/020 | ✅ | P0 |
| FR-029 | **Glide path**: enable toggle, end time point (date or age), target bond allocation; linear interpolation of the target allocation over time; tax-advantaged-first rebalancing; taxable rebalances realise proportional gains and add to basis; only rebalances when drift exceeds threshold. | ✅ IGN‑051/073‑075 | — | ✅ | P2 |

### D. Income streams & benefits

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-030 | **Income stream entity**: name, amount (pre-tax), **frequency** (one-time, yearly, quarterly, monthly, biweekly, weekly — correctly prorated monthly), **timeframe** start/end as time points (now, at retirement, at life expectancy, custom date, custom age), **growth** rate + optional dollar growth limit, tax treatment, withholding, disabled. | ✅ IGN‑026‑030/036 | ◐ (monthly, age range) | ✅ | P0 |
| FR-031 | **Income tax treatments**: wages (W‑2) with required withholding %, Social Security (withholding 0/7/10/12/22), tax-free/exempt (gifts, inheritances), pension/annuity (100% ordinary), other income (100% ordinary), self-employment, rental. Each with a description and colour. | ✅ IGN‑031‑034 | ✅ MJC‑043‑045 | ✅ | P0 (wages, SS, other, tax-free) / P2 (SE, pension, rental) |
| FR-032 | **Inflation-adjusted vs fixed nominal** income streams; optional end age (inclusive, ≥ start); lifelong when blank. | — | ✅ MJC‑046/047 | ✅ | P0 |
| FR-033 | **Payroll**: FICA 7.65% on wages (with SS wage-base cap and 0.9% Additional Medicare on high wages in roadmap), withholding credited against liability, pre-tax retirement/HSA contributions deducted above the line (excluding employer match). | ✅ IGN‑035/082/089 | ✅ MJC‑077? (no FICA) | ✅ | P0 (basic) / P1 (caps) |
| FR-034 | **Pensions & annuities**: pension with survivor fraction; annuity with exclusion-ratio partly tax-free; pension Simplified Method basis recovery. | — (disabled) | ◐ stream | ✅ | P2 |
| FR-035 | **Jurisdiction-calculated benefits** (see FR‑100..115): US Social Security benefit estimate from earnings/claiming age incl. early/late adjustments, spousal & survivor benefits, WEP/GPO; Canada CPP & OAS. | — | ◐ CPP/OAS only | ✅ | P1 (CPP/OAS) / P2 (US claiming) |
| FR-036 | **Income pays for spending first**: income streams and benefits count toward the year's spending need, reducing withdrawals instead of stacking on top. | ✅ | ✅ MJC‑048 | ✅ | P0 |
| FR-037 | **Social Security claiming explorer**: compare claiming ages 62–70, breakeven, present-value estimate, couple strategies. | — | — | ✅ | P2 |

### E. Expenses, spending & budget

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-040 | **Expense entity**: name, amount, frequency, timeframe (same time points/frequencies as income), growth rate + limit, disabled. | ✅ IGN‑037/038 | ◐ via spending steps | ✅ | P0 |
| FR-041 | **Spending modes**: (a) **SWR** — spend SWR × portfolio at retirement (pre-tax); (b) **target amount** — annual spending in today's dollars (after tax) with **age-based spending steps** ("from age N spend $X", steps ≤ retirement ignored, duplicates flagged, one-click add defaulting to +10 yrs at 80%). Spending grows with inflation. | — | ✅ MJC‑085‑088 | ✅ | P0 (SWR) / P1 (amount+steps) |
| FR-042 | **Spending gross-up & shortfall**: in amount mode gross up withdrawals iteratively until spending + tax settles (convergence tolerance, max passes, acceleration); record yearly **spending shortfall**, carry unfunded amounts, set **portfolio depletion age** at the first short year; empty portfolio covered by income is not depleted. | ✅ IGN‑069 | ✅ MJC‑089‑091 | ✅ | P0 |
| FR-043 | **Expense categories & budgeting**: essential vs discretionary ("must spend" / "like to spend"), Basic vs Detailed budgeter, categories for charts. | — | — | ✅ | P2 |
| FR-044 | **One-time & periodic expenses**: one-time (inheritances, windfalls, big purchases) and every‑N‑years expenses (car replacement, home projects); expense **phases** (e.g. go-go / slow-go / no-go; CCRC transition; education costs). | ◐ one-time | — | ✅ | P1 (one-time) / P2 (periodic, phases) |
| FR-045 | **Healthcare costs**: Medicare premiums & tiering, IRMAA surcharge (2-year MAGI lookback), ACA premium tax credits, long-term-care cost assumptions; HSA withdrawals for qualified medical expenses tax-free; delay-Medicare option. | — (roadmap) | — | ✅ | P2 |
| FR-046 | **Charitable giving & QCDs**: QCDs from IRAs (≥70½) count toward RMD, excluded from income; deductible charitable gifts (itemized). | — | — | ✅ | P2 |
| FR-047 | **Property/local taxes and deductible expenses** (SALT, mortgage interest, medical expense floor → itemized). | — | — | ✅ | P2 |
| FR-048 | **Savings rate** per year displayed (savings ÷ income) and **withdrawal rate** per year (withdrawals ÷ reconstructed beginning-of-year portfolio). | ✅ IGN‑119/134 | — | ✅ | P1 |

### F. Debts

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-050 | **Debt entity**: name, balance, APR (0–40%), interest type simple/compound, compounding frequency daily/monthly (required for compound), monthly payment, start time point, disabled. | ✅ IGN‑039/040 | — | ✅ | P1 |
| FR-051 | **Amortisation**: monthly interest accrual; simple = interest carried forward, compound = capitalised; real erosion of fixed payments by inflation; stop when paid; payoff estimate ("X yrs Y mo" / "Never (payment too low)"). | ✅ IGN‑041‑044 | — | ✅ | P1 |
| FR-052 | **Debt in cash flow**: payments are outflows reducing surplus available to contribute; debt start balance financed as unsecured debt; lump-sum payments; paydown strategy (avalanche/snowball) optional. | ✅ IGN‑044/061 | — | ✅ | P1 |
| FR-053 | **Link debt to net-worth liability** and to a physical-asset loan (see FR‑060). | ✅ IGN‑045 | — | ✅ | P2 |

### G. Physical assets & real estate

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-060 | **Physical asset entity**: name, type (primary residence / other), purchase price, optional current market value, real annual appreciation (−30%…20%), purchase time point ("now" = already owned / at retirement / custom), sale time point ("never" / at life expectancy / at retirement / custom), payment method **cash** or **loan** (down payment, loan balance, APR 0–25%, monthly payment; down payment + loan = price for future purchases). | ✅ IGN‑046‑050 | — | ✅ | P1 (basic) |
| FR-061 | **Sale & tax**: sale proceeds become cash, gain taxed, Section 121 exclusion only for primary residences ($250k/$500k); ownership status pending/owned/sold; equity tracked. | ✅ IGN‑049/085 | — | ✅ | P1 |
| FR-062 | **Real-estate scenarios**: sell primary residence and buy/rent a new one, multiple relocations, relocate to an already-owned property, keep former home as rental, refinance, early mortgage payoff, home improvement plan, reverse mortgage. | — | — | ✅ | P2/P3 |
| FR-063 | **Rental income** modelling (with depreciation/passive rules simplified at first). | — | — | ✅ | P2 |

### H. Withdrawal engine & retirement phase

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-070 | **Month-by-month simulation loop** with an explicit, documented, tested order of operations: advance month → RMDs (first month of tax year) → market returns/yields & inflation → income → expenses → physical assets → debts → contributions/withdrawals → year-end tax settlement & row capture. | ✅ IGN‑059 | ✅ (annual) | ✅ | P0 |
| FR-071 | **Withdrawal ordering — US**: RMDs → fill the low bracket (standard deduction + top of 12%) → Roth → taxable (gains only) → HSA → more pre-tax → early-access fallback (penalty-free first). **Under 59½ variant**: savings → taxable → Roth contributions (basis only) → 401k → 403b → IRA → Roth earnings → HSA. Never withdraw more than the year's remaining need during bracket-fill (no conversions silently). | ✅ IGN‑064‑066 | ✅ MJC‑066/068/069 | ✅ | P0 |
| FR-072 | **Withdrawal ordering — Canada**: RRIF/LIF minimums → fill top of first federal bracket (14%) → TFSA → non-registered (50% inclusion) → more registered → early-access fallback; no early-withdrawal penalties. | — | ✅ MJC‑067/071 | — | P1 |
| FR-073 | **Configurable drawdown order / strategy**: user-defined account order, proportional withdrawals, tax-deferred-first, taxable-first, bracket-filling target, guardrails. | — (roadmap) | — (fixed order) | ✅ | P1 (order) / P2 (guardrails) |
| FR-074 | **RMDs**: SECURE 2.0 start age 73 (born <1960) / 75 (born ≥1960), IRS Uniform Lifetime Table (73→26.5 … 120→2.0), per pre-tax account, applied at the start of each tax year; proceeds to an auto "RMD savings" account or treated as ordinary income & withdrawal; RMDs still due from accounts configured to start later. | ✅ IGN‑070/071 | ✅ MJC‑057/063 | ✅ | P0 (US) |
| FR-075 | **Canadian minimum withdrawals**: RRSP/LIRA convert at 71, first minimum at 72, existing RRIF/LIF every year; percentage by age on Jan 1 — `1/(90−age)` below 71, CRA table 71–95, 20% from 95; FHSA treated as registered. | — | ✅ MJC‑059/060 | — | P1 |
| FR-076 | **Withdrawal start ages**: per-account start age (default per type, stored only when non-default, validated); smart defaults (penalty-free age 60 for US penalty accounts, retirement age capped at RMD/RRIF age otherwise); an account owing a minimum is always available from that minimum's start age; form hints + early-withdrawal warning. | — | ✅ MJC‑061‑064 | ◐ | P1 |
| FR-077 | **Cost basis & basis ordering**: taxable withdrawals realise gains by **pro-rata cost basis** ratio; Roth withdrawals draw contribution basis first then earnings (earnings flagged for penalty before 59½). | ✅ IGN‑067/068 | ✅ MJC‑019/070 | ✅ | P0 |
| FR-078 | **Penalties**: 10% early-withdrawal penalty on US pre-tax withdrawals before 59½ (wherever in the order), 10% on Roth earnings before 59½, 20% on HSA before 65, per-account penalty detail; none in Canada; Rule of 55 and **72(t)/SEPP** distributions (P2) bypass. | ✅ IGN‑086 | ✅ MJC‑070/071 | ✅ | P0 (US 10%) / P2 (SEPP) |
| FR-079 | **Roth conversions**: user-entered conversions and strategy modes (bracket-fill to top of a chosen bracket, fixed amount, IRMAA-limit, lowest lifetime tax, highest estate value), conversion treated as ordinary income, 5-year rule, pro-rata, conversion ladder. | — (roadmap) | — | ✅ | P2 |
| FR-080 | **Portfolio sufficiency**: (a) show "portfolio at retirement / portfolio today" with real equivalent and per-group breakdown; (b) **required portfolio** in amount mode via binary search / scaling of the projected mix until spending lasts to life expectancy (null if wildly unattainable), shown as surplus / shortfall / on-target; (c) **sustainable annual & monthly withdrawal**; (d) depletion age overall and per account. | ✅ IGN‑112 | ✅ MJC‑091‑097 | ✅ | P1 |
| FR-081 | **Sequencing/ordering of phases**: phase each year is Accumulation / Retirement / Bankrupt (sticky SWR retirement; bankrupt when portfolio ≤ ~$0.10), with retirement age, years to retirement, bankruptcy age and years to bankruptcy. | ✅ IGN‑090‑092/112 | — | ✅ | P0 |
| FR-082 | **Excess income / surplus handling**: repay prior shortfall from surplus first, then contribute per contribution waterfall/base rule; leftover as savings or discretionary spending. | ✅ IGN‑062/063/088/024/025 | — | ✅ | P0 |

### I. Taxes & benefits — United States

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-090 | **Federal ordinary income tax** from versioned, citable bracket tables by filing status (Single, MFJ, HOH), indexed each year from the table year by the plan's inflation assumption; report effective and top marginal rates. | ✅ IGN‑078 | ✅ MJC‑072 | ✅ | P0 |
| FR-091 | **Standard deduction** (by filing status, indexed) applied before brackets, greedily to ordinary income then capital gains. | ✅ IGN‑083 | ✅ MJC‑073 | ✅ | P0 |
| FR-092 | **Itemized deductions** (P2): mortgage interest, SALT cap, charitable, medical above AGI floor; `max(standard, itemized)` per year. | — | — | ✅ | P2 |
| FR-093 | **Long-term capital gains** 0/15/20% stacked on taxable ordinary income (US), with qualified vs non-qualified dividend split; short-term gains as ordinary (approximation configurable). | ✅ IGN‑079 | ✅ MJC‑074 | ✅ | P0 |
| FR-094 | **Net Investment Income Tax** 3.8% on the lesser of net investment income or MAGI above $200k/$250k/$200k (thresholds fixed by law). | ✅ IGN‑080 | ✅ MJC‑075 | ✅ | P1 |
| FR-095 | **Taxable Social Security** via provisional income: 0 / 50% / up to 85% tiers; thresholds frozen (Single/HOH 25k/34k, MFJ 32k/44k). | ✅ IGN‑081 | ✅ MJC‑055/056 | ✅ | P0 |
| FR-096 | **FICA & payroll** (see FR‑033): 7.65% wages; wage-base cap and Additional Medicare tax 0.9% over $200k/$250k; self-employment tax (12.4% + 2.9% on 92.35%, half deductible) — P2. | ◐ | — | ✅ | P1 (FICA), P2 (SE tax) |
| FR-097 | **Capital loss deduction** capped at $3,000/yr with unlimited carry-forward, carry-over restored each tax convergence iteration. | ✅ IGN‑084 | — | ✅ | P1 |
| FR-098 | **Section 121 exclusion** on primary residence sale applied as adjustment (see FR‑061). | ✅ IGN‑085 | — | ✅ | P1 |
| FR-099 | **State & local income tax**: state selection with state-specific bracket/retirement-income-exemption rules; SALT interaction with federal AGI (converge together); interim: user-entered flat state rate on ordinary income excluding Social Security + capital gains. | — (roadmap) | ◐ flat rate | ✅ | P1 (flat placeholder) / P2 (50 states) |
| FR-100 | **Tax credits** (child, saver's, education) with refundable/non-refundable & phase-out; AMT; estate/gift tax; step-up in basis at death. | — | — | ◐ | P3 |
| FR-101 | **Annual tax settlement with iterative convergence**: withdrawals used to pay tax can themselves create taxable income; iterate to a tolerance (≤ ~10 passes / $1, documented), withholdings credited, taxes due vs refund; refunds flow back through the contribution waterfall / discretionary spending; record an unresolved residual warning if it does not converge. | ✅ IGN‑087‑089 | ✅ MJC‑089 | ✅ | P0 |
| FR-102 | **Tax reporting aggregates**: annual AGI, taxable income, ordinary income, capital gains, dividends, investment income, retirement distributions, tax-free income, SS income and taxable % of SS, deductions/adjustments, taxes by type (federal income, FICA, cap gains, NIIT, penalties); lifetime totals by type; lifetime effective rate (taxes ÷ gross income). | ✅ IGN‑115/120 | ✅ MJC‑112/157 | ✅ | P0 |
| FR-103 | **Social Security benefit modelling**: benefit entered at claiming age or computed from earnings; early-claim reduction and delayed retirement credits; spousal, survivor, disability, earnings test, WEP/GPO (Fairness Act). | — | ◐ stream only | ✅ | P1 (stream) / P2 (claiming) |
| FR-104 | **IRMAA** (2-year lookback MAGI surcharges, bracket/tier insight), **ACA premium tax credits** (MAGI vs FPL, cliff), **Medicare premium** itemisation. | — (roadmap) | — | ✅ | P2 |

### J. Taxes & benefits — Canada

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-110 | **Federal tax**: indexed brackets (14 / 20.5 / 26 / 29 / 33%) with the basic personal amount as a non-refundable credit at the lowest rate. | — | ✅ MJC‑078 | — | P1 |
| FR-111 | **Provincial/territorial tax** for all 13 jurisdictions: brackets, BPAs, Ontario surtax (20%/36% tiers), Quebec federal abatement 16.5%, per-province indexation exceptions (fixed ON high-income thresholds). | — | ✅ MJC‑079‑082/084 | — | P1 |
| FR-112 | **Capital gains inclusion** at 50%, stacked on ordinary income (no separate CG brackets). | — | ✅ MJC‑082 | — | P1 |
| FR-113 | **RRIF/LIRA/LIF/FHSA minimum withdrawals** (see FR‑075). | — | ✅ MJC‑059/060 | — | P1 |
| FR-114 | **CPP**: annual amount at 65, start age 60–70 (clamped), −0.6%/mo early, +0.7%/mo late, 100% taxable. | — | ✅ MJC‑050/054 | — | P1 |
| FR-115 | **OAS**: amount at 65, start 65–70 (+0.6%/mo deferral), +10% from 75, recovery tax (clawback) 15% of prior-year income over the indexed threshold, capped at OAS; report gross and clawback separately. | — | ✅ MJC‑051‑054 | — | P1 |
| FR-116 | **Couple/splitting**: "taxed as a couple" = twice the tax on half the household income; double bracket-fill target; halve OAS means-test income; hint explaining the simplification. | — | ✅ MJC‑042/150 | — | P1 |
| FR-117 | **Tax-table indexation** from the tables' own year; fixed (unindexed) thresholds exactly as law. | — | ✅ MJC‑083/084 | — | P1 |

### K. Market assumptions, returns & simulation modes

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-120 | **Market assumptions**: nominal stock return & dividend yield, bond return & yield, cash return, inflation rate; validation yield ≤ return; Fisher preview of implied real return. | ✅ IGN‑053‑055 | ✅ (returns per account + inflation) | ✅ | P0 |
| FR-121 | **Return providers (pluggable)**: (a) **fixed/deterministic**; (b) **stochastic seeded** — per-asset volatilities, correlation matrix via Cholesky, log-normal/ normal draws around the user's expectations; (c) **historical backtest** — attributed monthly dataset (returns + inflation + yields), contiguous windows, start-year override, retirement-year override, wrap-around and range provenance. | ✅ IGN‑095‑104 | ◐ (return scenarios) | ✅ | P0 (fixed) / P1 (MC + historical) |
| FR-122 | **Simulation modes**: fixed returns · single stochastic · single historical · Monte Carlo stochastic · Monte Carlo historical (default 500 runs, configurable); seed (positive int), "regenerate" with random seed; "Notable historical years" hint card. | ✅ IGN‑057/093‑102 | — | ✅ | P1 |
| FR-123 | **Deterministic RNG contract**: engine-independent, seeded, versioned generator; path identity independent of worker scheduling (ARCH D‑006); exact raw-word test vectors + documented tolerance for transformed floats. | ✅ IGN‑101 | ◐ mulberry32 tests | — | P1 |
| FR-124 | **Return scenarios** (Conservative / Expected / Optimistic): shift every return by configurable spreads (default 2 pts), floor at −99%, view-only switch, stated in exports. | — | ✅ MJC‑098‑100 | ◐ pessimistic/optimistic | P1 |
| FR-125 | **Parallel execution**: run Monte Carlo chunks in a worker pool (cores − 1), merge in a worker, progress count, cancel superseded runs. | ✅ IGN‑105‑107 | — | — | P1 |
| FR-126 | **Editable volatility/correlation assumptions** (the references hard-code them). | — | — | — | P2 |

### L. Outputs: metrics, charts, tables, drill-down

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-130 | **Single-run key metrics**: success, retirement age, years to retirement, portfolio at retirement, final portfolio, bankruptcy age & years, lifetime taxes & penalties by type, progress to retirement, monthly/annual spending, "portfolio lasts", taxes in retirement, early-withdrawal penalties, sustainable withdrawal, required portfolio. | ✅ IGN‑112‑116 | ✅ MJC‑092‑097 | ✅ | P0 |
| FR-131 | **Multi-run metrics**: probability of success (success definition stated, denominator stated), means, chance of retiring / of bankruptcy, min/max retirement & bankruptcy ages, per-year percentile bands (P10–P90), phase distribution shares; success colour bands. | ✅ IGN‑111‑116/125/126 | — | ✅ | P1 |
| FR-132 | **Charts** (selectable views, time range 10/20/30/full, reference lines): net worth/portfolio over time (stacked by account, tax category, asset class, equity, debt); cash flow (surplus/deficit, incomes, expenses, savings rate); taxes (annual/cumulative, AGI, taxable income, ordinary, cap gains, SS taxable %, rates, penalties) with bracket/NIIT threshold overlays; returns (real rates, CAGR, gains, inflation); contributions (by category, employer match); withdrawals (by category, RMDs, withdrawal rate, realized gains, shortfall) with RMD marker; Monte Carlo fan/percentile chart; phase distribution area/bar chart; donut composition at retirement. | ✅ IGN‑117‑126 | ✅ MJC‑101‑106 | ✅ | P0 (core 3–4 charts) / P1 (rest) |
| FR-133 | **Tables**: single-run year-by-year tables by category (net worth, cash flow, taxes, returns, contributions, withdrawals) with typed columns; accumulation tables (Summary / Balances / Contributions); retirement tables (Income & spending, Withdrawals, Remaining balances, Tax details, Income streams); Monte Carlo "All simulations" table and "Yearly results" aggregate table; lifetime total footers; collapsible regions; CSV per active view. | ✅ IGN‑127‑131 | ✅ MJC‑021/022/110‑113 | ✅ | P0 (single-run yearly) / P1 (rest) |
| FR-134 | **Monte Carlo exploration**: sort runs by final value / retirement age / bankruptcy age / mean stock return / early-retirement stock return; quick-select percentiles; drill down from a row or percentile into the full single simulation and back (breadcrumb, ⌘/Ctrl+Esc). | ✅ IGN‑108‑110 | — | ◐ | P1 |
| FR-135 | **Real vs nominal**: every figure produced in nominal dollars; real ("today's dollars") equivalent for headline figures; deflate per year (not the nominal total) for real aggregates; `Inflation Factor`/Real columns in exports; real CAGR. | ◐ | ✅ MJC‑094/116/156 | ✅ | P0 (headline "today's dollars") / P1 (full) |
| FR-136 | **Explainability**: click a key figure/headline → formula + step-by-step derivation + context; methodology tab generated from engine constants; info tooltips on input fields. | — | ✅ MJC‑095/126‑128/142 | — | P1 |
| FR-137 | **Warnings & callouts**: life expectancy ≤ current/retirement age; portfolio runs out early with fix suggestions; contribution-limit exceeded; spending shortfall; missing inputs checklist ("Prepare your simulation": timeline, filing status, income, expense, account). | ✅ IGN‑137 | ✅ MJC‑108/109/034 | ✅ | P0 (checklist) / P1 |
| FR-138 | **Results chrome**: footer disclaimer; date/dollar-basis/currency/country stamps; state the active return scenario; show "Historical year" mapping column in backtest mode. | ✅ IGN‑131/132/136 | ✅ MJC‑113/129 | — | P1 |

### M. Scenarios, plans & comparison

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-140 | **Scenarios**: create scenario variants of a plan (override facts like retirement date, spending, allocation, claim ages, withdrawal strategy, return assumptions), compare side-by-side with shared base data; "apply to plan". | — (placeholder) | ◐ return scenario view | ✅ (10) | P1 (clone plan) / P2 (true compare) |
| FR-141 | **Undo history**: full-plan snapshot before each mutation (max ~10), undo with ⌘Z/Ctrl+Z, restore newest. | ✅ IGN‑143 | — | — | P2 |
| FR-142 | **Onboarding**: first-run tour explaining dashboard / simulator / insights / resources; demo plan shortcut; Help & Known limitations page. | ✅ IGN‑146/147 | — | ✅ | P2 |

### N. Persistence, import/export & print

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-150 | **Local persistence** with autosave on change, schema version + migrations, all-or-nothing multi-key writes with rollback, cross-tab reload coherence, one-time "couldn't save" dialog, legacy field migrations (e.g. single SS field → stream). | — | ✅ MJC‑005‑010 | — | P0 |
| FR-151 | **JSON save/load**: dated pretty-printed file of the whole plan + schema version + timestamp; load validates every field with readable errors, drops unknown fields, rejects >1 MB and newer schema versions, accepts older with defaults, preview confirmation modal (country, counts, ages, saved date, cross-country warning), rejects reserved/duplicate ids, country-compatible account types; clipboard copy/paste JSON import/export. | ✅ IGN‑142 | ✅ MJC‑119‑125 | — | P0 |
| FR-152 | **CSV export** of the active table view: RFC 4180, UTF‑8 BOM, CRLF, header first, raw numbers (currency to cents, rates to 10 dp), metadata block after blank line, spreadsheet-formula neutralisation, nominal + Real + Inflation factor columns, file naming. | — | ✅ MJC‑114‑116 | — | P1 |
| FR-153 | **Print / Save-as-PDF report**: cover, plan inputs, summary with charts, accumulation, retirement, taxes, year-by-year tables, full methodology; hidden off-screen render in light palette with animations off. | — | ✅ MJC‑117/118 | — | P1 |
| FR-154 | **Sync / sharing** (not local-first): accounts, multi-device sync, view-only plan sharing with spouse/advisor, document vault. | ✅ (server) | — | ✅ | P3 |

### O. UI/UX, accessibility & platform

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-160 | **Navigation & screens**: dashboard/plans, planner/simulator (inputs | results), insights, compare, help, settings; marketing & legal pages only if hosted. | ✅ IGN‑163/164 | ◐ single page | ✅ | P0 (planner) / P2 (rest) |
| FR-161 | **Input editing**: accordion sections with summary readouts (accounts, profile, income streams, assumptions), forms with inline validation errors, reset/save per dialog, number input formatting (thousands grouped at rest, raw while focused, k/m/b suffix, blank = default), tooltips, add/edit/disable/delete lists, empty states. | ✅ IGN‑166 | ✅ MJC‑141‑146 | ✅ | P0 |
| FR-162 | **Results presentation**: tabs/category selector, collapsible regions, chart tooltips, responsive (stacked single column on small screens, mobile menu, scrollable tables with sticky column, folding toolbar), smooth but reduced-motion-aware animation, touch handling. | ✅ IGN‑161/160 | ✅ MJC‑130‑140 | ✅ | P0 (responsive) / P1 (polish) |
| FR-163 | **Theme**: System / Light / Dark following OS live, applied before first paint and persisted; theme-color meta. | ✅ | ✅ MJC‑130‑132 | ✅ | P1 |
| FR-164 | **Accessibility**: focus-trapped modals with restore, keyboard operable controls, screen-reader values for key figures, `prefers-reduced-motion` and `prefers-reduced-transparency`, sufficient contrast. | — | ✅ MJC‑094/140/147 | — | P1 |
| FR-165 | **PWA / offline**: installable manifest, service worker caching the app shell, network-first pages, stale-while-revalidate assets. | — | ✅ MJC‑133/134 | — | P1 |
| FR-166 | **Keyboard shortcuts** (undo, leave drill-down), feedback drawer, help centre. | ✅ IGN‑143/147/162 | — | ✅ | P2 |
| FR-167 | **Deployment**: static hosting (GitHub Pages / any host with base path) and/or Docker; optional self-host server build. | ✅ IGN (Docker/self-host) | ✅ MJC‑155 | — | P0 (static) / P1 (Docker) |

### P. AI assistant & insights (optional, pluggable — not in core)

| ID | Requirement | IGN | MJC | BOLD | Pri |
|---|---|---|---|---|---|
| FR-170 | **AI chat per plan**: streamed markdown answers grounded in plan data, key metrics and (toggleable) full simulation results; persisted conversations (title, timestamps, includeSimData), delete, single in-flight guard; system prompt states modelled vs not-modelled capabilities and keeps answers educational. | ✅ IGN‑151‑154 | — | ✅ | P2 |
| FR-171 | **AI insights**: generate a streamed analysis with an optional supplemental prompt (≤250 chars) and a disclaimer; persist, paginate, regenerate, delete. | ✅ IGN‑155/156 | — | ✅ | P2 |
| FR-172 | **Cost controls**: AI usage limits (daily cost, weekly/monthly budget, max insights per day), self-host bypass; token usage recorded per message. | ✅ IGN‑157/158 | — | — | P2 |
| FR-173 | **Programmatic access**: local MCP server / JSON API so an external assistant can read the plan, run projections/scenarios and fetch results. | — | — | ✅ (dev API) | P3 |

### Q. Non-functional / engineering requirements (from ARCHITECTURE.md)

| ID | Requirement | Ref | Pri |
|---|---|---|---|
| FR-180 | **Pure core**: `project(plan, scenario, rules, returns)` and `project_many(...)` are deterministic and free of I/O, clock, OS randomness and UI; providers return rates only; jurisdiction rules calculate tax/benefit facts only; analysis consumes immutable results. | ARCH | P0 |
| FR-181 | **Units & conventions**: integer minor-unit ledger; rates as decimals; every amount declares **real(base_year) or nominal** basis; monthly steps on calendar dates with a documented month-boundary convention; effective monthly rates by `(1+annual)^(1/12)−1`; one documented rounding rule (nearest cent, ties away) at posting boundaries; tax-year settlement Jan–Dec. | ARCH D‑005 | P0 |
| FR-182 | **Versioned rules & data provenance**: jurisdiction tables carry source, year/version, units, attribution, checksums; every result records ruleset id, provider, seed, table versions; no runtime network fetches. | ARCH, DECISIONS D‑002/D‑007 | P0 |
| FR-183 | **Testing**: independently authored hand-checked acceptance fixtures; behavior-level parity report against reference apps (per-field delta/tolerance, explained differences); invariant/property tests (no negative balances, conservation, determinism, limits, holding); tax bracket-boundary tests per pinned table year; RNG raw-word parity vectors; historical dataset checksum + hand-computed cumulative checks; reviewed golden updates only. | ARCH, MJC‑154 | P0 |
| FR-184 | **Performance**: a single-life monthly projection fast enough to run on every input change; 500-run Monte Carlo in seconds, parallel and cancellable; memory-bounded streaming summaries. | ARCH, IGN‑105 | P1 |
| FR-185 | **Extensibility**: new jurisdiction (Canada) without touching the engine loop; new account type, income type, expense, return provider without engine edits; schema versioning for portable plan documents; one engine reused by web UI (Wasm), CLI and server. | ARCH D‑001/D‑004 | P0 |
| FR-186 | **Clean-room / licensing gate**: no copied code, tests, tables, CSVs, fixtures, copy or presentation from the references; documented provenance for every dataset; product licence decided before importing anything (DECISIONS D‑002). | ARCH D‑002 | P0 (before code) |
| FR-187 | **UX quality bar**: modern, calm, "results typeset on the page, controls float above" aesthetic; mobile-first usability; no dead-end screens; explainable numbers everywhere. | MJC README | P1 |

---

## 3. Reference conflicts to resolve (decide, don't blend silently)

| # | Topic | Ignidash | mjcrepeau | Recommendation |
|---|---|---|---|---|
| C‑1 | **Time step** | monthly loop with annual tax close | annual rows, year-at-a-time | Monthly ledger, annual tax settlement (ARCH D‑005) — gives correct timing of RMDs, dividends, contributions; tax math is annual anyway |
| C‑2 | **Dollar basis** | everything simulated in real dollars | nominal, with real shown per figure | Explicit per-amount basis; ledger nominal, display real — learn from both (ARCH D‑005) |
| C‑3 | **Withdrawal order** | fixed asset-type order (pre/post 59.5) | 7-step tax-aware order (RMD → fill 12% → Roth → taxable → HSA → pre-tax → fallback) | Tax-aware default of mjcrepeau as the US strategy, with ignidash's pre‑59½ variant as fallback branch; configurable strategy later (FR‑073) |
| C‑4 | **Contribution limits** | enforced silently truncating | warnings only, projected as entered | Warnings by default + optional "cap contributions" switch; show the offending year |
| C‑5 | **Contribution mechanics** | ordered waterfall rules (rank, % remaining, caps, income link) | flat per-account contribution + employer formula | Waterfall rules as the general model; a single account contribution is the trivial case; employer formula from mjcrepeau |
| C‑6 | **Historical data** | NYU/Shiller 1928–2024, random start years, wrap | — | Same methodology, but re-source/verify dataset licences (D‑007) |
| C‑7 | **Retirement trigger** | fixed age or SWR-target (sticky) | fixed retirement age | Both (FR‑011) |
| C‑8 | **Couple model** | none (roadmap) | spouse flag + "taxed as couple" split + per-account salary | Household model from day one; ship a documented even-split couple mode first, real two-member filing later (D‑003). Resolve whether MFJ/even-split is M0 or M1 — a household schema alone is not a couple tax workflow |
| C‑9 | **Country scope** | US-only (international feasibility doc) | US + Canada | US federal first (M1), Canada next (M4); keep jurisdiction interface generic |
| C‑10 | **Tax data year** | 2026 (OBBBA) | 2027 projected | Always versioned; ship with latest official year + indexed projection year, state which is which |
| C‑11 | **AI features** | core (Convex + Azure OpenAI, paid) | none | Out of the core; a thin optional adapter over a pure engine + local plan (FR‑170..173) |
| C‑12 | **Persistence** | Convex server DB, auth | localStorage only | Local-first by default; optional sync later (D‑008) |

---

## 4. Delivery slices (maps to ARCHITECTURE milestones — Slice 0 gates, M0 US MVP‑0, M1 US MVP‑1, M4 Canada; M2/M3 reserved by the architect for assigned V2 work)

**Slice 0 — scaffolding (before code):** decide language (D‑001), licence/provenance (D‑002), household scope (D‑003), tax scope (D‑004). Write the clean-room behaviour spec from §2 + authoritative tax sources. *(Owner: Moalam.)*

**M0 — deterministic core (MVP-0):** FR‑001, 008, 009, 010, 012, 020, 021, 023(basic), 028, 030, 031(basic), 032, 036, 040, 041(SWR), 042, 070–072, 077, 078(US 10%), 081, 082, 090, 091, 093, 095, 101, 102, 120, 121(fixed), 130(core metrics), 132(core charts), 133(single-run yearly), 135(headline), 137(checklist), 150, 151, 161, 162, 167, 180, 181, 182, 183, 185, 186.
→ *A single US person can enter accounts/income/expenses, see a year-by-year fixed-return projection with federal tax, withdrawal order, RMDs and a real "will it last" answer, saved locally and explained.*

**M1 — first jurisdiction full (MVP-1):** all US sections: FR‑011, 013, 014, 024, 025, 026, 027, 033, 041(amount+steps), 044(one-time), 050–052, 060–061, 073, 074, 076, 080, 094, 097, 098, 099(flat), 121(MC+historical), 122–125, 131, 134, 136, 138, 140(clone), 152, 153, 154, 163–165, 184, 187.
→ *Feature-complete US single/joint planner, fixed + Monte Carlo + historical backtest, exports & print report, explainable numbers.*

**M4 — Canada:** FR‑005, 006, 022, 035(CPP/OAS), 072, 075, 110–117, plus country switch/reset and Canadian templates.

**V2 / roadmap (P2 — Boldin-parity breadth):** FR‑003(real couples), 004(HOH), 007, 029, 031(pension/SE/rental), 034, 037, 043–047, 053, 062, 063, 073(guardrails), 079, 092, 099(all states), 100(partial), 103, 104, 126, 141, 142, 160(rest), 166, 170–172.

**Later (P3):** FR‑100 (AMT/estate/step-up), 154, 173, 043 advanced budgeting, document vault, advisor tooling.

---

## 5. Traceability

- Source inventories: `docs/research/ignidash-features.md` (IGN‑001…166), `docs/research/mjcrepeau-retirement-planner-features.md` (MJC‑001…159), `docs/research/boldin-features.md` (BOLD‑001…028).
- Architecture & decisions: `ARCHITECTURE.md`, `DECISIONS.md` (from the `architect` session).
- Use cases & journeys: `docs/use-cases.md` (UC‑01…UC‑20).
- Every FR in §2 is realised by one or more reference requirements; where neither reference has it, the requirement is a Boldin benchmark or an ARCH requirement.
