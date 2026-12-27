# BloodLoss — user guide

How to use the BloodLoss app: every screen, control and flow.

> **Draft v0 (status).** The screens are being built in `packages/ui` (UI owner: thing3); the
> native entry (`apps/native`) and the browser build (`apps/web`) are not in the repository yet.
> This guide describes the designed screens and controls as they stand in the in-progress UI code
> and in `docs/features.md`; the final screen-by-screen pass (with exact labels and screenshots)
> is done when the app is runnable and QA-verified. Where a feature depends on the engine or tax
> rules, it shows **planned** until those are implemented — results shown in the app come only
> from what the engine actually computes (today `planner.engine.project_fixed` is a stub that
> returns no rows, so the Results tab is empty until the engine lands).

---

## 1. Getting started

1. Build and launch the desktop app (see [`development.md`](development.md) §6):
   `blood build -o bloodloss && ./bloodloss` — or open the browser build served by
   `scripts/serve-web.sh`.
2. The app opens with the **built-in demo plan** already loaded so the screens are not empty:
   a single US filer (Alex, born 1986, retires at 65, life expectancy 90, salary $95,000), a
   checking/savings account, a brokerage account, a 401(k) with an employer match, a Roth IRA,
   Social Security at 67, a pension at retirement, living expenses and travel, a mortgage and a
   home. You can edit it, **Load demo** to get it back, or **Reset** to a clean plan.
3. Your plan is a JSON document (`planner.core.Plan`). **Save** writes it to a file; **Load**
   reads one back and validates it. Nothing is sent anywhere.

## 2. The window at a glance

| Area | What it does |
|---|---|
| **Top bar** | Plan name, the four tabs **Plan · Results · Methodology · Help**, the **theme** toggle (dark/light), and the plan actions **Load demo**, **Reset**, **Save**, **Load** |
| **Status line** | Short feedback for the last action (saved, loaded, errors) |
| **Plan tab** | Every input as collapsible sections. The tab shows a badge with the number of validation errors |
| **Results tab** | Key figures and the year-by-year projection once the engine produces one; otherwise an empty state |
| **Methodology tab** | What the numbers mean and how they are computed (mirrors [`methodology.md`](methodology.md)) |
| **Help tab** | Short usage help, the demo plan, known limitations, the disclaimer |

The layout adapts to narrow windows (single column, scrollable lists). The dark theme is the
default; the theme toggle switches to light and is remembered while the app runs.

## 3. The Plan tab

Sections are accordions — click a heading to collapse or expand it. All sections start open.
Each field validates as you type: an invalid entry gets an inline message under the field and the
Plan tab badge counts it; valid edits recompute immediately.

### 3.1 Plan

- **Name** — the plan's display name.
- **Country** — United States or Canada. Account kinds must match the country (see §3.4).
- **Start year / start month** — the first simulated month; this is the plan's "today"
  (the app never reads the computer clock).
- **Filing status** — Single, Married filing jointly, Head of household (Single is the supported
  scope of the first release).
- **State tax rate** — flat placeholder state tax on ordinary income (percent).

### 3.2 Household & retirement

- **Member** — name, birth month and year, retirement age, life expectancy, salary (today's
  dollars) and salary growth (real annual raise on top of inflation). The first member is the
  primary: ages and retirement/life-expectancy time points refer to it. Add/remove member rows
  for a household (couple tax workflows are a later slice).
- **Strategy** — how retirement is triggered:
  - **Fixed age** — retire at the given age;
  - **SWR target** — retire at the first point where portfolio × withdrawal rate covers the
    year's spending and debt payments (sticky once reached).

### 3.3 Money fields

Money inputs accept what you'd type in a spreadsheet: `1,234.56`, `$1,234.56`, `1.5k`, `2M`,
`950k`, or a blank meaning zero/default. While you type you see your raw text; when the field
loses focus the value is shown formatted. Percent fields take a percentage number (e.g. `4` for
4%). Rates/decimals are stored as fractions by the app.

### 3.4 Accounts

Each account is a card with edit/remove controls; **Add account** appends one. Fields:

- **Name** and **kind** — US: Savings, Taxable brokerage, Traditional 401(k), Traditional 403(b),
  Traditional IRA, HSA, Roth 401(k), Roth 403(b), Roth IRA. Canada: RRSP, Employer RRSP, TFSA,
  RRIF, LIRA, LIF, FHSA, Non-registered.
- **Balance** — current value in today's dollars.
- **% in bonds** — 0–100; the rest is stocks. Savings ignores it and earns the cash return.
- **Cost basis** (taxable accounts; defaults to the balance) and **contribution basis** (Roth
  accounts; direct contributions) — optional; blank means default/unset.
- **Withdrawal start age** — optional; blank uses the kind's default (60 for 401(k)/403(b)/IRA,
  65 for HSA, 71 for RRSP/LIRA).
- **Expected return** — optional accumulation return override; blank uses the allocation and the
  market assumptions.
- **Owner** — which member owns the account.

### 3.5 Contribution rules

Ordered rules that decide where each month's surplus goes. **Add rule** appends one; rule fields:

- **Rank** — the order rules apply in (lower first).
- **Account** — which account to fund.
- **Amount type** — **Dollar amount** (an annual dollar target, contributed monthly),
  **% of remaining** (percent of the month's surplus left after earlier rules) or **Unlimited**
  (as much as statutory limits and the cap allow).
- **Amount / percent** — the value for the chosen type.
- **Max balance** — optional cap: the rule stops once the account reaches it.
- **Income** — optional link to an income stream (salary-linked rules).
- **Employer** — optional employer formula: **flat % of salary** (non-elective), **match tiers**
  (rate matched on employee contributions up to a percentage of salary; bounds are cumulative —
  "100% of the first 3%, 50% of the next 2%" is `1.0 up to 3` then `0.5 up to 5`), and an optional
  **annual cap** on the match portion.
- **Leftover** — what to do with surplus no rule claims: **Save** (an automatic extra-savings
  account) or **Spend** (discretionary spending).

### 3.6 Income streams

**Add income** adds a row: name, **kind** (Wages & salary, Social Security, Pension, Annuity,
Tax-free, Other income, Rental income, Self-employment), **amount per payment** (pre-tax),
**frequency** (one-time, yearly, quarterly, monthly, biweekly, weekly), **start** and **end**
time points, **inflation-adjusted** toggle (today's dollars that rise with inflation vs a fixed
nominal payment), **growth** (real growth on top of inflation), **withholding %**, and **owner**.

### 3.7 Expenses

**Add expense** adds a row: name, **amount per payment**, **frequency**, **start**/**end** time
points, **inflation-adjusted**, **growth**, and **kind** (Essential or Discretionary).

### 3.8 Debts

**Add debt** adds a row: name, **balance**, **APR** (0–40%), **interest type** (simple/compound),
**compounding** (daily/monthly, for compound), **monthly payment**, and **start** time point.

### 3.9 Physical assets

**Add asset** adds a row: name, **kind** (Primary residence / Other), **purchase price**,
optional **market value**, **real annual appreciation** (above inflation), **purchase** and
optional **sale** time points, and **payment method** — cash, or a loan with **down payment**,
**loan balance**, **APR** (0–25%) and **monthly payment** (down payment + loan must equal the
purchase price).

### 3.10 Spending

- **Mode** — **Withdrawal rate** (spend a percentage of the portfolio at retirement, pre-tax) or
  **Amount** (spend a target amount in today's dollars, after tax, grossed up for taxes).
- **Withdrawal rate** — used in WithdrawalRate mode (default 4%).
- **Annual spending** — used in Amount mode.
- **Spending steps** — in Amount mode, age-based changes: from age *N* spend $*X* (today's
  dollars). **Add step** appends one.

### 3.11 Market assumptions

Nominal annual **stock return** and **stock yield**, **bond return** and **bond yield**,
**cash return**, and **inflation** (all defaults present). Yields cannot exceed total returns.

### 3.12 Simulation settings

**Mode** — Fixed returns, Stochastic returns, Historical returns, Monte Carlo stochastic,
Monte Carlo historical; **seed**; **number of simulations**; optional **historical start year**
and **historical retirement year** overrides. (Monte Carlo and historical modes are **planned**
until the engine's providers land; only Fixed returns is in the first slice.)

### 3.13 Time points

Where a start/end field is a time point, choose among: **Start** (plan start), **Retirement**
(the primary member's retirement month), **Life expectancy** (plan end), a **date** (year and
month) or an **age** (the primary member's birthday month in the year they reach that age).
Recurring income and expenses need an end time point (choose Life expectancy for lifelong).

## 4. The Results tab

*Status: **planned** — the tab is laid out and reads `planner.engine.project_fixed`, which is a
stub returning no rows today. It shows an empty state ("the engine is not implemented yet")
until the engine lands.*

When the engine lands, Results shows (from `docs/features.md` FR-130–FR-138):

- **Key figures** — success, retirement age, years to retirement, portfolio at retirement, final
  portfolio, bankruptcy age, lifetime taxes and penalties, total shortfall, retirement spending.
- **Year-by-year table** — one row per year: age, phase, balances, income, expenses,
  contributions, withdrawals, taxes, shortfall, inflation index.
- **Charts** — portfolio/net worth over time (and later the other chart views: cash flow, taxes,
  returns, contributions, withdrawals, Monte Carlo bands).
- **Warnings** — validation and planning callouts (life expectancy vs retirement age,
  contribution limit exceeded, portfolio runs out early, missing-input checklist).
- Every figure is in **nominal dollars**, with a **today's-dollars** equivalent for headline
  numbers; the rules version (`rules_id`) and return assumptions are shown with the results.

## 5. The Methodology tab and Help tab

- **Methodology** — a plain-language page generated from the engine's constants showing the
  rules in effect (brackets and their tax year, standard deduction, RMD table and ages,
  withdrawal order, assumptions, and what is not modelled). The full reference is
  [`methodology.md`](methodology.md).
- **Help** — how to use the app, the known limitations (§7), the disclaimer: BloodLoss is an
  educational planning tool, **not financial, tax or legal advice**.

## 6. Saving, loading and sharing

- **Save** writes the whole plan as a pretty-printed JSON file (schema version, timestamp, plan
  name) — the same document described in [`agent-guide.md`](agent-guide.md) §2. **Load** reads
  a file back, validates every field and shows readable errors for anything invalid; unknown
  fields are ignored and older same-version documents fill missing defaults. The file can be
  edited by hand, kept in version control, or produced by the CLI.
- Nothing is stored on a server; the plan never leaves your machine unless you copy the file.
- The browser build has no file dialogs: there Save copies the JSON to the clipboard or
  downloads it, and Load pastes JSON (to be finalised when `apps/web` lands).

## 7. Browser build differences

- The browser build runs the same engine compiled to WebAssembly and the same screens; all
  computation is local.
- No filesystem access: saving/loading is via download/upload or clipboard.
- First load needs the page assets; once loaded the app works offline (full PWA install and
  service-worker caching are a later slice, FR-165).

## 8. Known limitations (what the first usable release does **not** do)

- **Not a finished product yet** — see [`features-status.md`](features-status.md) for what
  actually works today.
- **US federal only** at first; state tax is a flat placeholder rate; ACA/IRMAA, itemized
  deductions, credits and benefit rules beyond the documented ones are later slices.
- **Single member** flow; couple filing (MFJ / even split) and survivor scenarios come later.
- **Canada** (provincial tax, CPP/OAS) is a later slice.
- **Monte Carlo and historical backtests** arrive with the engine's providers; only fixed
  returns is in the first slice.
- **No bundled market data** — historical datasets must be licensed and attributed first.
- No sync, accounts, sharing or AI assistant in the core (all optional, later, off by default).
- **Not financial, tax or legal advice.**
