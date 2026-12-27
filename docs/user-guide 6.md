# BloodLoss — user guide

How to use the BloodLoss app: every screen, control and flow.

Status of the app at commit `9a42f58` (engine 0.2.0): the shared screens (`packages/ui`), the
native desktop entry (`apps/native`) and the browser build (`apps/web`, Wasm) are on `main`;
`blood check` passes and the UI's headless tests run (`blood test packages/ui` → 19 tests, 1
failing at the time of writing: "a plan with no rows shows the empty projection note" — the
engine returns rows for every valid US plan). Labels and behaviour below are taken from
`packages/ui/draw_root.blood`, `draw_plan.blood`, `draw_results.blood`, `apply.blood`,
`state.blood`, `apps/native/main.blood` and `apps/web/`. The calculation behind the screens is
the engine's fixed-return US projection (`planner.engine.project_fixed` + `analyze`) — see
[`methodology.md`](methodology.md).

---

## 1. Getting started

**Desktop (native).** Build and run:

```sh
scripts/build-native.sh        # builds ./bloodloss-native (macOS arm64; Windows experimental)
./bloodloss-native
```

(The script runs `blood pkg lock` and `blood build -o ../bloodloss-native` inside `apps/native`.)
The window is titled **BloodLoss** (1200 × 800) and opens with the **minimal plan** already
projected and validated (UC-01 start-here checklist): one member (age 35 in 2026, retires at 65,
life expectancy 90), one Savings account with $10,000, no income, no expenses, 4% withdrawal-rate
spending. **Load demo** swaps in the richer built-in demo plan (`planner.core.demo_us()`):

- one member (Alex, born June 1986, retires at 65, life expectancy 90, salary $95,000, 1% real
  raise);
- accounts: Checking & savings, Brokerage (taxable, cost basis $85,000), 401(k), Roth IRA
  (contribution basis $40,000);
- income: Social Security from age 67 ($2,400/month), Pension from retirement ($18,000/yr);
- expenses: Living expenses $60,000/yr from retirement, Travel $8,000/yr from retirement to
  age 80;
- a Mortgage debt and a primary-residence Home;
- contribution rules: 401(k) $23,000/yr with a 50% match up to 6% of salary, Roth IRA $7,000/yr,
  Brokerage 20% of remaining surplus; leftover Save; 4% withdrawal-rate spending.

**Browser (Wasm).**

```sh
scripts/build-web.sh           # builds apps/web/surface.wasm
scripts/serve-web.sh [port]    # serves apps/web at http://localhost:8080/
```

The browser build runs the same screens and the same engine locally. It keeps the plan **in
memory for the session only** — there is no file save/load and no local persistence in the browser
(see §6).

## 2. The window at a glance

| Area | What it does |
|---|---|
| **Top bar** | **BloodLoss** title · **Plan name** field (edits `plan.name` live) · the four tabs **Plan · Results · Methodology · Help** · the status line (last action's feedback) · a **"N to fix"** warning badge when there are inline field errors · a **"N plan check"** badge when `planner.core.validate` reports plan issues · **Light/Dark** theme toggle (shows the theme it switches to) · **Load demo** · **Save** · **Load** · **Reset** |
| **Body** | The active tab, or the **import preview dialog** ("Load this plan?" — shows what would load, with **Replace plan** / **Cancel**) while a loaded file waits for confirmation |
| **Footer** | "Planning estimates only — not tax, legal or investment advice." plus the currency symbol, country, start year-month and "Fixed returns" |

The dark theme is the default; **Light/Dark** switches the palette for the session.

**Recompute.** Every valid edit recomputes the projection immediately: the projection comes from
`planner.engine.project_fixed`, the headline cards from `planner.engine.analyze` (the same numbers
as the CLI), and the Plan check list from `planner.core.validate`. The UI never computes financial
figures itself. An invalid edit shows a message under the field, leaves the stored value
unchanged, and the "to fix" badge counts it.

## 3. The Plan tab

Two panes on wide windows (≥ 900 pt): the **inputs** column on the left (scrollable, 500 pt) and
the **summary** column on the right; on narrow windows they stack into one scroll.

At the top of the Plan tab, a **Plan check** panel lists any `planner.core.validate` issues for
the current plan ("Plan check — N issue(s) to review", one bullet per message); it is hidden when
there are none.

The summary column shows the four headline metric cards (§4.1), the **Portfolio balance over
time** chart (stacked by account + Total), and the hint "Open the Results tab for income, tax and
year-by-year detail." When the engine returns no rows it shows a "No projection yet" card instead.

The inputs are eight collapsible sections. Click a header to collapse or expand it; each header
shows a short summary (e.g. "Alex · 2026 start · retire at 65", "4 accounts", "3 rules"). List
rows have an **Add …** button and a **Remove** button.

### 3.1 Profile & timeline

- **Country** — shown as a read-only value with the badge "US federal rules only in this build"
  (the engine rejects Canada plans until the Canada rules are wired; the UI offers only US).
- **Start year** and **Start month (1-12)** — the first simulated month; the plan's "today".
- **Leftover** — what to do with unclaimed surplus (Save / Spend, §3.6).
- **Filing status** (Single / Married filing jointly / Head of household) and **Flat state tax
  rate %** (flat placeholder state tax).
- **Member 1** (Add member / Remove): **Name**, **Birth month**, **Birth year**,
  **Retirement age**, **Life expectancy**, **Salary $/yr** (today's dollars), **Real raise %/yr**.
  The first member is the primary: ages, retirement and life-expectancy time points, and the
  simulation horizon refer to it.
- **Retirement strategy** — **Fixed age** (a retirement age) or **SWR target** (a withdrawal
  rate). *The engine currently uses only the fixed age; the SWR target falls back to the member's
  retirement age (planned).*

### 3.2 Accounts

Cards with **Add account** / **Remove**: **Name**, **Account type** (US: Savings, Taxable
brokerage, Traditional 401(k)/403(b)/IRA, HSA, Roth 401(k)/403(b)/IRA; Canada: RRSP, Employer
RRSP, TFSA, RRIF, LIRA, LIF, FHSA, Non-registered), **Balance $**, **Bonds % (0-100)** (the rest
is stocks; Savings earns the cash return), **Cost basis $** (taxable; blank = the balance),
**Contribution basis $** (Roth), **Withdraw age** (blank = default by kind), **Return override %**
(blank = blended from the market assumptions), **Kind** / **Excluded** (disabled) controls.

*Note: the engine does not yet enforce "Withdraw age"; the withdrawal order and tax character are
the same at every age except for penalties (under 60 / HSA under 65).*

### 3.3 Income streams

**Add income** / **Remove**: **Name**, **Income type** (Wages & salary, Social Security, Pension,
Annuity, Tax-free, Other income, Rental income, Self-employment), **Amount per payment $**,
**Frequency** (one-time, yearly, quarterly, monthly, biweekly, weekly), **Starts** and **Ends**
time points (an end left blank means lifelong), **Inflation-adjusted** toggle, **Real growth
%/yr**, **Withholding %**.

Time points are typed/picked as: `Start`, `Retirement`, `LifeExpectancy`, `Age 67`, or
`Date 2030-01`.

### 3.4 Expenses & spending

- **Expense cards** (**Add expense** / **Remove**): **Name**, **Amount per payment $**,
  **Frequency**, **Starts**/**Ends**, **Inflation-adjusted**, **Real growth %/yr**, **Kind**
  (Essential / Discretionary; *classification only in M0*).
- **Retirement spending**: **Spending rule** — **Target withdrawal rate %** (SWR mode, spent on
  the portfolio at retirement, growing with inflation) or **Annual spending $ (today's dollars)**
  (Amount mode, grossed up for tax).
- **Spending changes by age** (**Add change** / **Remove**): **From age** and **Annual amount $**
  (today's dollars). Steps at or below the retirement age are ignored.

### 3.5 Debts & physical assets

- **Debts** (**Add debt** / **Remove**): **Name**, **Balance $**, **APR %**, **Interest**
  (Simple / Compound), **Compounding** (Daily / Monthly), **Monthly payment $**, **Starts** time
  point. *M0: the engine accrues monthly interest on the declining balance and capitalises it for
  both interest types.*
- **Physical assets** (**Add physical asset** / **Remove**): **Name**, **Asset kind** (Primary
  residence / Other), **Purchase price $**, **Market value $**, **Real appreciation %/yr**,
  **Purchased** (time point), **Sold** (blank = never), **Payment** (Cash or Loan: **Down
  payment $**, **Loan balance $**, **Loan APR %**, **Loan payment $/mo**). *M0: stored and
  validated, but **not simulated** by the engine yet (no purchase/sale cash flows, appreciation or
  §121 exclusion).*

### 3.6 Contribution rules

**Add rule** / **Remove**: **Order (rank)**, **Account** (Choose account), **Amount rule**
(fixed annual dollar amount / percent of surplus / unlimited), the amount or percent, **Stop at
balance $**, **Linked income #** (1-based index of an income stream; blank for none), and
**Employer contribution**: **Flat % of salary**, match tiers (**Match % of your contribution**,
**Match up to % of salary** — percent points, 6 = 6%, cumulative bound), **Annual match cap $**,
toggle on/off. **Leftover** — what to do with unclaimed surplus: Save (to the first Savings
account or an automatic "Extra savings" bucket) or Spend. Rules apply in rank order each month
while accumulating. Add an account before adding rules.

*Units: employer percentages are percent **points** (3 = 3% of salary). Rank order and the
waterfall run in the engine; drag-reorder is not in the UI yet.*

### 3.7 Market assumptions

Nominal annual **Stock total return %**, **Stock yield %**, **Bond total return %**, **Bond
yield %**, **Cash return %**, **Inflation %** (defaults 7/1.5/4/3.5/3/2.5). Yields cannot exceed
total returns. The section header shows the current assumptions. Fixed-return simulations use
these nominal returns; the stochastic and historical modes use the simulation settings below.

### 3.8 Tax & simulation

**Filing status** (Single / Married filing jointly / Head of household), **Flat state tax rate %**,
and a read-only **Simulation mode** note: "Fixed returns — this build runs only the deterministic
fixed-return projection. Monte Carlo and historical backtest modes are not offered yet." (The plan
model still has `simulation` fields; the engine has seeded stochastic and Monte Carlo entry points
(`project_stochastic`, `project_many`), but the app does not offer them yet, and historical modes
are rejected without a licensed dataset.)

## 4. The Results tab

Shows the four headline cards, three charts and the year-by-year table for the current plan.

### 4.1 Headline cards

| Card | Value | Sub-line |
|---|---|---|
| **Portfolio at retirement** | total balance at the start of the retirement year (compact, nominal) | "at age N · N years away" |
| **Lasts to** | "Age N" (no shortfall) or "Runs short" | "no shortfall across the plan" / "shortfall at age N" (red) |
| **Retirement spending** | retirement spending total | "per year in retirement (nominal)" |
| **Lifetime taxes** | sum of yearly total tax | "incl. $N penalties" |

With no projection the cards show "–" and "load or edit a plan".

### 4.2 Charts

- **Portfolio balance over time** — stacked by account (legend lists account names + Total) with
  a caption of the peak and the year/age range.
- **Income vs spending by year** — two series, Income and Spending, with the peak per year.
- **Taxes by year** — total tax per year (nominal), with the peak.

All charts and amounts are nominal (in today's purchasing power only where stated).

### 4.3 Year-by-year projection table

Columns: **Year, Age, Phase, Balance, Income, Expenses, Taxes, Withdrawals, Shortfall** (compact
money, nominal). Phase reads "Accumulate", "Retired" or "Shortfall" (bankrupt). A footer line
summarises lifetime contributions, withdrawals, growth and taxes.

## 5. The Methodology and Help tabs

- **Methodology** — a static summary: how a projection runs (monthly calendar ledger, annual tax
  settlement Jan–Dec, integer cents and decimal rates), account growth by allocation (bonds/stock/
  cash, per-account return override), contribution rules and employer formula, withdrawal order
  and income streams, spending modes and gross-up, year-versioned rules tables (`planner.us` /
  `planner.ca`), nominal-ledger note, percentage conventions, a "This run" line (years, ages,
  retirement age, rules id, engine version) and a "Not modelled" note (state-by-state tax beyond
  the flat state rate, estate/gift tax, AMT, non-fixed return modes on this screen). The full
  reference with sources is [`methodology.md`](methodology.md).
- **Help** — getting started (demo plan loads on start; Load demo/Reset; two-pane Plan tab;
  Results tab contents; Save/Load behaviour), field formats (dollar amounts `25000`, `25,000`,
  `25k`, blank optional amounts, percentages typed as `4.5`, bond share 0–100, time points, an
  end left blank means lifelong, contribution rule linking by 1-based income index, invalid
  entries leave the stored value unchanged and count in the top bar), and notes (planning and
  education only — not advice; the browser build has no file save/load and no local persistence;
  nothing leaves your machine either way).

## 6. Saving, loading, resetting

- **Desktop app**: **Save** writes the whole plan as pretty-printed JSON **atomically** to
  `$BLOODLOSS_PLAN` if set, otherwise `~/bloodloss-plan.json`, and the status line confirms
  ("Saved to …" / "Could not write …"). **Load** reads that file and opens the **import preview
  dialog** ("Load this plan?"): a summary of what would load (name, country/currency, start
  month, member/account/income/expense/debt/asset/rule counts, the primary member's age and
  dates, issue count) plus any migration warnings; **Replace plan** confirms, **Cancel** leaves
  the current plan untouched. The status line then shows "Loaded \"name\"" or the reason the
  file was rejected. There is one save slot (no file picker).
- **Import rules** (`planner.ui.decode_plan`): an empty file, a file larger than **1 MB**, JSON
  that does not match the plan schema, or a newer `schema_version` are rejected with a readable
  reason and the current plan is not replaced; older schema versions are migrated forward and
  reported as warnings.
- **Browser build**: Save/Load only show "Saving is available in the desktop app" / "Loading is
  available in the desktop app". The plan lives in memory for the session.
- **Load demo** restores the built-in demo plan; **Reset** starts an empty single-member plan.
- The saved JSON is the same `Plan` document described in [`agent-guide.md`](agent-guide.md) §2 —
  it can be produced by `planner.cli` (`example`) and edited by hand.

## 7. Browser build differences

- Same screens and the same engine (Wasm); all computation is local.
- No file save/load and no persistence: the plan is lost when the tab closes.
- The first load needs `index.html`, the JS host (`apps/web/js/`), `ui.wgsl` and
  `apps/web/surface.wasm`; after that the app runs in the page.

## 8. Known limitations

- **Engine 0.2.0 in this app**: the app shows the fixed-return US federal projection. The engine
also has seeded stochastic projections and a Monte Carlo summary (`project_many`), but they are
not wired into the app yet; historical modes are rejected (no dataset) and `planner.cli mc`
exits 3. Canada plans are rejected visibly (`rules_id` `unsupported-country:ca`).
- **Not modelled by the engine yet**: physical assets, the SWR-target retirement trigger,
  withdrawal-start-age enforcement, multiple members (only the first is simulated), employer
  money for a Roth 401(k) in a separate pre-tax sub-account, contribution-limit warnings,
  itemized deductions, credits, IRMAA/ACA, Canada's rules.
- **Debts**: monthly interest is capitalised for both simple and compound types.
- **US federal only**; state tax is a flat placeholder rate.
- **Charts**: three nominal charts on the Results/Plan tabs; fuller chart views and category
  tables are later slices (see `docs/features-status.md`).
- **The app is early software** — expect changes; check `docs/features-status.md` for what works.
- **Not financial, tax or legal advice.**
