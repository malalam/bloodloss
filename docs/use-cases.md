# Retirement planner — use cases & user journeys

Companion to `docs/features.md`. Each use case names the personas, the narrative, the flow through the product, the requirements it exercises, and the acceptance signal. IDs are `UC-nn`.

## Personas

| ID | Persona | Needs |
|---|---|---|
| P1 | **FIRE accumulator** (28–45, high savings rate) | "When can I stop working? How much do I need? What if I retire at 45 and live to 95?" Wants SWR target trigger, Monte Carlo probability, historical worst-case (1929/1966), contribution waterfall, Roth vs pre-tax, employer match. |
| P2 | **Pre-retiree** (55–67) | "Can I retire next year? Which accounts do I draw first? When do I claim Social Security / CPP? What will taxes look like?" Wants fixed retirement age, spending target, tax-aware withdrawal order, RMDs, timeline, Social Security claiming. |
| P3 | **Retiree** | "Is my drawdown sustainable? How do I keep taxes and IRMAA low? Should I do Roth conversions?" Wants income streams, taxes by year, withdrawal strategies, Roth conversion comparison, bracket overlays. |
| P4 | **Couple** | Spouse with different retirement date / salary / accounts; survivor scenarios; joint vs split tax; spousal benefits. |
| P5 | **Canadian** | RRSP/TFSA/RRIF/LIRA/LIF/FHSA, CPP/OAS, provincial tax, income splitting. |
| P6 | **Tinkerer / learner** | Wants to understand numbers: click any figure, see the formula, read the methodology, compare Conservative/Expected/Optimistic. |
| P7 | **Privacy-conscious self-hoster** | Runs it locally/offline, no account, owns the data, can export/print. |
| P8 | **AI-assisted planner** | Asks questions about their own plan, gets insights grounded in real numbers. |

## Use cases

### UC-01 — First plan in 10 minutes (onboarding)
**Personas:** P1, P2. **Narrative:** a new user opens the app, sees an empty state with a checklist (timeline, filing status, income, expense, account), enters birth date, life expectancy, retirement age, one salary and one expense, and one 401(k). **Flow:** empty states → checklist → accordion forms with tooltips → first fixed-return projection appears. **FRs:** FR‑001, 008, 010, 020, 023, 030, 040, 137, 161, 142. **Acceptance:** from blank to a visible projection without reading docs; every field explains itself.

### UC-02 — "When can I retire?" (SWR target + FIRE)
**Personas:** P1. **Narrative:** early-career saver wants the earliest safe retirement age; switches the retirement trigger from fixed age to SWR target; sees retirement age move as savings change; runs Monte Carlo for probability of success. **Flow:** timeline drawer → SWR target → regenerate with Monte Carlo → probability of success + percentile fan → sort failed runs → drill into a failed run (e.g. early-retirement crash) → back. **FRs:** FR‑011, 121, 122, 131, 134, 140, 130. **Acceptance:** retirement age is derived, sticky, and the success % is stable for a fixed seed; drilling shows the exact years it broke.

### UC-03 — Sequence-of-returns risk check (historical backtest)
**Personas:** P1, P2. **Narrative:** "What if I retire right before a crash?" User switches to Historical mode, overrides retirement start year to 1929 or 1966, looks at Historical Year column and net worth chart, compares with random historical windows. **Flow:** simulation settings → historical mode → retirement start override → single run → charts/tables with historical year mapping → Monte Carlo historical. **FRs:** FR‑121(c), 122, 138, 132, 133. **Acceptance:** the crash shows up in the mapped years; provenance lists the window(s) used.

### UC-04 — Where will my income come from? (retirement cash-flow & withdrawal order)
**Personas:** P2, P3. **Narrative:** user wants to see each retirement year's funding: Social Security, pension, withdrawals from which account, taxes. **Flow:** income streams → fixed retirement age → amount spending mode → income chart + year-by-year "Income & spending / Withdrawals / Tax details" tables → click a key figure to see derivation. **FRs:** FR‑030–032, 036, 041, 070–078, 080, 132, 133, 136. **Acceptance:** every year's spending is fully accounted for (income + withdrawals − tax ± shortfall = spending), and the order is documented in the methodology.

### UC-05 — Spend the portfolio down tax-efficiently
**Personas:** P2, P3, P6. **Narrative:** user sees that drawing pre-tax first to the top of the 12% bracket, then Roth, then taxable saves taxes; toggles Conservative/Expected/Optimistic; watches effective rate, top marginal rate, AGI, taxable Social Security %. **Flow:** results taxes tab → bracket overlays → tax table → scenario switch → penalties visible only when early withdrawals occur. **FRs:** FR‑071, 077, 078, 090–095, 101, 102, 124, 132, 136. **Acceptance:** changing withdrawal configuration changes tax, and bracket overlays match the tax table to the dollar.

### UC-06 — Retire already, or retire with no savings
**Personas:** P3, edge. **Narrative:** already-retired user enters today as start (no retirement age in the past), or a user with $0 savings but a pension. **Flow:** timeline accepts already-retired → labels switch to "today / this year" → withdrawals start immediately; $0-balance plan still runs income/tax/shortfalls. **FRs:** FR‑012, 042, 137. **Acceptance:** no validation dead-ends; shortfall is shown honestly rather than crashing.

### UC-07 — Can I cover a big purchase or debt? (debts & physical assets)
**Personas:** P1, P2. **Narrative:** user models a car loan / student loan and a house purchase with a down payment and mortgage, then a planned sale. **Flow:** debt dialog with payoff estimate → physical asset dialog (purchase time, sale time, cash vs loan, appreciation) → net worth chart includes equity and debt balance → sale proceeds & §121 applied. **FRs:** FR‑050–052, 060–061, 132. **Acceptance:** monthly cash flow reflects payments; sale year shows proceeds, gain and tax; equity in net-worth chart.

### UC-08 — Employer match & contribution limits
**Personas:** P1. **Narrative:** user enters salary, raises, 401(k) % contribution and a tiered match; list shows this year's contribution and employer money; a warning appears when contribution exceeds the 401(k)/§415(c) limit in a future year. **Flow:** account form (contribution mode, employer formula, HSA coverage) → list readout → warning callout in results. **FRs:** FR‑023–027, 137. **Acceptance:** formula readout matches the math; Roth employer money lands in the pre-tax sub-account; limits warn with the first offending year.

### UC-09 — Contribution ordering & leftover cash
**Personas:** P1. **Narrative:** user defines a waterfall: max 401(k) via employer match, then HSA to max, then Roth IRA by $ amount, then taxable % of remaining; sets "save anything left". **Flow:** contribution order section (drag reorder, per-rule caps, income linkage) → base rule → results show contributions by category and extra savings account. **FRs:** FR‑024, 082, 133. **Acceptance:** rules apply in rank order month by month; limits and caps bind exactly.

### UC-10 — Couple planning (two people, one plan)
**Personas:** P4. **Narrative:** spouse A retires at 55, spouse B at 62; spouse accounts, a spouse's own salary, MFJ filing, survivor assumptions. **Flow:** partner profile & accounts (spouse flag, salary override, contribution end age) → filing status MFJ → timeline shows "Spouse stops contributing" → results stay on one household timeline. **FRs:** FR‑003, 004, 013, 014, 025, 027, 103, 151. **Acceptance:** limit checks per person; the documented simplifications (no full two-person filing in v1) are stated in the methodology.

### UC-11 — Canadian plan
**Personas:** P5. **Narrative:** user switches country to Canada: RRSP/TFSA/RRIF, CPP/OAS start ages, province, "taxed as a couple". **Flow:** country switch (confirm → reset defaults) → Canadian accounts → CPP/OAS defaults with hints → provincial tax and clawback appear in tax details → timeline milestones. **FRs:** FR‑005, 006, 022, 035, 072, 075, 110–117. **Acceptance:** every province reconciles against hand-checked fixtures; OAS clawback reported separately; no US penalties in Canada.

### UC-12 — Am I on track? (required portfolio & progress)
**Personas:** P1, P2. **Narrative:** amount mode; user enters target after-tax spending; sees "Portfolio needed" vs "Portfolio at retirement" as surplus/shortfall, progress ring, and suggested fixes. **Flow:** spending mode amount + steps (add a step at 85) → key figures → click "portfolio needed" for derivation → fix suggestions when the portfolio runs out early. **FRs:** FR‑041, 080, 130, 136, 137. **Acceptance:** required portfolio solves so the plan lasts to life expectancy at 100%, and short by 2% below that; derivation shows the search method.

### UC-13 — Monte Carlo: probability of success and what failure looks like
**Personas:** P1, P2, P6. **Narrative:** run 500 stochastic simulations; read chance of success, mean/percentile metrics, phase chart, fan chart; sort by early-retirement stock return (SORR); open the median and a failed path. **Flow:** simulation settings (mode, seed, regenerate) → progress → results → percentiles P10–P90 → drill-down → breadcrumb back. **FRs:** FR‑121(b), 122–125, 131, 134, 132. **Acceptance:** same seed → identical results; probability uses a stated definition and denominator; drill-down is complete.

### UC-14 — Understand and trust the numbers
**Personas:** P6, P7. **Narrative:** user clicks the headline portfolio figure to see its formula and steps; opens the Methodology tab for brackets, RMD table, withdrawal order, assumptions and limitations. **Flow:** key figure click → derivation panel → methodology tab (generated from engine constants) → info tooltips on inputs. **FRs:** FR‑136, 102, 138. **Acceptance:** methodology tables match the engine's current tax-year tables exactly (no literals).

### UC-15 — Export, print, share
**Personas:** P2, P7. **Narrative:** user saves the plan as JSON, exports the withdrawal table as CSV, prints a full report to PDF to bring to an advisor. **Flow:** export menu → save/load plan (validated, previewed) → per-table CSV → print report. **FRs:** FR‑150–153. **Acceptance:** JSON round-trip is lossless; CSV opens cleanly in a spreadsheet with raw numbers and real columns; PDF report includes inputs, charts, tables, methodology.

### UC-16 — Offline / privacy-first use
**Personas:** P7. **Narrative:** installs the PWA, uses it on a plane with no network; data never leaves the device. **Flow:** install prompt → service worker caches shell → all computation local (engine in Wasm / native binary) → no account needed. **FRs:** FR‑009, 150, 165, 167. **Acceptance:** full workflow works with networking disabled; nothing written to a server.

### UC-17 — Compare scenarios
**Personas:** P2, P3. **Narrative:** user keeps a base plan and makes variants: retire at 62 vs 65; claim Social Security at 62 vs 70; spend $80k vs $100k; compare outcomes side by side. **Flow:** clone plan / scenario variants → compare view (success, retirement age, lifetime taxes, portfolio at end, required portfolio, key chart) → apply chosen scenario to plan. **FRs:** FR‑140, 002. **Acceptance:** variants share base facts and list the differences; comparison updates when inputs change.

### UC-18 — Ask the AI about my own plan (optional)
**Personas:** P8. **Narrative:** user asks "what's the impact of retiring one year later?" or "explain why taxes spike at 73". **Flow:** AI chat drawer → context = plan data + key metrics (+ optional full results) → streamed answer; generate insights with a supplemental prompt. **FRs:** FR‑170–172. **Acceptance:** the assistant only uses plan-grounded numbers; system prompt declares what is not modelled; budgets/limits enforced.

### UC-19 — Find an error in my plan
**Personas:** all. **Narrative:** warnings surface: life expectancy ≤ retirement age, contribution above IRS limits, portfolio runs out early with suggestions, negative balances never happen, spending shortfall in a year. **Flow:** results header callouts → click through to the field that caused it. **FRs:** FR‑008, 027, 042, 137. **Acceptance:** warnings are specific, actionable and link to the offending input.

### UC-20 — Tune the market view
**Personas:** P1, P3, P6. **Narrative:** user changes stock/bond/cash/inflation assumptions, sees implied real returns, checks yield ≤ return, switches return scenarios (Conservative/Expected/Optimistic), sets a glide path to reduce bonds over time. **Flow:** expected returns drawer (real preview) → return scenario switch → glide path dialog → results update; export states which scenario it shows. **FRs:** FR‑120, 124, 029, 138. **Acceptance:** real return preview matches Fisher; scenario adjustment is recorded in exports.

---

## Coverage check

| Requirement area | Use cases |
|---|---|
| A Plan/household | UC‑01, UC‑10, UC‑11, UC‑15, UC‑16, UC‑17 |
| B Timeline | UC‑01, UC‑02, UC‑06 |
| C Accounts/contributions | UC‑01, UC‑08, UC‑09, UC‑20 |
| D Income/benefits | UC‑04, UC‑10, UC‑11 |
| E Expenses/spending | UC‑01, UC‑04, UC‑12 |
| F Debts | UC‑07 |
| G Physical assets | UC‑07 |
| H Withdrawal engine | UC‑04, UC‑05, UC‑06, UC‑12 |
| I US taxes | UC‑05, UC‑14, UC‑19 |
| J Canada | UC‑11 |
| K Returns & modes | UC‑02, UC‑03, UC‑13, UC‑20 |
| L Outputs | UC‑03, UC‑04, UC‑05, UC‑13, UC‑14 |
| M Scenarios | UC‑17 |
| N Persistence/export | UC‑15, UC‑16 |
| O UX/platform | UC‑01, UC‑16 |
| P AI | UC‑18 |
| Q Engineering | UC‑13 (seeded determinism), UC‑14 (explainability), UC‑16 (offline) |
