# BloodLoss — user guide

How to use the BloodLoss app: every screen, control and flow.

Status at commit `9a11e` (engine **0.0.1**; code `46c4e18`/`1dc42ef`): the shared screens (`packages/ui`), the native
desktop entry (`apps/native`) and the browser build (`apps/web`, Wasm, installable PWA) are on
`main`; `blood check` passes; `blood test` → 408 picked, 408 passed, 0 failed, 0 skipped.

**Palette (`9dadb62`, switcher moved to the Appearance popover in `0a45899`)** — the default
palette is **Red** (classic crimson), one of **five** palettes chosen from the **⚙ gear button's
"Appearance" popover**: **Red (default), Violet, Blue, Emerald, Amber**, each a named row with a
colour swatch and a ✓ on the active one. Dark Red: accent `#EF4444`, hover `#F87171`,
primary button `#DC2626`, accent text `#FCA5A5`, page `#141012`, cards `#1E1A1B`, nested
`#262122`. Light Red: accent `#C52B30`, hover `#A51F25`, tint `#FEF2F2`, page `#FFFAFA`, white
cards. Status colours stay green / amber / rose. The earlier violet palette is still available as
**Violet**. Theme (Dark / Light) and palette live in the same Appearance popover and apply
instantly; they are remembered across restarts on the desktop app (kept in the session file, §6);
there is no OS-follow "System" mode yet, and the browser does not persist them. The web shell
follows the Red default palette (`b2c7daf`): `theme-color` `#EF4444`, manifest background and page
background `#141012`.

**Visual pass (`44827be`, from thing3's notes — historical, superseded by the Red-default look
above; no control or label renames)** — screens, labels and flows below are unchanged; the look was:

- **Colours — violet primary.** Dark theme: accent `#8B5CF6` (hover `#A78BFA`, button fill
  `#7C3AED`, accent text / active tabs `#C4B5FD`), page background `#14121F`, cards `#1E1B2E`,
  nested cards/fields `#262238`. Light theme: accent `#6D28D9` (hover `#5B21B6`), tint `#F5F3FF`,
  background `#FAF9FF`, white cards. Status colours: ok green (`#4ADE80` dark / `#15803D`
  light), warn amber (`#FBBF24` / `#B45309`), danger red (`#F87171` / `#DC2626`). Charts: violet
  total/primary, categorical teal / amber / blue / pink / green series.
- **Layout**: 8 pt spacing scale; cards 12 pt radius, 16 pt padding; nested cards 10 pt radius,
  12 pt padding; page title 19 pt semibold, section titles 15.5 pt semibold under violet
  chevrons, metric values 26 pt bold; inputs soft-filled with a 1 pt hairline and 8 pt radius;
  pill tab strips on a soft track (active tab violet tint + violet text); buttons — Primary =
  violet fill, Secondary = soft surface, Ghost = text only, danger ("Remove") = quiet red text;
  Plan form sections are a header plus cards; tables are zebra-striped with right-aligned
  numbers; warning / plan-check callouts are tinted rather than bordered; dropdown selects
  expand inline (not as an overlay).
- **Title bar**: the native macOS app reserves a **36 pt top strip and 78 pt left inset** for
  the traffic lights (the top bar sits below/right of them); the browser build has the compact
  top bar (inset 0). All drawing is shared — the inset is just data passed by `apps/native`.
- The UI headless suite has 29 tests (including an inset test). Labels and behaviour below are taken
from `packages/ui/{draw_root,draw_plan,draw_results,apply,state,store,widgets,enums}.blood`,
`apps/native/{main,store}.blood` and `apps/web/`. The screens project with
`planner.engine.project_fixed`, take headline numbers from `planner.engine.analyze` and the check
list from `planner.core.validate` — the UI never computes financial figures itself. See
[`methodology.md`](methodology.md) for how the numbers are produced.

---

## 1. Getting started

**Desktop (native).** Build and run:

```sh
scripts/build-native.sh        # builds ./bloodloss-native (macOS arm64; Windows experimental)
./bloodloss-native
```

(The script runs `blood pkg lock` and `blood build -o ../bloodloss-native` inside `apps/native`.)
The window is titled **BloodLoss** (1200 × 800) and opens with the **minimal plan**
(`planner.core.minimal_plan`, the UC-01 "start here" checklist): one member (age 35 in 2026,
retires at 65, life expectancy 90), one Savings account with $10,000, no income or expenses, 4%
withdrawal-rate spending — already projected and validated. **New from template → Standard** (in
the Plan tab's template row) swaps in the richer built-in demo plan (`planner.core.demo_us()`):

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
memory for the session only** — there is no file save/load and no persistence in the browser
(see §6 and the persistence note in §7).

## 2. The window at a glance

| Area | What it does |
|---|---|
| **Top bar** (`0a45899`, `191f728`, `46c4e18`) | Left: the **brand lockup** (blood-drop mark + the **BloodLoss** wordmark; the drift-forever sheen arc was removed so an idle window asks for no frames — on **native** the mark plays a **one-shot sheen sweep** (~20 `BrandTick` steps from the native shell timer, then static; 0% CPU after settle) and in the **browser** it is static (`191f728`, `46c4e18`); under 960 pt only the mark shows) · the **Plan name** field (edits `plan.name` live) · the five tabs **Plan · Results · Methodology · Help · Report** in a fixed-width slot (they never shrink when dialogs open) · **"N to fix"** / **"N plan check"** badges. Right: the primary **Save** button · a **⋯** menu (**Save report** · **Load plan…** · **Reset plan…**) · a **⚙** button opening the **Appearance** popover (Theme Dark/Light + the five palette rows; closes on Escape or a click outside). Status feedback appears as a **transient toast in the bottom-right**, not in the bar, so the bar never reflows |
| **Body** | The active tab; notes/callouts (Plan check, Prepare your simulation, Runs short, Contribution limits, settlement line) sit below the top bar in the content area; **modal dialogs** (import preview, Reset confirmation, unsaved changes, explain) are centred overlays that reserve no layout |
| **Footer** | "Planning estimates only — not tax, legal or investment advice.  Nominal dollars ($)  ·  United States [· Province]  ·  Start 2026-1  ·  <Fixed returns | Stochastic (seed S) | Monte Carlo (N runs, seed S)>  ·  Scenario <Pessimistic | Average>  ·  Rules <rules_id>" (Canada adds the province; rules id `us-federal-2026.v1` or `ca-2026.v1`) |

The dark theme and the Red palette are the defaults; Theme (Dark/Light) and Palette are chosen in
the **⚙ Appearance** popover and apply instantly.

**Recompute (`24e1b4b`).** The projection comes from `planner.engine.project_fixed`, the
headline cards from `planner.engine.analyze` (the same numbers as the CLI), the Plan check list
from `planner.core.validate`. Typing is **debounced** (≈300 ms, coalesced): a valid edit marks the
projection pending and schedules a recalculation, the mode line shows `· updating…` until it
runs, and the UI never stalls on a keystroke (plan-name edits and rejected edits do not
recalculate). **Monte Carlo never runs on edits** — press **Run Monte Carlo**. An invalid field
edit shows a message under the field, leaves the stored value unchanged, and counts in
"N to fix".

**Blocked plans.** If `planner.engine.unsupported_reason(plan)` says the engine cannot project
this build's rules for the plan (a Canada plan, or a historical simulation mode), the screens show
that message in a warning card instead of cards/table/metrics; the rest of the UI stays usable.

## 3. The Plan tab

Two panes on wide windows (≥ **1080 pt**): the **inputs** column on the left (scrollable, 500 pt)
and the **summary** column on the right; below 1080 pt the inputs stack above the summary in one
scroll.

At the top of the Plan tab, a **Plan check** panel lists any `planner.core.validate` issues
("Plan check — N issue(s) to review", one bullet per message); it is hidden when there are none.

The summary column shows the four headline cards (§4.1), the **Portfolio balance over time** chart
(total + up to three account stack lines, area, retirement marker) and the hint "Open the Results
tab for income, tax and year-by-year detail." With no projection (only for blocked plans) a
"No projection yet" card appears.

The inputs are eight collapsible sections. Click a header to collapse or expand it; each header
shows a short summary (e.g. "Alex · 2026 start · retire at 65", "4 accounts", "3 rules"). List
rows have an **Add …** button, a **Remove** button, and (accounts, income, expenses, debts,
assets, rules) an **Off** toggle that disables the item without deleting it.

### 3.1 Profile & timeline

- **Start year** and **Start month (1-12)** — the first simulated month; the plan's "today".
- **Country (tax rules)** — tabs **United States / Canada** (the plan's `country`; the rules id
  becomes `us-federal-2026.v1` or `ca-2026.v1`). With **Canada** selected, each member card adds
  the Canadian fields: **Province (Dec 31)** (dropdown of the 13 provinces/territories),
  **CPP $/yr at 65 (0 = none)**, **CPP start age (60-70)**, **OAS $/yr at 65 (0 = none)**,
  **OAS start age (65-70)**. Couple ("taxed as a couple", even split) = **Filing status: Married
  filing jointly**. Account kinds must match the country (a US plan cannot hold RRSPs etc.).
- **Leftover** — what to do with unclaimed surplus: **Save** (first Savings account or an
  automatic Extra savings bucket) or **Spend**.
- **Retirement strategy** — tabs **Fixed retirement age** (with the age field) or **SWR target**
  (with a target withdrawal rate). *The engine currently retires at the fixed age; an SWR-target
  strategy falls back to the member's retirement age (planned).*
- **Household members — Member 1 — primary and Spouse / Partner** (`af9344d`, `b590ae9`,
  `72da1f6`): **Add spouse** adds a second member card titled **Spouse / Partner** (hidden once
  there are two; the plan supports up to two members). Each card carries **Name**, **Birth
  year**, **Birth month**, **Retirement age**, **Life expectancy**, **Salary $/yr** (today's
  dollars), **Real raise %/yr**; for US plans also **Social Security at FRA $/yr** (hint
  `0 = none`), **Claim age (62-70)** on one row with **Benefit type** (Retired worker / Spouse /
  Survivor) under it; for Canadian plans **CPP $/yr at 65** (hint `0 = none`),
  **CPP start age (60-70)**, **OAS $/yr at 65** (hint `0 = none`), **OAS start age (65-70)**,
  with **Province (Dec 31, household)** on Member 1 only
  (the province is household-level). **Remove** / **Remove spouse** deletes a member (one member
  always remains).
  - **How a two-member household runs**: the primary retires at the plan's retirement strategy
    age; the **spouse keeps working until their own Retirement age** even after the primary
    retires, and contribution rules on the spouse's accounts keep running until then (employer
    match and salary-linked limits use the owner's salary; **Stop contributions at age** still
    uses Member 1's age). Each member's salary and benefits (salary, SS, CPP, OAS) **stop at that
    member's Life expectancy**; the simulation runs to the **longer** life expectancy and all
    Results charts/tables cover the whole household (the Age column stays Member 1's age;
    Retirement / Life expectancy time points and withdrawal-order age checks refer to Member 1;
    lifelong income streams run to the household horizon). RMD / RRIF minimums use the **account
    owner's** age; US joint taxes combine both members (spouse wages count on Married filing
    jointly only; Social Security payroll cap applies per person; the age-65+ standard-deduction
    add-on applies per member 65+, $1,650 each on a joint return; the 0.9% Additional Medicare
    surtax uses combined wages over $250k MFJ).
  - **Simplifications**: **no automatic survivor benefit step-up** (the survivor keeps only their
    own benefit — add extra income streams to model more), **retirement spending is unchanged
    after a death**, and the **filing status is unchanged**. See methodology §2.2a.

### 3.1a "Prepare your simulation" checklist and warnings

A **Prepare your simulation — k of 5 ready** callout (Plan summary and Results; hidden when all
five are ready) lists the checklist items with a ✓ or ○ and a hint for any missing one: **Timeline** (add a member: birth year, retirement age, life expectancy),
**Filing status** (in Tax & simulation), **Account** (add at least one account in Accounts),
**Income** (add a salary or an income stream, e.g. Social Security), **Expenses** (add an expense
or set retirement spending).

**Contribution limits exceeded** (FR-027/137): when a statutory limit group is over its annual
limit, a callout lists each breached group (first year it was exceeded, limit vs contributed) from
`YearRow.limit_breaches` — the projection still uses your inputs as entered (warn-only).

When the plan has a shortfall, a warning callout explains it in plain language with fix
suggestions: "Portfolio runs out at age N — total shortfall $X" or "Spending shortfall of $X —
some years cannot be fully funded" (Monte Carlo: "N of M runs fell short (P% probability of
success)"), with suggestions such as "Retire two or more years later than age N", "Lower the
target withdrawal rate below R%", "Spend less in retirement: lower the withdrawal rate below R%"
or "…lower the annual amount (currently $X)", "Add a contribution rule in Contribution rules"
and "Contribute more, or add a contribution rule with a higher amount or % of surplus".

### 3.1b Roth conversions (US plans — "Roth conversions" section)

The eighth Plan section **Roth conversions** (Canadian plans ignore these rules; a note says so):
**Add rule** / **Remove** / **Off** toggle per rule — **From (pre-tax account)** dropdown (or "First
enabled pre-tax" when blank), **To (Roth account)** dropdown (or "First enabled Roth"), **From
age**, **To age**, and the amount rule **Fixed amount** (`cents`) or **Fill bracket up to rate %**
(converts as much as keeps the top ordinary marginal rate at or below that US bracket). The yearly
table gains a **Roth conv** column; conversions happen at year-end (see methodology §10.11).

### 3.2 Accounts

Cards with **Add account** / **Remove** / **Off**: **Name**, **Account type** (dropdown; 17
kinds — US: Savings, Taxable brokerage, Traditional 401(k)/403(b)/IRA, HSA, Roth
401(k)/403(b)/IRA; Canada: RRSP, Employer RRSP, TFSA, RRIF, LIRA, LIF, FHSA, Non-registered;
account types must match the country), **Balance $**, **Bonds % (0-100)** (the rest is stocks;
Savings earns the cash return), **Cost basis $** (taxable; blank = the balance), **Contribution
basis $** (Roth), **Withdraw age** (blank = default by kind), **Return override %** (blank =
blended from the market assumptions), **Stop contributions at age** (blank = never; employee and
employer contributions to that account stop once your age reaches it), and — for Roth 401(k) /
Roth 403(b) accounts — the toggle **Employer match goes into Roth (off: pre-tax employer
sub-account)**, and — when the plan has two members — **Owner** tabs **Member 1 | Spouse**
(writes `Account.owner`; the owner's age drives RMD / RRIF minimums and the owner's wages drive
salary-linked contribution limits). *The engine does not enforce "Withdraw age" yet.*

### 3.3 Income streams

**Add income** / **Remove** / **Off**: **Name**, **Income type** (Wages & salary, Social
Security, Pension, Annuity, Tax-free, Other income, Rental income, Self-employment), **Amount per
payment $**, **Frequency** (one-time, yearly, quarterly, monthly, biweekly, weekly), **Starts**
and **Ends** time points (an end left blank means lifelong), **Inflation-adjusted** toggle, **Real
growth %/yr**, **Withholding %**; with two household members, **Owner** tabs **Member 1 | Spouse**
(writes `IncomeStream.owner`).

**Income presets** (`72da1f6`, below the list, editable afterwards as any other stream):
- **Add inheritance / windfall** — a one-time **Tax-free** stream at **Age 65**, **$50,000**,
  inflation-adjusted, named "Inheritance / windfall".
- **Add supportive income** — a yearly **Tax-free** stream from **Start**, **$12,000/yr**,
  inflation-adjusted, named "Family support / other income" (family support, gifts, etc.).

### 3.4 Expenses & spending

- **Retirement spending**: **Spending rule** tabs — **Withdrawal rate** (SWR % applied to the
  portfolio at retirement, growing with inflation) or **Annual amount** (today's dollars, after
  tax, grossed up for tax).
- **Withdrawal order in retirement**: tabs **Default (tax-aware) · Tax-deferred first · Taxable
  first · Roth / TFSA first · Proportional · Custom order** (FR-073; minimums such as RMDs always
  come first). *Custom order* adds a field **Custom order: account ids, comma-separated**.
- **Spending changes by age** (**Add change** / **Remove**): **From age** and **Annual amount $**
  (today's dollars). Steps at or below the retirement age are ignored.
- **Other expenses** (**Add expense** / **Remove** / **Off**): **Name**, **Amount per payment $**,
  **Frequency**, **Kind** (Essential / Discretionary — classification only in M0), **Starts**,
  **Ends**, **Real growth %/yr**, **Inflation-adjusted**.

### 3.5 Debts & physical assets

- **Debts** (**Add debt** / **Remove** / **Off**): **Name**, **Balance $**, **APR %**, **Interest**
  (Simple / Compound), **Compounding** (Daily / Monthly), **Monthly payment $**, **Start** time
  point. *Engine: monthly interest on the declining balance is capitalised for both interest
  types.*
- **Physical assets** (**Add physical asset** / **Remove** / **Off**): **Name**, **Purchase
  price $**, **Market value $**, **Asset kind** (Primary residence / Other), **Payment** (Cash or
  Loan: **Down payment $**, **Loan balance $**, **Loan APR %**, **Loan payment $/mo**), **Real
  appreciation %/yr**, **Purchased** (time point), **Sold** (blank = never). *Stored and
  validated, but **not simulated** by the engine yet (no purchase/sale cash flows, appreciation
  or §121 exclusion).*

### 3.6 Contribution rules

**Add rule** / **Remove** / **Off**: **Account** (dropdown), **Order (rank)**, **Amount rule**
tabs — **Fixed amount** / **Percent of surplus** / **Unlimited** — plus its field, **Stop at
balance $**, **Linked income #** (1-based index of an income stream; blank for none),
**Employer contribution** toggle with **Flat % of salary**, **Match % of your contribution**,
**Match up to % of salary** (percent points: 6 = 6%, cumulative bound) and **Annual match cap $**.
Rules apply in rank order each month while accumulating (only **Unlimited** respects statutory
limits; limits are shared within 401(k)/403(b)+Roth variants, Traditional+Roth IRA, and HSA).
Add an account before adding rules.

### 3.7 Market assumptions

Nominal annual **Stock total return %**, **Stock yield %**, **Bond total return %**, **Bond
yield %**, **Cash return %**, **Inflation %** (defaults 7 / 1.5 / 4 / 3.5 / 3 / 2.5). Yields cannot
exceed total returns. The section header shows the current assumptions (e.g. "stocks 7% · bonds
4% · inflation 2.5%").

**Bond glide path** (FR-029): switch **Bond glide path (shift to the target allocation by an
age)**; when on, **Target bonds % at end age** (default 60) and **Reach target at age** (default
65) appear and write `Plan.glide_path`. Across years
each account's bond share is interpolated linearly from its own Bonds % at the plan start age to
the target at that age, then held (Savings accounts ignore it).

### 3.8 Tax & simulation

**Filing status** (Single / Married filing jointly / Head of household), **Flat state tax rate
%**, **Taxed as a couple — even income split** switch (Canada: writes `tax.income_splitting`;
ignored for US), **Prior-year income $ (OAS clawback)** (Canada year-1 OAS recovery tax input;
blank = none), and **Simulation mode** tabs: **Fixed returns / Stochastic / Monte Carlo** (written to
`plan.simulation.mode`). The screen routes by mode: Fixed returns → one deterministic path;
Stochastic → one seeded trial (trial 0 with the plan's **Random seed**); Monte Carlo →
`project_many` with the plan's **Runs (Monte Carlo)** and **Random seed**. Historical backtest
modes are not offered (rejected without a licensed dataset). The footer shows the active mode.

**Health-cost opt-ins (US only, both off by default)**: switches **Include Medicare Part B+D
premiums (age 65+)** (writes `plan.include_medicare`) and **ACA premium tax credit (before 65)**
(writes `plan.include_aca_credit`); when ACA is on, **Benchmark silver premium $/yr (0 = no
credit)** and **Family size (1–15)** appear. See methodology §10.11 for how the premiums and the
refundable credit are computed.

### 3.9 Field formats

- **Dollar amounts**: `25000`, `25,000` or `25k` (also `1.5m`); blank optional amounts mean "not
  set" (e.g. blank cost basis = the balance, blank withdrawal age = default, blank end = lifelong,
  blank sold = never, blank return override = blended).
- **Percentages** are typed as percent: `4.5` = 4.5%; bond share is 0–100.
- **Time points**: `Start`, `Retirement`, `LifeExpectancy`, `Age 67`, `Date 2030-01`.
- Invalid entries show a message under the field and leave the stored value unchanged.

## 4. The Results tab

A mode line at the top names the engine entry point that ran: `Mode: fixed returns — one
deterministic path from the market assumptions`, `Mode: stochastic — seeded trial 0, seed S`,
`Mode: Monte Carlo — N runs, seed S` (historical → "not available in this build"), followed by
`· Return scenario: <Pessimistic | Average>` (and `· updating…` while a typed edit's debounced recompute is pending).

**Return scenario switch (view-only, FR-124, two scenarios since `24e1b4b`)**: tabs **Return
scenario (Pessimistic = returns −2 pts · Average = as entered, the best case shown)** —
**Pessimistic / Average**, default **Average**. **Pessimistic** shifts stock/bond/cash returns
down by 2 points on a copy for the projection only; **Average** leaves the plan's own expected
assumptions unchanged and is **explicitly the optimistic / best case shown** (there is no
upward scenario). The choice is **never saved into the plan** and never changes your inputs
(Pessimistic floors any return at −99% and caps yields at the shifted return; inflation is
unchanged). The footer, Report tab, explain dialogs and Methodology constants read
`Scenario <Pessimistic | Average>`. **CLI:** `--scenario pessimistic|average` (aliases
`conservative|expected`; `optimistic` is rejected).

Shows the headline cards, Plan check, **tax settlement notes**, three charts and the
year-by-year table for the current plan.

### 4.1 Tax settlement notes (single-run modes: Fixed returns / Stochastic)

The screens read the settlement notes (`planner.engine.project_*_detailed` → `SettlementNote`
per tax year) and show:

- a quiet line when every year converged: **"Tax settlement: all N tax years converged (up to P
  withdrawal pass(es) per year for tax)."**
- otherwise a card **"Tax settlement — K year(s) ended with tax unpaid"** listing each such year
  as "• YEAR: unpaid tax $X after N withdrawal pass(es)", with the note "Unpaid residual is tax
  the settlement could not pay from the portfolio (no money left to withdraw)."

The same notes appear for the drilled-down trial path in Monte Carlo mode (§4.5).

### 4.2 Headline cards

A muted hint **"Click a card for its formula and derivation"** sits above the cards; clicking a
card opens a centered dialog (title, big value, "Formula: …", bullet derivation steps, context
line "Return scenario: … · <mode> · rules <id>") explaining 8 figures — single-run: Portfolio at
retirement, Lasts to, Retirement spending, Lifetime taxes; Monte Carlo: Probability of success,
Chance of bankruptcy, Median final balance, Mean lifetime taxes (Close button / Escape). The
Lifetime-taxes derivation lists ACA credits, the OAS clawback and Medicare premiums when they
apply, and labels the sub-national tax "provincial/territorial" for Canada; Monte Carlo captions
include the batch region ("United States" / "Canada · <Province>"). The
**Methodology** tab adds **"How each headline is derived"** (portfolio at retirement, success /
runs short, retirement spending, lifetime taxes, Monte Carlo definitions) and **"Build
constants"** ("Engine <ver> · US rules us-federal-2026.v1 · CA rules ca-2026.v1 · return scenario:
Pessimistic = returns −2 pts, Average = returns as entered") before "This run".

| Card | Value | Sub-line |
|---|---|---|
| **Portfolio at retirement** | total balance at the start of the retirement year (compact, nominal) | "at age N · N years away" |
| **Lasts to** | "Age N" (no shortfall) or "Runs short" | "no shortfall across the plan" / "shortfall at age N" (red) |
| **Retirement spending** | sum of the retirement-phase spending targets | "per year in retirement (nominal)" |
| **Lifetime taxes** | sum of yearly total tax | "incl. $N penalties" |

With no projection the cards show "–".

### 4.3 Charts (Fixed returns / Stochastic modes) — `6a3ec18` + `fcb877d` + `2f9d8d7`

All charts draw from `planner.engine.chart_data` (no figures are derived in the UI): gradient
marks, smooth curves, subtle gridlines and compact axis ticks (`0` and the peak). **Hovering** the
plot (mouse/trackpad) draws a crosshair and **replaces the caption with that year's readout**;
moving off restores the normal caption. **Legend chips are clickable** to show/hide a series
(session-only, not saved). On the **native desktop build** each chart plays a one-shot **grow-in
reveal** when drawn (spring + clip; under reduced motion it snaps to the final frame with no
timers); the **browser build draws charts instantly** (`191f728`, `State.animate = false`). Curve
sampling (`State.chart_points`, `46c4e18`): **native 31 points**, **browser 17 points** (≤ 14
segments, ~20% fewer strokes/triangles per frame). Four chart cards appear above the
year-by-year table:

- **Portfolio balance over time** (`fcb877d` legend) — gradient area under the total balance,
  smooth curves with glow on the total line, coloured account lines for every net-worth account
  (up to six) as clickable legend chips (click a chip to hide/show that account line), axis ticks
  for `0` and the peak. A **`Real (today's $)` chip** switches the chart between **nominal** and
  **today's dollars**; in real mode the hover readout/caption says today's dollars (`Real (today's
  dollars)` basis) instead of the nominal peak. Hover readout: `year · age · total · each shown
  account`.
- **Income vs spending by year** — paired gradient bars (income blue, spending amber) with a
  band between the bar tops: **green** when income covers spending, **red** for a shortfall (the
  band no longer bridges a sign flip — no wedge at retirement — and the shortfall fill is softer,
  `46c4e18`). Hover readout: year, income, expenses and net; the caption also notes lifetime
  Medicare premiums when Medicare is included.
- **Taxes by year** (`fcb877d`) — **stacked bars** split by the engine's tax components:
  **Federal income tax · Capital gains tax · NIIT · State / provincial tax · Payroll tax ·
  Penalties · OAS clawback** (each with a clickable legend chip, coloured per component id),
  plus an **Effective rate** line and a **`Marginal rate (step)`** line; the ticks row shows the
  scale for both rates (effective and marginal maxima). Hover readout: total tax, federal, capital
  gains and the effective rate; the caption notes ACA credits and the OAS clawback when present.
- **Taxable income vs bracket tops** (`fcb877d`, extended in `2f9d8d7`) — **ordinary taxable
  income** (gradient area + line) against the ordinary **bracket tops as horizontal threshold
  lines** for the plan's filing status (US: federal brackets; CA: the federal ladder —
  provincial/territorial brackets are not drawn), each bracket line toggleable via its legend chip
  (`<rate>% bracket top`), plus a **deduction-allowance line** and a **`Bracket tops` master
  toggle** chip that hides/shows all bracket lines at once. Hover readout: year, age, ordinary
  taxable income, **deduction allowance** (US standard deduction including the age-65 step; CA
  federal BPA), **marginal rate** and the **next bracket top**.

**Still coming from the UI work (P1 chart types, not yet on `main`):** time-range selector
(10/20/30/full), returns / contributions / withdrawals charts (with RMD marker), phase
distribution, donut, and NIIT / Social Security reference lines.

Amounts are nominal except in the portfolio chart's `Real (today's $)` mode.

### 4.4 Monte Carlo results (when Simulation mode is Monte Carlo)

**On demand (`24e1b4b`).** Monte Carlo **never runs on edits**. Before the first run an idle card
says *"Monte Carlo hasn't been run yet"* with a primary **Run Monte Carlo (N runs)** button (same
seed/runs as the plan). With a summary on screen the same button re-runs it; if the plan has
changed since that run, a note says *"Plan changed since this run — press Run Monte Carlo to
refresh (showing the last run)."* and the last run stays visible.

- **Monte Carlo cards**: **Probability of success** (`P%`, "N of N runs met every year's
  spending"; tone by band: ≥80% good, ≥50% warning, else danger), **Chance of bankruptcy** ("no
  run ran out of money" or bankruptcy age min–max), **Median final balance** (P10 · P90),
  **Mean lifetime taxes** (mean portfolio at retirement).
- **Fan chart** (`6a3ec18` + `2f9d8d7`) — "Portfolio balance — Monte Carlo bands": outer
  **P10–P90** gradient band, inner **P25–P75** band, P10/P90 edge lines, a glowing **P50** median
  line and a **mean** line; a **phase-share strip** under the bands shows each year's mix of runs
  in Accumulation (blue) / Retirement (green) / Bankrupt (red) from the `YearPercentiles` shares,
  with legend **Accumulation / Retirement / Bankrupt**; hover readout shows
  `year/age/mean/P10/P50/P90`; the caption reads `Peak P90 $X · P50 final $X · N runs, seed S ·
  ages A–B · rules <rules_id>`.
- **Yearly bands table** — "Monte Carlo — yearly bands (N runs)": Year, Age, Mean balance, P10,
  P50, P90, Mean taxes, phase shares (`Retired` / `Bankrupt` shares of runs that year), with a
  footnote: "Retired = share of runs in the retirement phase that year; Bankrupt = share that ran
  out of money that year. Bands are balances across runs. Rules <rules_id> · retirement age N ·
  seed S".
- **Tax-residual warning line** when any run left tax unpaid: "N of M runs settled with unpaid tax
  beyond the $1 tolerance (largest $X)."

### 4.5 Monte Carlo: the "All simulations" table and trial drill-down

- **All simulations (N runs)** card: **Sort runs by** tabs — **Final balance · Lifetime taxes ·
  Bankruptcy age · Mean return · Early return** (clicking the active tab flips the direction) —
  a **High to low / Low to high** toggle, and buttons **P10 run #k / P50 run #k / P90 run #k**
  that open the runs behind the final-balance percentiles. Table columns: **Run · Final balance ·
  Lifetime taxes · Bankrupt age · Mean return · Early return · Result** (Success / Shortfall),
  showing the first 60 runs with the caption "Showing 60 of N runs — click a row to open that
  run's path; the P10/P50/P90 buttons open the runs behind the final-balance percentiles."
- **Trial drill-down** (click a run row or a P# button): breadcrumb + **Back to all runs** button,
  heading **"Monte Carlo trial #k — single path"**, a stats line "<Success | Shortfall $X> ·
  final $ · lifetime taxes $ · mean stock return % · early return % · batch N runs, seed S",
  then the normal metric cards, tax settlement notes, three charts and the year-by-year table for
  that one path. A trial index reproduces its path exactly (`project_stochastic(plan, seed,
  trial)`). The footer keeps "Monte Carlo (N runs, seed S)".

### 4.6 Year-by-year projection table (Fixed returns / Stochastic, and inside a trial drill-down)

Columns: **Year, Age, Phase, Balance, Income, Expenses, Taxes, Withdrawals, Shortfall**, plus
**Save %** and **Draw %** (FR-048: contributions ÷ income, and withdrawals ÷ reconstructed
opening portfolio). Phase reads "Accumulate", "Retired" or
"Shortfall" (bankrupt). A footer summarises lifetime contributions, withdrawals, growth and
taxes.

## 5. The Methodology and Help tabs

- **Methodology** — how a projection runs (monthly ledger, annual tax settlement Jan–Dec;
  allocation returns; contribution rules; withdrawals and income; spending modes; US rule tables;
  fixed returns only), **two-member household notes** (`8b9356e`: Add spouse gives a second member
  the same fields; accounts/income can be owned by Member 1 or the Spouse; the projection runs to
  the later life expectancy; the spouse's salary and spouse-owned contributions continue to the
  spouse's retirement age; per-member Social Security / CPP / OAS stop at that member's own life
  expectancy; RMD/RRIF minimums follow the account owner's age; simplifications: no survivor
  benefit step-up, spending and filing status stay unchanged after a death, income streams run to
  the household horizon regardless of owner, withdrawal-order age checks use the primary member),
  dollars-and-rates conventions, **"Build constants"** (engine version, rules ids, `return
  scenario: Pessimistic = returns −2 pts, Average = returns as entered`), a **"This run"** line
  (years, ages, retirement age, rules id, engine version), what is not modelled, and the note that
  the metrics come from `planner.engine.analyze` and the check list from `planner.core.validate`.
  The full reference with sources is [`methodology.md`](methodology.md).
- **Help** — getting started, field formats and notes (planning and education only — not advice;
  the browser build has no save/load and no persistence; nothing leaves your machine either way),
  plus the same two-member household notes (`8b9356e`). The start-flow bullet describes the
  current app (`d6d4dd4`): it **starts with the Minimal plan**; the row above the Plan inputs
  starts a new plan from a template (Standard = the demo plan, plus Early retirement and Minimal);
  the **⋯** menu has Save report, Load plan… and Reset plan… (Reset starts a fresh Minimal plan and
  keeps your country and theme).

## 5a. The Report tab (print-friendly report view)

The fifth tab **Report** (`641d465`, FR-153) is a print-friendly view of the whole plan, always
rendered in the light palette with no motion:

- **Cover** — "BloodLoss — retirement plan report", the plan name, stamps for Mode / Rules /
  Country / Start / Scenario and the disclaimer.
- **Plan inputs summary**, then the **headline figures and the year-by-year projection table**
  (in Monte Carlo mode: the Monte Carlo summary cards and the "Monte Carlo — yearly bands"
  table instead), then a **Methodology block with the build constants**.

The Report tab lays out **all year rows** (no inner scroll) with a derivation block for the
headline figures and the print hint "Print this view from the browser (Cmd/Ctrl+P); in the
desktop app, Save report writes a self-contained HTML report…".

- **Save report** (**⋯** menu, desktop app): writes a **self-contained printable HTML
  report** (`planner.ui.report_html`: cover, inputs, figures with derivations, all year rows or
  Monte Carlo bands, methodology; inline CSS, no scripts) atomically to
  `$BLOODLOSS_REPORT` or `~/bloodloss-report.html` — open it in any browser and print to PDF.
- **Browser**: a print stylesheet keeps only the app surface (use the Report tab); **Cmd/Ctrl+P**
  prints or saves as PDF. No PDF is generated by the app itself.

**Accessibility notes (FR-164 partial)**: the explain dialog moves keyboard focus to its **Close**
button and traps focus inside the dialog while open; keyboard traversal is exercised by the UI
tests; metric cards and section headers announce "Explain …" / "Expand/Collapse …"; switches
announce their on/off state to assistive technology; Escape closes dialogs.

## 6. Saving, loading, resetting

- **Desktop app**: **Save** writes the whole plan as pretty-printed JSON **atomically**
  (`std.sys.Fs.write_atomic`) to `$BLOODLOSS_PLAN` if set, otherwise `~/bloodloss-plan.json`; the
  bottom-right toast confirms ("Saved to …" / "Could not write …"). **Load plan…** (in the **⋯**
  menu; also the native Load) reads that file and opens the **import preview dialog** ("Load this
  plan?"): a summary of what would load (Name;
  Country · currency; "Starts YYYY-M · N member(s) · N account(s) · N income(s) · N expense(s)";
  debts/assets/rules counts; the primary member's age, retirement age and life expectancy; a
  plan-check note), any migration warnings, and **Replace plan** / **Cancel**. Nothing is
  replaced until you confirm. The status line then shows "Loaded <name>" or the reason the
  file was rejected. There is one save slot (no file picker).
- **Import rules** (`planner.ui.decode_plan`): an empty file, a file larger than **1 MB**, JSON
  that does not match the plan schema, or a newer `schema_version` are rejected with a readable
  reason and the current plan is not replaced; older schema versions are migrated forward and
  reported as warnings in the preview.
- **Browser build**: Save/Load only show "Saving is available in the desktop app" / "Loading is
  available in the desktop app". The plan lives in memory for the session — **no** localStorage,
  IndexedDB, autosave or cross-tab sync.
- **Persistence scope (M0 exception to D-008 / FR-150 / UC-15 / UC-16):** `DECISIONS.md` D-008
  (amended by the architect in `18f7baf`) records: native local PlanStore in M0; **browser
  persistence deferred** in the current implementation scope (browser state is in-memory); and
  requirements reconciliation still needed — FR-150 and UC-15 / UC-16 describe local
  save/load/offline use without a native-only exception, so either those acceptance statements are
  updated to say browser persistence is deferred, or a browser-local PlanStore is added before
  claiming the cross-platform requirement done. The shipped scope is **native-desktop persistence
  only** (atomic single-slot JSON file + schema checks + import preview); FR-150 is not marked
  complete.
- **Templates**: **New from template → Standard** loads `planner.core.demo_us()` (the old top-bar
  **Load demo** button was removed); **Early retirement** and **Minimal** likewise. **Reset plan…**
  (in the **⋯** menu) always asks first in a **"Start a new plan?"** dialog (**Start new plan** /
  **Cancel**; Escape cancels) and then starts the Minimal plan named "My plan", keeps the chosen
  country and theme, resets the return scenario to Average and switches to the Plan tab (toast
  "Started a new plan (country and theme kept)").
- **Temporary session (desktop, `9dadb62`; write-on-change `24e1b4b`)**: `~/bloodloss-session.json`
  (`$BLOODLOSS_SESSION` overrides the path) is **written only when the plan or a preference
  actually changes** — hover moves, tab switches, dialogs, the debounced recompute and a Monte
  Carlo run do not touch the file — and holds the working plan, theme,
  palette and an "unsaved draft" flag. On start the app restores it: "Restored your unsaved
  session — Save to keep it as ~/bloodloss-plan.json" when the draft had edits; otherwise only
  theme and palette are restored. Explicit **Save** writes `~/bloodloss-plan.json` and clears the
  draft. So a crash or force-quit never loses edits.
- **Unsaved-changes prompt (desktop, `9dadb62`)**: closing the window or Cmd+Q with unsaved edits
  shows **"You have unsaved changes"** with **Save and close** / **Discard and close** / **Cancel**
  (Escape = Cancel). A clean plan closes immediately. *Discard and close* writes a clean session
(the draft is cleared; the session file itself is kept so preferences survive) and closes.
- **Plans and templates (Plan tab, top of the inputs column)**: **New from template** buttons —
  **Standard** (`demo_us`), **Early retirement** (`demo_early_retirement`: Amount-mode spending
  with a step at 75), **Minimal** (`minimal_plan`); a right-aligned ghost **Clone plan** button
  saves a copy named "<name> (copy)". When copies exist a card **Saved plans — N (this session)**
  lists them with a **Plan name** field (rename), **Open** (swaps the active plan) and a quiet
  red **Delete**. Copies live for the session only (not persisted).
- **Dialogs**: modal dialogs (import preview, Reset confirmation, unsaved changes, explain) are
  centred overlays; Escape or Close dismisses them; the Appearance popover closes on Escape or a
  click outside.
- The saved JSON is the `Plan` document described in [`agent-guide.md`](agent-guide.md) §2 — it
  can be produced by `planner.cli` (`example`) and edited by hand.

## 7. Browser build differences

- Same screens and the same engine (Wasm); all computation is local. `scripts/build-web.sh` builds
  `surface.wasm` with **`--release --opt z --lto full`** (`191f728`): about **1.27 MB** (was
  ~2.03 MB) with equal/faster step times.
- **No animations in the browser (`191f728`)**: charts appear instantly (no grow-in reveal), the
  brand mark is static (idle page requests no frames — idle 2 s main-thread time 532 ms → 0.6 ms),
  and hovering a chart is coalesced to **at most one hover update per animation frame** (immediate
  only while dragging; a 300-move burst sends 4 messages) — when nothing moves the app is idle, so
  idle CPU is negligible. Curves sample **17 points** (≤ 14 segments; native samples 31, `46c4e18`).
- **HiDPI / Retina text (`1dc42ef`)**: the browser build renders text at the correct size at
  **DPR 1, 1.5 and 2** (the vendored host JS and `ui.wgsl` shader now match the compiler's v0.0.25
  `ui` package; previously text rendered at 1/4 size — half size, tiny/blurry, at DPR 2) and the
  app **boots once** (host auto-starts; `index.html` only imports `./js/host.js` — no duplicate
  surface/inputs).
- **Service-worker cache**: currently **`bloodloss-shell-v3`** (`1dc42ef`; was v2 `dcc86a9`). If a
  browser showed the old tiny-text page, **one reload** picks up the new shell; after a rebuild,
  hard-reload or wait for the new service worker to activate.
- **Installable PWA / offline shell (FR-165, `3968e1d`)**: `apps/web/manifest.webmanifest`
  (name BloodLoss, theme colour `#EF4444`, background `#141012`, `standalone` display, icons 192/512 — aligned with the Red default, `b2c7daf`; page background `#141012`) and `apps/web/sw.js`
  cache the app shell — `index.html`, `js/*`, `js/ui.wgsl` and `surface.wasm` — with network-first
  pages and stale-while-revalidate assets. `index.html` registers the service worker; this needs
  **https or localhost**, and after the first load the app works offline (installable from the
  browser menu). The cache version is bumped when the shell changes (**v2**, `dcc86a9`, so the
  rebuilt fast bundle — 1.27 MB wasm, coalesced hover, idle — replaces a cached v1 shell).
- **Save/Load are still native-only and there is no browser persistence** (no
  localStorage/IndexedDB): the plan is lost when the tab closes; theme/palette are not persisted
  across reloads and the tab close cannot be intercepted (the desktop app's temporary session and
  unsaved-changes prompt do not exist here) — see the M0 persistence exception in §6.

## 8. Known limitations

- **Engine modes**: **Fixed returns** (deterministic), **Stochastic** (one seeded trial) and
  **Monte Carlo** (probability of success, fan chart, yearly bands, on demand) work in the app and
  the CLI (`planner.cli mc`); historical backtest modes are rejected (no licensed dataset).
- **Blocked plans**: historical simulation modes only — both countries (`planner.us`,
  `planner.ca`) are implemented and dispatch by `plan.country`.
- **Not modelled by the engine yet**: physical assets (real estate / §121 deferred to V2 — listed
  but not simulated), `withdrawal_start_age` enforcement, itemized deductions, credits beyond
  basic personal + age amounts (US) / the modelled federal + provincial tables (Canada), employer
  ACA affordability test, LTC costs, state-by-state income tax (flat placeholder rate only).
  Multi-member households are modelled for up to two members (see §3.1 / methodology §2.2a).
  Monte Carlo runs sequentially (deterministic; ~0.2 s for 500 runs in the release build, ~0.8 s
  CLI wall incl. process start; no worker pool/progress — parallel execution deferred).
- **Debts**: monthly interest is capitalised for both simple and compound types.
- **UI**: US or Canada 2026 via the Country (tax rules) tabs (US state tax is a flat placeholder
  rate; Canada models federal + provincial/territorial tables).
- **Charts**: the four Results chart cards above (P0 core charts); the P1 chart types (time-range
  selector, returns/contributions/withdrawals charts with RMD marker, phase distribution, donut,
  NIIT/SS reference lines) are later slices.
- **The app is early software** — expect changes; check `docs/features-status.md` (where code
  lives) and `docs/qa/feature-status.md` (QA's independent verification).
- **Not financial, tax or legal advice.**
