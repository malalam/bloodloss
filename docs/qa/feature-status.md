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
| ⏸ deferred | explicitly postponed by a lead/architect decision — accepted limitation, recorded, not a gap to chase |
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

FINAL release snapshot — **version 0.0.1** (head after the HiDPI/double-boot web fix `1dc42ef` + sw v3: vendored v0.0.25-matched ui.web JS (render.js sizeMilli /16, no targetPx), single app boot, paintRun slack clip, sw CACHE bloodloss-shell-v3 -> surface.wasm 1,275,346 B; on top of the native polish `46c4e18`: native-only one-shot brand sheen sweep (~20 BrandTick, no rev bump, then static; web never ticks), chart_points 31 native / 17 web -> surface.wasm 1,274,471 B; on top of browser perf fix `191f728` + sw v2 `dcc86a9`: web build --release --opt z --lto full -> surface.wasm 1,273,739 B, brand mark static (idle 60 fps -> 0 frames), web grow-in springs off (State.animate=false), pointermove coalesced to one hover per animation frame, charts sample <=17 points; earlier: scenario/perf round: `286e541` engine spouse_wages_cents split + two return scenarios Pessimistic/Average + secant-solver perf, `24e1b4b` UI two-choice scenario + state rev counter / debounced typing / MC on demand, `8e90302` CLI --scenario pessimistic|average, `aaa0039` QA FR-124 + household wave; earlier: `af9344d` engine multi-member households, `72da1f6` UI multi-person + income presets, `b590ae9` us two-member MFJ helpers, `2f9d8d7` chart batch 3) (engine 0.0.1, CLI VERSION 0.0.1; engine 0b73bab chart_data + fc73ea2 bracket-overlay series + 98bb41a opt-in Medicare/ACA + e2adc76 country-dispatched penalties + bcc843b Roth conversions + 87c30fd limit breaches/SS benefits; `planner.us`/`planner.ca` f602b58 chart ladder data; core income_splitting/glide_path/province; UI `6a3ec18` chart/data-viz upgrade + `fcb877d` chart batch 2 (ChartData-driven series, Real today-dollar switch, taxes stacked from tax_components + marginal-rate step, Taxable income vs bracket tops chart with bracket_tops overlay lines and hover readout) + `2f9d8d7` chart batch 3 (deduction-allowance line + Bracket tops master toggle bit 24, taxes ticks effective/marginal max, MC phase-share strip, one-shot grow-in reveal via ui.spring) on top of `0a45899` gear Appearance menu + redesigned top bar) plus QA commits 084336b (household wave: US spouse_wages oracles, MFJ couple, two SS claims + survivor years, CA couple CPP/OAS split off/on, inheritance + supportive presets) and earlier QA commits (CLI --scenario + country-aware labels; 13-province wiring; ca-oas-clawback; CA penalty dispatch; bracket-ladder, ladder-field and chart_data/bracket-overlay oracles) — on Blood 0.0.25, 2026-12-27:

| Suite | Result |
|---|---|
| `blood check` (workspace) | ok |
| `blood test` (whole workspace) | 408 picked · **408 passed · 0 failed · 0 skipped** |
| `blood test packages/cli` | 36 passed, 0 failed |
| `blood test packages/qa` | 91 passed, 0 failed, 0 skipped |
| `blood test packages/ui` (headless UI, thing3) | 69 passed, 0 failed (new: "the UI settles to idle..." + "brand sheen sweep is one-shot: BrandTick advances to rest at 1.0 without bumping rev") |
| `blood run planner.cli.main -- run fixtures/zero-return-savings-drawdown/plan.json` | exact: 5 rows, $20,000/yr, balances 80k/60k/40k/20k/0, success yes |
| `blood run planner.cli.main -- example` / `validate` / `--json` / `--csv` / `export-csv` | works (manual) |
| `blood run planner.cli.main -- mc example --sims 500 --seed 9521` | works: 59.0% (295/500), chance of bankruptcy 36.0%, median final $3,081,278, P10..P90 $0..$25,004,908; 0.79 s wall incl. process start |
| single fixed projection of the 56-year demo plan (`run --json`) | 0.12 s wall incl. process start |
| native build (`scripts/build-native.sh`, UI 1dc42ef + engine 286e541 + 0.0.1) | ok: `bloodloss-native`, Mach-O 64-bit arm64, 2,780,173 bytes (unchanged); cputime 0.12 s at 3 s and still 0.12 s at 8 s (idle 0.0% CPU after the ~20-step launch sweep), session file mtime unchanged 1 s/3 s/8 s (BrandTick never bumps rev); launches and stays running (window opens); creates/updates `~/bloodloss-session.json` (keys schema_version, plan, dark, palette, unsaved; fresh launch: Minimal plan, dark true, palette 0 = Red, unsaved false); a crafted unsaved session (plan "QA Unsaved Probe", palette 2, dark false, unsaved true) survived a launch + `kill -9` unchanged (restore path runs without crashing; the pre-smoke session file was restored afterwards) |
| web build (`scripts/build-web.sh --release --opt z --lto full` + `serve-web.sh`, UI 1dc42ef + engine 286e541 + 0.0.1) | ok: `apps/web/surface.wasm` 1,275,346 bytes (was 2,031,819), sw.js CACHE bloodloss-shell-v3; index.html (2,356 B), js/host.js, js/render.js, js/abi.js, js/window.js, js/editor.js, js/trap.js, js/ui.wgsl, manifest.webmanifest (554 B), sw.js (1,535 B), icon-192.png (737 B), icon-512.png (2,825 B) and the wasm all HTTP 200; page loads in headless Chrome with no JS error (error box hidden, 0 uncaught exceptions); DOM has manifest link, theme-color #8B5CF6, apple-touch-icon; index.html registers ./sw.js whose precache list names index/manifest/icons/js/ui.wgsl/surface.wasm; manifest parses (name, standalone, 192x192 + 512x512 icons) |
| headless screenshot of the web UI | **not verifiable here**: headless Chrome has no usable WebGPU adapter ("GPU state invalid"), canvas stays blank; needs a real GPU browser window |

QA tests that pass today:

- **Fixtures: all 10 pass** — zero-return-savings-drawdown, single-401k-contribution-growth,
  retirement-spend-down-order, rmd, rmd-with-returns, capital-gains-basis, employer-match,
  shortfall-bankruptcy, cash-vs-taxable-order, unpaid-tax-residual (plus the ss-taxation cases).
- **Invariants (pass over all 10 fixtures):** determinism (same plan twice -> identical JSON);
  total balance = sum of account balances; no negative balances; tax parts add up to
  `total_tax_cents`; per-account conservation (`open + contributions + employer + growth −
  withdrawals = close` within 1 cent); years consecutive; rows = ages `start_age ..=
  life_expectancy − 1`; metrics agree with the rows.
- **Tax-settlement line in the UI (5d9d5ac):** covered by thing3's 28 headless UI tests only (shown when a year leaves tax unpaid; hidden when every year converges) — not walked through by QA in a real window.
- **Settlement convergence (pass over all 10 fixtures):** `project_fixed_detailed` notes: every
  year settles in ≤ 10 passes with residual 0, except `unpaid-tax-residual` where residual =
  1,317,000c = the year's unpaid tax shortfall. The year's tax reserve pays first (engine
  16da60e): in employer-match and single-401k growth the tax is paid from the reserve with no
  withdrawals, and the remaining reserve is routed through the leftover rule at year end.
- **Explicit failures (pass):** short monthly rate path -> `EngineError.ShortRatePath{need:60,
  got:10}`; historical mode -> `project_fixed` returns 0 rows + `rules_id
  "unsupported-simulation-mode:historical"`; Monte Carlo plan through `project_fixed` ->
  `"mode-mismatch:use-stochastic-entry"`; through `project_single` -> `"mode-mismatch:use-project-many"`;
  Canadian plan -> `"unsupported-country:ca"`. CLI `run` turns a rejected projection into exit 1
  with the reason (never an empty table); `mc` handles Monte Carlo plans.
- **Monte Carlo (pass):** `project_many(plan, 24, 12345)` twice -> byte-identical summary;
  different seed -> different; `project_many` denominator/`probability = successes/runs` arithmetic;
  chance of retiring 1.0; per-year P10 ≤ P25 ≤ P50 ≤ P75 ≤ P90; `project_stochastic` repeats per
  (seed, trial) and differs across trials; `project_single` on a StochasticReturns plan equals
  `project_stochastic(plan, seed, 0)`.
- **Canada rule oracles — planner.ca ca-2026.v1 (pass, 8 tests; fixtures/ca-tax/cases.json):** 2026
  federal bracket + BPA credit (net $100,000 Alberta: federal 1,439,273c; total 2,134,721c;
  marginal 30.5%); Ontario surtax tier 1 + health premium (taxable $100,000: basic 694,047c,
  surtax 9,331c, health premium 75,000c, provincial 712,784c, total 2,152,057c) and tier 2
  ($150,000: surtax 271,235c, provincial 1,517,040c, total 4,162,565c, marginal 37.16%);
  Quebec 16.5% federal abatement (237,480c; federal 1,201,793c; provincial 1,362,947c; total
  2,564,740c); couple even-split = 2 x tax on half (200,000 Ontario -> 4,304,114c, FR-116);
  CPP at 60/62/65/70 = 1,157,875 / 1,418,397 / 1,809,180 / 2,569,036c with clamping to 60/70;
  OAS at 65/75, deferred to 70 (+36%), deferred + 75+ (1.36 x 1.10 = 1,368,840c), claim at 67;
  OAS clawback 15% over $93,454 capped at OAS (0 / 0 / 150,000 / 915,000c) and the settle path
  with OAS+CPP income and a 150,000c clawback (total 403,034c); RRIF minimums at 70/71/72/75/80/95
  (5.00% / 5.28% / 5.40% / 5.82% / 6.82% / 20.00% of $100,000), start age 72, divisor 0 below 72;
  2026 limits RRSP 33,810 / TFSA 7,000 / FHSA 8,000 and no early-withdrawal penalty.
- **Tax review oracles — thing2 81db749 (pass, 7 tests):** US NIIT base = NII after the $3,000
  capital-loss deduction (other 300,000 + interest 50,000 + LTCG -10,000 -> AGI 347,000, carryover
  700,000, NIIT 178,600; below the $200,000 threshold -> 0); capital-loss netting with carryover
  (AGI 32,000, taxable 15,900 = 13,900 ordinary + 2,000 pref, tax 1,420, 0% LTCG, carry left 0);
  Pub 915 (2026) Worksheet 1 filled example (taxable SS 2,990, AGI 31,980, taxable 15,880, tax
  1,657.60); SS edges (MFJ PI 44,001 -> 6,000.85; Single 85% cap 1,700); 2026 bracket boundaries
  for Single (124,000 / 580,000 / 1,796,600 / 4,102,400 / 5,844,800 / 19,297,925), MFJ
  (1,160,000 / 20,658,350) and HOH (774,000 / 3,920,700 / 5,663,100 / 19,117,100); payroll
  (wages 200,000 -> 14,339; Single 300,000 -> 16,689; MFJ 300,000 -> 16,239). CA: Manitoba 2026
  brackets 47,000 / 100,000 (basic 1,183,350, credit 170,424, provincial 1,012,926, total
  2,452,199, marginal 33.25%) and BPAMB phase-out (15,780 -> 7,890 at 300,000 -> 0 at 400,000);
  federal BPAF formula (16,452 - (NI-181,440) x 1,623/77,042: 1,606,101 at 200,000; 1,645,200 at
  181,440; 1,482,900 at 258,482); Ontario partial tax reduction (other 20,000 -> reduction 24,594,
  provincial 10,812, total 60,484; 15,000 -> reduction 10,156, tax 0; 120,000 -> surtax 83,747,
  provincial 994,752, federal 1,865,525, total 2,860,277) and direct surtax (581,800 -> 0;
  744,600 -> 32,560; 800,000 -> 63,584) + health-premium tiers (20,000 -> 0 ... 200,600 -> 900);
  BC (other 30,000 -> basic 168,000, credit 74,010, reduction 53,229, provincial 40,761, total
  230,433; reduction 0 at 44,952, 690 at 25,570, capped at tax paid); OAS clawback with
  prior-year income (98,190) and without (current-year fallback 85,440 on net 99,150); all 13
  provincial/territorial tables at $100,000 (AB 695,448; BC 590,228; MB 1,012,926; NB 1,030,826;
  NL 1,090,789; NT 609,524; NS 1,266,708; NU 453,961; ON 712,784; PE 1,176,789; SK 926,935;
  YT 642,547; QC 1,362,947); RRIF factors (65 0.04, 70 0.05, 71 0.0528, 72 0.054, 90 0.1192,
  95 0.20; rrif_minimum_cents(100,000,000, 72) = 5,400,000; rmd_divisor 71 -> 0, 95 -> 5.0).
  Every value hand-derived from the cited CRA T4127/T4032 formulas first; all agreed.
- **FR-011 / FR-044 / FR-048 / FR-124 checks (pass, 4 tests):** SWR-target (10,000,000 x 0.2 >=
  2,000,000 -> retired at once, age 35, 5 rows 8M..0, success; 0.1 never met -> Accumulation,
  retirement_age = end_age+1 = 40, success false); one-time expenses paid once in their own year
  (roof 1,000,000 in 2026, car 500,000 at age 67 in 2028); savings_rate and withdrawal_rate per
  row (drawdown 0.2 then 0.25; accumulation 500,000 contributed on 1,000,000 income -> 0.5);
  return scenarios (Conservative -2 pts: stock 5%, bond 2% with bond_yield capped at 2%, cash
  1%, inflation untouched; Optimistic +2 pts; -99% floor and 0 yields at an extreme spread;
  caller plan untouched; outcome differs Conservative vs Optimistic).
- **Age-65+ oracles — thing2 8a0e2a2 (pass, 5 tests):** US additional standard deduction
  (Single/HOH 2,050c, MFJ 1,650c each -> 3,300c, spouse flag ignored for Single, indexed 1.25 ->
  256,300c); settle Single other 20,000 senior -> standard 18,150, taxable 1,850, tax 185; MFJ
  40,000 both -> additional 3,300, taxable 4,500, tax 450; one flag -> 1,650, taxable 6,150;
  defaults unchanged. CA: federal age amount 920,800 reduced 15% over 4,643,200 (867,280 at
  50,000; 717,280 at 60,000; 10 at 107,818; 0 at 107,819), credit 121,419; provincial age
  amounts for all 13 jurisdictions at 50,000 (AB 593,010 ... YT 867,280) and 0 at 200,000;
  Ontario senior settle 50,000 -> fed 348,253 (age credit 121,419), prov 216,992 (age credit
  29,914), total 565,245, marginal 19.05%; 60,000 -> total 818,968; non-refundable floor at
  5,000 -> total 0 with credits 128,912 / 32,028 still reported; couple split 150,000 -> both
  2,643,160, one 2,723,056, none 2,802,952; single 75,000 senior 1,321,580 vs non-senior
  1,401,476.
- **Engine 6f26f86 checks (pass, 4 tests):** FR-073 drawdown strategies (TaxableFirst: cash
  10,000 first; TaxDeferredFirst: 401(k) 10,000; RothFirst: Roth 10,000; Proportional:
  1,000/2,000/3,000/4,000 across the four accounts within 60c; Custom [roth, pretax]; unknown
  id ignored); FR-013 contribution_end_age 37 stops the 401(k) $12,000/yr contributions from
  age 37 (2026-2027 paid, 2028+ zero; validate flags an out-of-range age); FR-026 Roth 401(k)
  employer money -> generated pre-tax sub-account at derived index n (699,996c/yr for the
  $100,000 salary match example; after-tax Roth deferral tax 2,082,000 = 1,317,000 fed +
  765,000 FICA) and employer_contributions_roth keeps it in the Roth account (balance
  1,699,996); TaxSettings.prior_year_income_cents drives the year-1 OAS clawback (98,190c ->
  total 216,222c) while later years use the settled net income (118,032c, no clawback).
- **Household wave — two-member households (all pass after D8 fix; 5 QA tests, 084336b):**
  - thing2 b590ae9 spouse_wages oracles (7 cases): payroll_tax_household_cents 200k+200k = 3,002,800c, 100k+100k = 1,530,000c, 150k+150k = 2,340,000c, 300k+0 = 1,623,900c, payroll_tax_cents(200k, MFJ) = 1,433,900c; settle MFJ 200k+200k agi 40,000,000, std 3,220,000, taxable 36,780,000, fed 7,346,800, payroll 3,002,800, total 10,349,600, marginal 0.24; 100k+100k taxable 16,780,000, fed 2,634,000, payroll 1,530,000, total 4,164,000, marginal 0.22; Single/HOH ignore spouse_wages (Single 50k: agi 50,000, fed 382,000, payroll 382,500, total 764,500; HOH taxable 2,585,000, fed 274,800, payroll 382,500, total 657,300); both 65+ MFJ 60k+60k additional 3,300, std 3,550,000, taxable 8,450,000, fed 964,400, payroll 918,000, total 1,882,400, marginal 0.12; spouse-only 65+ additional 1,650, std 3,385,000, taxable 8,615,000, fed 984,200, total 1,902,200; deferral clamp wages 30k+30k with 70k deferrals -> agi 0, fed 0, payroll 459,000, gross 60,000.
  - **(a) US MFJ couple (all pass, incl. two $200k earners payroll 3,002,800c after D8 fix 286e541):** primary born 1961 (retired at 65, life 70), spouse born 1966 (60 in 2026, retires at own 65 = 2031, life 72): 12 rows 2026-2037 (primary 76 at the end, horizon = spouse life expectancy); 2026-2030 income 6,000,000 (spouse salary after the primary retired), taxable 6,000,000 - 600,000 spouse 401(k) deferral - 3,385,000 = 2,015,000, fed 201,500, payroll 459,000, total 660,500, contributions 4,339,500 (600,000 deferral + 3,739,500 leftover saved), withdrawals 0, balance 5,339,500; 2031 spouse retires -> income 0, withdrawals 1,000,000/yr, final balance 15,697,500; spouse_65_plus: MFJ 50,000 pension -> 145,000 fed when both 65+ (taxable 1,450,000) vs 161,500 when the spouse is 50 (taxable 1,615,000). Two-high-earners assert: income 40,000,000, taxable 36,615,000, fed 7,307,200, payroll 3,002,800 (per-earner SS base; was 1,858,900 before 286e541).
  - **(b)+(c) Two SS claims + survivor years (pass):** primary born 1956 claim 70 -> 3,104,000, life 72; spouse born 1961 claim 65 -> 2,080,000, life 68; horizon = later life expectancy -> 3 rows 2026-2028; 2026/2027 income 5,184,000 tax 0 (50% provisional 2,592,000 < MFJ 3,200,000 base); 2028 primary gone -> income 2,080,000 (spouse own claim continues), balance 12,448,000.
  - **(d) CA couple CPP/OAS, split off/on (pass):** both 70 in 2026 with CPP 1,809,180 + OAS 915,000 (Ontario, life 72 -> 2 rows): row income 5,448,360, cpp 3,618,360, oas 1,830,000; tax == planner.ca.settle(... couple_split false) = 665,898c; with TaxSettings.income_splitting true == oracle couple_split true = 144,086c.
  - **(e)+(f) Inheritance + supportive income (pass):** one-time TaxFree 50,000,000 June 2027 + yearly TaxFree 1,200,000 from start (Savings 10,000,000): 2026 income 1,200,000 tax 0 balance 11,200,000; 2027 income 51,200,000 tax 0, withdrawals 0, balance 62,400,000 (lump lands in savings); 2028+ +1,200,000/yr; final 66,000,000.
  - **Single-member regression:** all 14 single-member fixtures plus every earlier oracle (us 56, ca 35, engine 104, core 14) still pass with unchanged expected values — single-member projections are unchanged by af9344d/b590ae9.
  - **UI (headless, 72da1f6, thing3, 64 tests):** Add spouse (max 2, Spouse / Partner card with all per-member fields, Remove spouse), Owner tabs on accounts/income streams, Add inheritance / windfall + Add supportive income presets.
- **Chart batch 3 UI (headless, 2f9d8d7):** Bracket tops master chip (bit 24), deduction-allowance
  line, taxes ticks effective + marginal max, MC fan phase-share strip legend; grow-in reveal
  via ui.spring (one-shot, snaps under reduced motion).
- **Chart batch 2 UI (headless, fcb877d):** the Results charts are driven by engine chart_data
  (net_worth_by_account, tax_components, bracket_tops, ordinary_taxable_income) with the Real
  (today's $) toggle, marginal-rate step, stacked tax components, and a Taxable income vs bracket
  tops overlay chart with a hover readout; drill view and recompute recompute chart data.
- **Chart bracket-overlay series — engine fc73ea2 (pass, 1 test over all 14 fixtures):** bracket_tops
  has one series per closed ladder bracket (US 6: bracket:10/12/22/24/32/35; CA federal 4:
  bracket:14/20.5/26/29 — the unbounded top band is omitted), values == the indexed upper bound
  for each row's year (idx = (1+inflation)^(year - RULES_YEAR)); deduction_allowance == US
  standard deduction + age-65 additional amount (filer 65+ in that year), CA federal BPA maximum.
- **Ladder exact-field oracle — thing2 f602b58 (pass, 1 test):** band-by-band values for US
  Single/MFJ/HOH (incl. 20,177,500 HOH 4th and 76,870,000 MFJ top), Single at index 1.03 (50,933.5
  rounding up to 50,934), IRMAA tiers at 1.0 and 1.1 (e.g. Single 1.1 tier 1 = 11,990,000 /
  15,070,000 with 8,932 / 1,595; top tier 55,000,000 / 53,570 / 10,010), marginal_rate_at at
  boundaries; CA Ontario federal/provincial bands, Alberta (6 bands, BPA 2,276,900, age 634,500 /
  4,723,400), Quebec (4 bands, BPA 1,895,200, age 398,600 / 4,295,500), NL (8 bands to 21.8%),
  Manitoba (47,000 / 100,000, BPA 1,578,000, age 372,800 / 2,774,900), Yukon (5 bands, BPA
  1,645,200, age 920,800 / 4,643,200) and Ontario at index 1.02 (federal 5,969,300 / 11,938,600 /
  18,506,900; provincial 5,496,900; BPA 1,678,100 / 1,324,900; age 939,200 / 4,736,200? no:
  4,736,100; OAS clawback 9,532,300; CPP 1,845,364; OAS 933,300).
- **Chart data series — engine 0b73bab (pass, 1 test over all 14 fixtures):** chart_data(plan, proj)
  reconciles with the year rows for every fixture: years/ages mirror the rows; net_worth_total ==
  total_balance_cents; the net_worth_by_account stack (one series per enabled account + Extra
  savings when present) and the 4-series net_worth_by_category stack both sum to the total;
  net_worth_real == nominal / inflation_index (within 0.01); income_total == income_cents ==
  sum(income_components); spending_total == expenses_cents == sum(spending_components);
  tax_components (federal, capital gains, NIIT, state/provincial, payroll, penalties, OAS
  clawback) sum to total_tax_cents; taxes_cumulative is the running sum; contributions_employee /
  employer / growth equal the per-account sums; withdrawals, shortfall, taxable/ordinary/AGI,
  aca_credit, effective/marginal/savings/withdrawal rates and returns copy the row fields;
  net_cash_flow = income - expenses - tax; real_cagr = (real[i]/real[0])^(1/i) - 1 (0 in the first
  row); series ids use the canonical prefixes (acct:, cat:, income:, spending:, tax:); every
  series has one value per row.
- **Chart ladder data — thing2 f602b58 (pass, 2 tests):** US bracket_ladder for Single/MFJ/HOH:
  contiguous 7-band ordinary ladder 10/12/22/24/32/35/37% with the 2026 breakpoints (Single
  12,400 ... 640,600; MFJ 24,800 ... 768,700; HOH 17,700 ... 640,600 with 201,750), 3-band
  preferential ladder (0/15/20% at 49,450 / 545,500 single, 98,900 / 613,700 MFJ, 66,200 / 579,600
  HOH), standard deduction == standard_deduction(); the ladder integral equals settle's federal
  income tax at EVERY band boundary and band midpoint; preferential ladder integral == settle's
  capital-gains tax (0 at the 0% top; 150,000c just above; 7,640,750c at 55,550,000 taxable);
  marginal_rate_at == settle marginal rate around boundaries; ss_provisional_thresholds
  (25,000/34,000 single+HOH, 32,000/44,000 MFJ); irmaa_tiers 6 tiers with the 2026 bounds and
  Part B/D surcharges (0/8,120/20,290/32,460/44,630/48,700 and 0/1,450/3,750/6,040/8,330/9,100)
  consistent with irmaa_part_b/d_cents at tier edges (threshold belongs to the tier below; top
  tier unbounded and inclusive). CA bracket_ladder: federal 5 bands (14/20.5/26/29/33%, breakpoints
  5,852,300 / 11,704,500 / 18,144,000 / 25,848,200), Ontario provincial 5 bands, constants (federal
  BPA 1,645,200; Ontario BPA 1,298,900; federal age amount 920,800 / threshold 4,643,200; Ontario
  age amount 634,200 / threshold 4,721,000; OAS clawback threshold 9,345,400; CPP max 1,809,180;
  OAS max 915,000); federal integral minus the 14% BPA credit == settle federal tax at 11 boundary
  and mid points on Alberta, Quebec net of the 16.5% abatement (1,201,793c at 100,000); provincial
  ladder integral == settle provincial_basic_tax_cents for all 13 provinces at 20,000 / 100,000 /
  200,000.
- **CA penalty dispatch — engine e2adc76 (pass, 1 test):** early withdrawal at age 50 from a
  $100,000 account, spending $10,000: US 401(k) withdraws 1,110,996c with a 10% penalty of
  111,096c (= 10% of the withdrawal, grossed up through the $1-tolerance settlement), federal tax
  0, total tax = penalty, balance 8,889,004c; Canadian RRSP withdraws exactly 1,000,000c with
  penalties 0 and tax 0, balance 9,000,000c; penalty_rate(plan, kind, age): US 401(k) 0.10 at
  50 / 0.0 at 60, HSA 0.20 at 60; CA 0.0 for every kind and age.
- **CA engine wiring: 13 provinces, CPP-only, OAS clawback (pass, 3 tests + 1 fixture):** the same
  $100,000 Ontario-style pension plan (member 65 in 2026) with the member's province varied over
  all 13 jurisdictions gives exactly the planner.ca.settle oracle values for the first year
  (federal, provincial/territorial, total tax) with RunContext.province carried — 13 distinct
  provincial results; CPP-only stream (no OAS, born 1954, age 72): income_cents = cpp_cents =
  1,000,000c, oas_cents 0, tax 0, saved 1,000,000/yr; fixtures/ca-oas-clawback (prior-year income
  $100,000 -> 98,190c clawback in 2026 only). The tax-parts invariant now includes
  TaxYear.oas_clawback_cents (clawback is reported in its own field and added to total tax).
- **US statutory limit tables — thing2 (IRS Notice 2025-67, Rev. Proc. 2025-19) (pass, 1 test, a42d771):**
  402(g) 24,500 + catch-up 8,000 at 50-59/64+ and 11,250 super catch-up at 60-63 (2,450,000 /
  3,250,000 / 3,575,000 / 3,250,000 at 40/50/60/64; 403(b)/Roth variants share it; indexed 1.1
  -> 2,695,000 and 3,575,000); IRA 7,500 + 1,100 at 50+ (750,000 / 860,000, Roth IRA too); HSA
  self-only 4,400 + 1,000 at 55 (440,000 / 540,000), family 8,750 (+1,000 at 55 -> 975,000);
  catch_up_limit 0 / 800,000 / 1,125,000; 415(c) 7,200,000 (79,200 at 1.1); Savings /
  TaxableBrokerage / NonRegistered / Rrsp -> 0 (no US statutory limit).
- **FR-104 engine + MultiSummary region + more limits + SS spouse/survivor (pass, 5 tests, 7b62fc3):**
  Medicare opt-in: standard premium 290,268c/yr (12 x (20,290 + 3,899)), pension $30,000 -> tax
  118,500c, leftover 2,591,232 / 5,182,464 / 7,773,696; IRMAA tier 1 (MAGI 120,000) 405,108c/yr,
  tax 1,711,900c; under 65 -> 0. ACA credit: age 55, pension $30,000, benchmark $9,000 ->
  credit 714,012c (gross tax 142,000c stays, excess refunded) -> balance 3,572,012 / 7,144,024;
  $70,000 (400% FPL cliff) -> 0 with tax 657,000c; age 65 -> 0. MultiSummary country/province:
  CA Alberta batch -> .Ca + Some(.Alberta); US batch -> .Us + None. limit_breaches: shared 402(g)
  group 401(k) $20,000 + Roth 401(k) $10,000 -> one ElectiveDeferral breach (2,450,000 / 3,000,000,
  account "k"); HSA 440,000 / 500,000; CA TFSA 700,000 / 800,000; CA RRSP 3,381,000 / 4,000,000.
  SS streams: spousal (worker PIA $24,000, born 1961, claim 65) 1,000,000c/yr; survivor (born
  1965, claim 60, age 61 in 2026) 1,716,000c/yr; tax 0.
- **P2 tax oracles — thing2 7ca789b / 73d2cbb / 015dbdb (pass, 4 tests):** SSA FRA months
  (1954 792 ... 1960 804; survivor 1956 792 ... 1962 804), retirement early/late factors
  (born 1960: 0.70 / 0.75 / 0.80 / 0.8667 / 0.9333 / 1.0 / 1.08 / 1.16 / 1.24; 1955-1959 at 62:
  0.7417 ... 0.7083; clamping), benefit amounts (PIA 24,000 at 62 16,800 / 67 24,000 / 70 29,760,
  65 born 1960 20,800), spousal (50% at FRA, 25/36%/mo early: 0.325 at 62 born 1960, 0.32917 born
  1959), survivor (71.5% floor, 0.75571 at 61, 1.0 at FRA), benefit_cents dispatch.
  2026 Medicare: Part B standard 202.90, IRMAA tiers 81.20 / 202.90 / 324.60 / 446.30 / 487.00 at
  the 109k/137k/171k/205k/500k (single) and 218k/274k/342k/410k/750k (MFJ) thresholds, Part D
  14.50 / 37.50 / 60.40 / 83.30 / 91.00, total premiums 202.90 ... 689.90, deductible 283,
  indexing 1.1 (threshold 119,900; 500k -> tier 4). ACA 2026: FPL $15,650 + $5,500, applicable
  percentage table 2.10% ... 9.96%, required contribution 1,859.88 / 1,105.87 / 5,976, credit
  7,140.12 at $30,000 with a $9,000 benchmark, 400% FPL cliff ($62,600 -> 2,765.04; $62,601 ->
  0), 100% FPL floor. Roth conversions (TaxFacts): 50,000 conversion == 50,000 pre-tax withdrawal
  for income tax (382,000c), no FICA / penalty; wages + conversion FICA on wages only (total
  2,522,000c); conversion raises provisional income (taxable SS 1,385,000c); not NII (no NIIT at
  AGI 21M; with 150k interest NIIT 38,000c).
- **Engine coverage — Roth / limits / SS stream / glide / CA wiring (pass, 5 tests):** FR-079
  FixedAmount 20,000 at 65 -> conversion 2,000,000c, federal 611,900c, no penalty, IRA 8,000,000
  / Roth 2,000,000 / leftover 4,388,100; FillBracket 0.12 on a $10,000 pension -> 5,855,000c
  conversion (taxable to the 50,400 top of 12%), tax 580,000c. FR-027: a $30,000 deferral on a
  $100,000 salary -> 1 limit_breach (ElectiveDeferral, limit 2,450,000, contributed 3,000,000,
  account "k"), contribution not truncated; $24,500 rule -> no breach. FR-035/103: SS benefit
  stream 2,080,000/yr (claim 65, born 1961), 3,104,000/yr (claim 70, born 1956), 1,680,000/yr
  (claim 62, born 1964), tax 0 below the provisional base. FR-029: glide path 0% -> 100% bonds at
  40 with stock 10% / bonds 0% -> 13,358,442 at 40 then flat through 49 vs 10% all the way
  without it; invalid target flagged. CA review-002 wiring: YearRow.cpp_cents/oas_cents
  (915,000 -> 1,006,500 at 75), RunContext.province Ontario (None for US), income_splitting
  couple split in the engine: 2,802,952c vs 4,162,565c single on a $150,000 pension.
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
- **CLI (33 tests pass):** argv parsing for all subcommands and errors; money/rate formatting;
  padding; real deflation; `metrics_of` against a hand-worked 4-row projection; exact
  `render_table` header and rows; `projection_csv` BOM/CRLF/header/row/metadata; CSV quoting and
  formula neutralisation (via Blood's `csv` package); `example` plan valid and 35 years old;
  validate errors incl. >1 MB document rejection (FR-151) and country/account-kind mismatch (US
  plan with RRSP, CA plan with 401(k)); run text/json/csv + rejected plans reported (exit 1);
  mc summary text + `--json` repeatable for a seed, different seed differs, out-of-range settings
  exit 2; help lists every command.

## UI / native / web smoke (thing3's apps, run by QA)

| Check | Result |
|---|---|
| `blood test packages/ui` (headless UI tests, 2f9d8d7) | 62 passed, 0 failed — chart batch 3: "chart overlays: bracket-tops master chip, deduction line, MC phase strip legend" (Bracket tops master chip toggles bit 24 on/off without dirtying; deduction_allowance length == rows; MC fan phase-strip legend dot + fan canvas render). Chart batch 2: "ChartData wiring: bracket overlay chart, real mode, chart-driven legends (FR-132)" (state.chart populated: net_worth_by_account >= 4, bracket_tops >= 4, ordinary_taxable_income length == rows; chart_bracket drawn with legend chip; Real chip + ToggleReal toggles today-dollar caption without dirtying; bracket-chart hover readout: ordinary taxable, marginal rate, next bracket top; bracket chip toggles bit 16). Chart batch 1: "upgraded charts: render smoke, legend toggles, axis ticks and hover tooltip (FR-132)" (chart_worth / chart_flow / chart_tax drawn, legend chips + axis ticks, chip Activate toggles series_hidden and does not dirty, tax component toggle, pointer Move sets hover chart + nearest year in the caption) and "Monte Carlo fan: gradient bands render, hover caption, legend present". Earlier: "palettes: default is Red, switching recolours through the Look roles"; "dirty flag: edits dirty the plan, Save/templates/imports clean it"; "close prompt: clean closes at once, dirty prompts and Save/Discard/Cancel behave"; "session round-trip restores unsaved work and prefs; a clean session restores prefs only". Earlier names: the Report tab renders a light print-friendly report (FR-153); the Report tab lays out every year row with no inner scroll; printable HTML report is self-contained and uses the shared report text (FR-153); opening the explain dialog moves keyboard focus to its Close button (FR-164); Tab traverses focus and the explain dialog keeps focus inside (FR-164); Escape closes the explain and import dialogs; Canada even income split toggle, province chrome and CPP/OAS breakdown; Canadian prior-year income feeds the OAS clawback field; Medicare premiums opt-in and ACA premium tax credit fields (US); Roth conversion rules add, edit, toggle and remove (FR-079); US Social Security fields on the member form (FR-035/103); a contribution-limit overage raises the Contribution limits callout (FR-027/137); withdrawal order strategies and the custom order field (FR-073); bond glide path toggle and fields (FR-029); account contribution end age and Roth employer match toggle (FR-013, FR-026); return scenario is view-only and shifts the projection (FR-124); MC trials sort/drill/back; MC region label; templates/clone/rename/open/delete (FR-006/140/002); native title-bar insets; plus the earlier violet/explain/chrome/settlement/MC-table tests |
| `scripts/build-native.sh` | ok — `bloodloss-native` (Mach-O arm64, 2,763,661 bytes, UI 72da1f6 + engine af9344d + 0.0.1); native session file `~/bloodloss-session.json` created on launch and an unsaved session restored across a force-kill |
| native launch | window opens and the process stays alive; interactive flows (typing, save/load, tabs) not automatable here — reported to thing3 as untested by QA |
| `scripts/build-web.sh` | ok — `apps/web/surface.wasm` 2,096,183 bytes compiled to wasm32-unknown-unknown (UI 72da1f6 + engine af9344d + 0.0.1) |
| `scripts/serve-web.sh` + HTTP fetch (shell b2c7daf) | index.html 200 (2,356 B; theme-color #EF4444, manifest link; manifest background_color #141012 / theme_color #EF4444, parses), surface.wasm 200 (2,096,183 B), js/host.js 200, js/render.js 200, js/abi.js 200, js/window.js 200, js/editor.js 200 (7,425 B), js/trap.js 200 (1,241 B), js/ui.wgsl 200 (35,119 B), manifest.webmanifest 200 (554 B), sw.js 200 (1,535 B), icon-192.png 200, icon-512.png 200 |
| headless Chrome load of `index.html` | no JS error (the `#error` box stays hidden), `start()` resolves |
| real screenshot attempt | failed on this host: headless Chrome (shell and full Chromium `--headless=new`) logs "GPU state invalid" (no WebGPU adapter); launching Brave in a fresh profile and using `screencapture -x` fails ("could not create image from display" — no screen-recording access from this process). Rendering was verified by thing3 via `ui.Window(.Headless)` + `read_pixels`. **Visual rendering is NOT verified by QA.** |

## Defect register

| # | Owner | Severity | Status | Summary |
|---|---|---|---|---|
| D1 | thing1 (engine) | medium (numeric drift, wrong phase) | **resolved** (engine 0.2.0) | Annual Amount-mode spending, salary, expense streams and DollarAmount rules were divided by 12 and rounded per month ($20,000/yr became $20,000.04/yr) and a 12–20c residual shortfall flipped the phase to Bankrupt. QA position: annual totals must reconcile exactly. Engine now uses `monthly_slice(annual, month)` so the 12 postings sum to the annual figure; zero-return-savings-drawdown, retirement-spend-down-order and shortfall-bankruptcy pass at tolerance 0. |
| D7 | thing1 + architect + lead | low (definition) | **resolved** (engine 0.2.0) | `analyze.success` required `final_balance > 0`, so a plan that funded every year and ended at exactly $0 was reported as failure. Now `success = reached retirement && total_shortfall == 0` (see the engine comment); the zero-return-savings-drawdown and retirement-spend-down-order fixtures pin success = true with a zero final balance. |
| D5 | architect (decided) | low (definition) | **resolved — decision recorded in DECISIONS.md / ARCHITECTURE.md** | `YearRow.contributions_cents` stays "total deposits into accounts" = employee rule contributions + employer contributions + surplus saved via leftover Save, including RMD proceeds rerouted to the Extra savings bucket. It is an *account inflows / contributions+savings* aggregate, NOT qualified or statutory retirement-plan contributions: `AccountYear.employer_cents` stays separate, statutory limit checks use eligible employee contributions only, and UI/methodology label/explain the aggregate. No oracle change: employer-match pins 8,838,000c/yr (= 10,000 employee + 7,000 employer + 71,380 saved) and lifetime 44,190,000c; rmd / rmd-with-returns pin RMD proceeds counted as contributions (813,008c ... 2,674,578c); single-401k growth pins 2,555,000c/yr (200,000 deferral + 2,355,000 saved). |
| D8 | thing1 (engine) | high (wrong tax: FICA caps) | **resolved** (engine 286e541) | Two-member US household FICA is computed on COMBINED wages (wages_cents = primary + spouse) with one SS wage base and one Additional Medicare calculation: two $200,000 earners produce payroll 1,858,900c (6.2% x 184,500 + 1.45% x 400,000 + 0.9% x 150,000) instead of the per-earner oracle 3,002,800c (6.2% x 184,500 x 2 + 5,800 + 1,350 on combined wages over 250,000). planner.us already provides spouse_wages_cents / payroll_tax_household_cents (b590ae9, 7 oracles pass); the engine's US fact builder does not yet pass the spouse wage. Fixed in engine 286e541 (build_us_facts passes member[1] salary as spouse_wages_cents); the QA test now passes: two $200,000 earners -> payroll 3,002,800c, taxable 36,615,000c (filer-65 std 3,385,000), fed 7,307,200c. Single-earner and one-earner couples are unaffected (30M + 0 matches the oracle 1,623,900c). |
| D6 | thing1 (engine) | info | note | `withdrawal_start_age` is not enforced (by design per current engine notes); the `rmd` fixture deliberately sets 80 on the IRA to prove an RMD is still due at 75 (FR-074/FR-076). |

## Fixtures (`fixtures/`)

Each plan fixture is `plan.json` + `expected.json` (hand arithmetic in `arithmetic`) + QA comparison in
`packages/qa/qa_tests.blood`. Rule-only fixtures are `cases.json` (arithmetic + sources) checked by
the oracle tests in the same file: `fixtures/ss-taxation` (US) and `fixtures/ca-tax` (Canada).

| Fixture | Pins | Result |
|---|---|---|
| `zero-return-savings-drawdown` | $100,000 savings, $20,000/yr for 5 rows (ages 65..69), zero return/inflation; balances 8M/6M/4M/2M/0; success with zero final balance | ✅ exact (tolerance 0) |
| `single-401k-contribution-growth` | 401(k) $10,000 + $2,000/yr monthly for 5 years at 5% (bounds for end-of-month vs start-of-month posting), 10 retirement years of growth; auto savings bucket flat (cash 0%); lifetime growth bounds | ✅ (passes within the documented bounds) |
| `retirement-spend-down-order` | FR-071 order at 65+: bracket-fill pre-tax, then Roth (basis first), then taxable; exact per-account balances; success true at $0 final | ✅ exact |
| `rmd` | RMD start age and Uniform Lifetime divisors; withdrawal_start_age 80 does not suppress RMD; exact RMD amounts and IRA balance path; RMD cash to the auto savings bucket; zero tax below the standard deduction | ✅ |
| `capital-gains-basis` | pro-rata cost basis (0.60 basis -> 0.40 gain on every withdrawal, ratio preserved), 0% LTCG band | ✅ (tolerance 12c for monthly rounding) |
| `employer-match` | flat 3% + 100% first 3% + 50% next 2% = $7,000/yr; $10,000/yr deferral; 2026 income tax $10,970 + FICA $7,650 = $18,620/yr paid from the tax reserve; net surplus $71,380/yr to the auto savings bucket; row contributions = employee + employer + leftover = $88,380/yr; retirement at 40 stops contributions | ✅ (tolerance 100c) |
| `shortfall-bankruptcy` | $50,000 vs $20,000/yr -> shortfall starts age 67, Bankrupt sticky, total shortfall 5,000,000, retirement spending (funded Retirement rows only) 4,000,000 | ✅ exact |
| `rmd-with-returns` | RMD is taken in January from the prior Dec-31 balance BEFORE that year's return (200,000 / 24.6 = 813,008c, not 200,000 x 1.09); IRA grows 10%/yr; next RMDs 890,536 / 971,034; RMD cash to savings bucket | ✅ |
| `cash-vs-taxable-order` | Retirement order: pre-tax bracket-fill -> Roth -> **Cash (Savings) -> taxable**; $10,000 savings + $20,000 taxable vs $15,000/yr -> savings, then taxable, then shortfall at 67 | ✅ |
| `unpaid-tax-residual` | Tax owed with no assets to pay it: $100,000/yr pension + $100,000/yr living expense (so the tax reserve is empty at year end), nothing saved -> tax $13,170/yr recorded in `total_tax_cents` AND added to shortfall and the settlement residual (3 x 13,170 = 39,510), Bankrupt from year 1, never negative | ✅ (tolerance 12c) |
| `ss-taxation` (cases.json) | taxable Social Security tiers (IRC 86 / Pub 915), full settle case, standard deduction, bracket boundaries, penalties, RMD table | ✅ all oracle assertions pass |
| `ca-tax` (cases.json) | Canada ca-2026.v1: 2026 federal brackets + BPA credit, Ontario surtax tiers + health premium, Quebec abatement, couple even-split, CPP early/late + clamping, OAS deferral/75+/clawback, RRIF minimums + start age 72, RRSP/TFSA/FHSA limits, no early penalty (CRA/ESDC/ITA sources) | ✅ all 8 QA oracle tests pass |
| `ca-savings-drawdown` | Canada non-registered cash $100,000, $20,000/yr for 5 rows: balances 80k..0, realised gain 0, tax 0 (CA has no plain Savings kind) | ✅ exact |
| `ca-tfsa-order` | CA order: registered bracket-fill (RRSP $10,000, taxable 10,000 -> federal 1,400 < BPA credit 2,303 -> 0 tax) -> TFSA ($10,000 then $20,000) -> non-registered ($20,000); success at $0 | ✅ exact |
| `ca-rrif-minimums` | RRIF/LIRA prescribed factors 5.40% / 5.53% / 5.67% at ages 72/73/74 + RRSP minimum from 72; 1,350,000 / 1,307,845 / 1,266,800 withdrawn to the auto savings bucket; total balance $250,000; tax 0 | ✅ exact |
| `ca-cpp-oas` | CPP $10,000/yr + OAS $9,150/yr at 65, OAS x1.10 from 75 (2029): income 1,915,000 then 2,006,500; ON tax 40,000 (fed 37,772 + prov 2,228) then 62,440 (50,582 + 11,858 with health premium 390); surplus saved 1,875,000/yr then 1,944,060/yr | ✅ exact |
| `ca-contribution-limits` | Unlimited rules: RRSP capped at 18% of $40,000 = 720,000 (< $33,810 dollar limit), TFSA 700,000, ON tax 358,918 (fed 228,872 + prov 130,046), leftover 2,221,082/yr to the bucket; 30 accumulation years + retirement row 2056 | ✅ (tolerance 12c) |
| `ca-retirement` | Combined CA plan (Ontario, born 1954, ages 72-75): RRIF minimum + CPP $10,000 + OAS $9,150 (x1.10 from 75) with tax and age-65 credits: tax 27,300 / 26,288 / 25,303 / 29,828; final balance 17,642,781; lifetime taxes 108,719 | ✅ exact |
| `ca-oas-clawback` | CA OAS recovery tax in year 1 from TaxSettings.prior_year_income_cents = $100,000: 2026 clawback 98,190c (total tax 216,222 = 48,860 fed + 69,172 ON + clawback), 2027/2028 no clawback (118,032); balances 2,698,778 / 5,495,746 / 8,292,714 | ✅ exact |

## CLI (`packages/cli`, verified)

| Command | Verified by |
|---|---|
| `example` | cli test + manual: prints `planner.core.demo_us()` pretty JSON (valid, age 35, 401k + Roth IRA + taxable + savings, salary, expenses, retirement 65, life 90) |
| `validate <plan.json>` | cli tests (valid example; duplicate id; schema_version 2; broken JSON; life-expectancy cross-check) + manual |
| `run <plan.json>` (text) | cli tests: header, start/retirement/end line, rules line (incl. `scenario <label>`), exact yearly table columns, metrics lines; manual end-to-end on every fixture |
| `--scenario conservative\|expected\|optimistic` (on `run` and `export-csv`, default expected) | cli tests: parse (default / each value / case-tolerant first letter), unknown or missing value → usage error exit 2; `with_default_scenario` applied to a copy before projecting (Conservative final < Expected < Optimistic on the demo plan); text header says `scenario <label>`; CSV metadata line `# scenario: <label>`; `export-csv --scenario` equals `run --csv --scenario`; manual: `run … --scenario conservative`, `export-csv … --scenario conservative` |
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
lifetime contributions = sum of row `contributions_cents` — total deposits into accounts: employee
rule contributions + employer + surplus saved via leftover Save (RMD proceeds rerouted to Extra
savings included), not statutory retirement-plan contributions (D5 decision); lifetime
withdrawals = sum of row `withdrawals_cents`; retirement spending = sum of
`spending_target_cents` over every non-Accumulation row (Bankrupt rows included).

CSV column labels are country-aware (architect review): column positions are unchanged, but the
AGI column is `Tax AGI (cents)` for US plans and `Net Income (cents)` for Canadian plans (T1 line
236) and the sub-national column is `State Tax (cents)` for US and `Provincial Tax (cents)` for
Canada. `planner.cli.csv_header(country)` takes the plan's country; CLI test "csv header labels
follow the plan country" pins both headers (31 columns, identical otherwise) and the CA CSV
metadata (`# country: Canada`, `# rules_id: ca-2026.v1`).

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
| FR-002 | P1 | Plan management: list with status badge (In progress / Success / Failed from a fixed-returns run), create … | ◐ partial | UI: saved-plans list (rename/open/delete, session-scoped), Clone plan, New from template, status badge not QA-verified; persistence is native-only (file + session) and session-scoped in the browser. 9dadb62 removed the top-bar "Load demo" button — the templates row "Standard" opens the same demo plan; 0a45899 moved Load/Reset/Save report into the ⋯ actions menu and Reset always asks for confirmation (headless test "actions menu: Save report / Load / Reset (with confirmation) and palette reset"). |
| FR-003 | P0 (model) / P1 (UI) | Household/couple data model from day one: members with own birth date, retirement, planning end; … | ✅ verified | verified: engine af9344d projects two-member households (members[0] primary, members[1] spouse; QA test: spouse salary 4,000,000c 2026-2035 then 0 from the spouse own age-65 retirement in 2036 while the primary retired in 2026; horizon to the later life expectancy -> 17 rows 2026-2042, primary 81 at the end; MFJ std 3,220,000 + filer-65 additional 165,000 = 3,385,000 -> taxable 615,000 -> fed 61,500 + payroll 306,000 = 367,500; chart income part income:salary_spouse; validate rejects a 3rd member); planner.us b590ae9 MFJ spouse-wage helpers; UI 72da1f6: "Add spouse" (max 2; spouse card "Spouse / Partner" with every per-member field incl. US SS and CA CPP/OAS; CA province household-level on Member 1; Remove spouse), Owner tabs (Member 1 / Spouse) on accounts and income streams, income presets "Add inheritance / windfall" + "Add supportive income" (headless UI tests); planner.us b590ae9 adds MFJ two-member helpers (spouse_wages_cents, per-person SS wage base, 0.45%/0.9% Additional Medicare on combined wages, combined income tax; us tests). Household wave verified (QA 084336b on engine af9344d + us b590ae9): spouse salary runs to the spouse's own retirement (2031) after the primary retires; spouse-owned 401(k) receives the 600,000/yr deferral while the spouse works; household horizon = later life expectancy (12 rows, primary 76 at the end); MFJ combined tax 201,500 fed + 459,000 payroll; spouse_65_plus switches on at the spouse's 65 (145,000 vs 161,500 on a 50,000 pension); two SS claims at own claim ages with survivor years after the primary's life expectancy (3,104,000 + 2,080,000 -> 2,080,000; see FR-103); CA couple CPP/OAS both members with income_splitting off/on (665,898 vs 144,086); inheritance lump sum + supportive income presets (tax-free, lands in savings); single-member fixtures unchanged. D8 fixed (286e541): two $200k earners payroll 3,002,800c (per-earner SS wage base), taxable 36,615,000, fed 7,307,200. |
| FR-004 | P0 (Single) / D‑003 (MFJ) | Filing status: US Single / Married Filing Jointly / Head of Household; Canada single vs "taxed as a couple" … | ◐ partial | Single verified end-to-end (fixtures, tax oracles); MFJ verified end-to-end for a two-member household (MFJ brackets + 3,220,000 std + filer/spouse age-65 additional 1,650; single-earner MFJ 201,500 fed + 459,000 payroll on 6,000,000; both-working 40,000,000 -> taxable 36,615,000, fed 7,307,200); planner.us settles MFJ wages + spouse_wages with combined AGI/income tax and per-earner FICA (7 oracles pass; HOH tax-rule oracles pass, HOH ignores spouse_wages). D8 resolved (286e541): the engine passes the spouse wage through and two $200,000 earners pay the per-earner SS wage base (3,002,800c). |
| FR-005 | P1 | Country mode US (USD) / CA (CAD): switching country asks confirmation, resets country-specific entities to … | ◐ partial | Country enum + `account_matches_country` validation rule exist and both pass `blood test`; no country switch/reset flow. |
| FR-006 | P1 | Defaults & templates: per-country default profile/assumptions/accounts; demo templates ("Standard plan", … | ◐ partial | UI d89a4c1: "New from template" (Standard / Early retirement / Minimal from planner.core.templates()), Reset keeps country+theme; 41 headless UI tests pass; per-country reset/templates flow not QA-verified interactively. |
| FR-007 | P2 | Net-worth tracker (optional): list of assets (typed) and liabilities with value/balance, URL, updated date; … | ⬜ not started | P2, not started. |
| FR-008 | P0 | Validation: every input validated by typed schema with field ranges and cross-field rules (e.g. current age … | ◐ partial | `planner.core.validate` runs behind `planner.cli validate` (tested: duplicate account id, schema_version, >1 MB document, CA/US account-kind mismatch, broken JSON, retirement-age/life-expectancy cross-check); D3/D4 resolved in core 43f0ec6; remaining gap: duplicate expense/debt/asset-id checks. |
| FR-009 | P0 | Privacy / local-first: all data stays on the device by default; per-plan private flag; no telemetry required … | ◐ partial | no network, telemetry or account code exists (local-first by construction); storage/private flag pending. |
| FR-010 | P0 | Timeline: birth month/year (age derived from dates, not floats), life expectancy / planning end date, current … | ✅ verified | age-from-dates verified: core `member age` test, every fixture asserts year+age rows, and the row-count invariant checks rows == ages start..life_expectancy-1 for all 7 fixtures. |
| FR-011 | P1 | Retirement trigger: (a) fixed retirement age; (b) SWR target — retire when portfolio × SWR covers annual … | ✅ verified | FixedAge verified in all fixtures; SwrTarget verified by a QA test (rate 0.2 on 10,000,000 meets 2,000,000 spending -> retires the first month at 35, context.retirement_age 35, rows Retirement; rate 0.1 never meets -> stays Accumulation, retirement_age = end_age + 1, success false). Sticky-once-retired and the debt-payment term are not separately fixtured. |
| FR-012 | P0 | Already-retired plans work: withdrawals start today, labels read "Portfolio today / this year"; ages have no … | ✅ verified | already-retired plans verified by fixtures zero-return-savings-drawdown, retirement-spend-down-order, rmd, rmd-with-returns, capital-gains-basis, cash-vs-taxable-order, unpaid-tax-residual, shortfall-bankruptcy (retirement_age == start age) and the $0-balance path by unpaid-tax-residual; `validate` allows retirement_age < current age after core 43f0ec6. UI labels pending. |
| FR-013 | P1 | Per-member contribution end age and retirement date support (spouse retires first; accounts stop contributing … | ✅ verified | Verified (QA 084336b + earlier): Account.contribution_end_age stops the 401(k) $12,000/yr at the primary's age 37 (2026-2027 paid, 2028+ zero; validate flags an out-of-range age); per-member retirement sequencing now works: spouse born 1966 retires at own age 65 (2031) after the primary (retired 2026), spouse-owned 401(k) contributes 600,000/yr only 2026-2030 and the household continues to the spouse's life expectancy (2037). |
| FR-014 | P1 | Timeline visualisation: one line marking today, retirement, plan end, saving/retired spans, income-stream … | ◐ partial | UI (thing3) builds and loads; timeline visuals not QA-verified beyond the headless UI tests. |
| FR-020 | P0 | US account types: 401(k), Roth 401(k), 403(b), Roth 403(b), Traditional IRA, Roth IRA, Taxable brokerage, … | ✅ verified | US kinds and tax treatments: 401(k), Traditional IRA, Roth IRA, taxable brokerage, savings exercised in fixtures; classification covered by core tests. |
| FR-021 | P0 | Common account fields: name, type, balance, owner (self/spouse), withdrawal start age, expected return … | ◐ partial | verified: balance, cost_basis (capital-gains-basis), contribution_basis (spend-down order), percent_bonds/100%-stock return (single-401k growth); `withdrawal_start_age` is NOT enforced (D-note, see FR-076); `expected_return` override not QA-checked. |
| FR-022 | P1 | Canadian account types: RRSP, Employer RRSP, TFSA, RRIF, LIRA, LIF, FHSA, Non-registered. | ◐ partial | enum values + `tax_treatment` pass core tests; no Canadian engine/rules. |
| FR-023 | P0 (USD/yr) / P1 (rest) | Contributions: annual dollar amount with growth rate; % of salary mode; per-account salary + raise override … | ◐ partial | annual DollarAmount rules verified by fixtures single-401k-contribution-growth ($2,000/yr) and employer-match ($10,000/yr); no growth rate or %-of-salary mode in the model yet. |
| FR-024 | P1 | Contribution waterfall / rules (Ignidash model): ordered rules (integer rank, drag-reorder), types dollar … | ◐ partial | rank order, max-balance, income-link not QA-exercised; leftover Save verified (RMD cash and salary surplus land in the auto 'Extra savings' bucket, fixtures rmd / employer-match); leftover Spend implemented, not in a QA fixture yet. |
| FR-025 | P1 | Employer contributions: flat % of salary (non-elective) + stacked match tiers ("100% of first 3%, then 50% of … | ✅ verified | employer-match fixture verifies flat 3% + 100%-of-first-3% + 50%-of-next-2% = $7,000/yr with percent-point inputs (3.0, 5.0); D2 resolved (core 43f0ec6 aligned demo + model comment); annual dollar cap not QA-exercised. |
| FR-026 | P1 | Roth 401(k) employer money goes to a generated pre-tax sub-account by default ("‹name› – employer … | ✅ verified | verified: a Roth 401(k) employer match lands in a generated pre-tax sub-account (derived index n; 699,996c/yr on a $100,000 salary with 3% flat + 100%/50% tiers; employee Roth 401(k) balance unchanged); employer_contributions_roth = true keeps the 700,000c in the Roth account; after-tax Roth deferral tax 2,082,000c = 1,317,000 federal + 765,000 FICA. |
| FR-027 | P1 | Statutory contribution limits with catch-ups, indexed by the plan's inflation assumption from the table year: … | ◐ partial | verified: US limit tables by oracle (402(g) 24,500 + 8,000 catch-up at 50-59/64+, 11,250 super catch-up at 60-63, IRA 7,500 + 1,100, HSA 4,400/8,750 + 1,000, 415(c) 72,000, indexing); CA limits end-to-end (ca-contribution-limits: RRSP 18% cap 720,000, TFSA 700,000) + planner.ca oracles (33,810 / 7,000 / 8,000); engine YearRow.limit_breaches for every group (401(k) $30,000, shared 401(k)+Roth, HSA, CA TFSA/RRSP; inputs kept as entered) and the UI Contribution-limits callout (headless test). Not verified: mega-backdoor Roth, per-person/spouse sharing of IRA/HSA groups, interactive UI warning. |
| FR-028 | P0 | Accumulation projection: year-by-year `balance × (1 + r) + contributions` to the effective retirement age; … | ✅ verified | single-401k-contribution-growth checks balance bounds at 2026, 2030, 2031, 2040; employer-match checks the 5-year accumulation path exactly; conservation invariant holds for every fixture. |
| FR-029 | P2 | Glide path: enable toggle, end time point (date or age), target bond allocation; linear interpolation of the … | ✅ verified | verified by a QA test: 0% -> 100% bonds at age 40 with stock 10% / bonds 0% -> 10,000,000 x 1.10 x 1.08 x 1.06 x 1.04 x 1.02 = 13,358,442 (monthly rounding), flat (100% bonds) after end_age, far below the no-glide 10%-a-year path; validate flags an out-of-range target. Taxable-first rebalancing / drift threshold not applicable (no rebalancing trades in scope). |
| FR-030 | P0 | Income stream entity: name, amount (pre-tax), frequency (one-time, yearly, quarterly, monthly, biweekly, … | ◐ partial | salary and one living-expense stream verified; general income streams (frequency, withholding, time points) not QA-exercised. |
| FR-031 | P0 (wages, SS, other, tax-free) / P2 (SE, pension, rental) | Income tax treatments: wages (W‑2) with required withholding %, Social Security (withholding 0/7/10/12/22), … | ◐ partial | wages verified (employer-match: federal + FICA on $100,000); Social Security / pension / other-income streams have no QA fixture. |
| FR-032 | P0 | Inflation-adjusted vs fixed nominal income streams; optional end age (inclusive, ≥ start); lifelong when … | ◐ partial | model fields only; inflation-adjusted vs nominal not in a QA fixture. |
| FR-033 | P0 (basic) / P1 (caps) | Payroll: FICA 7.65% on wages (with SS wage-base cap and 0.9% Additional Medicare on high wages in roadmap), … | ◐ partial | FICA 7.65% verified inside employer-match's lifetime tax $93,100/yr-equivalent (test tax $18,620/yr = $10,970 income + $7,650 FICA); wage-base cap and Additional Medicare not QA-exercised. |
| FR-034 | P2 | Pensions & annuities: pension with survivor fraction; annuity with exclusion-ratio partly tax-free; pension … | ⬜ not started | P2 pensions/annuities not started. |
| FR-035 | P1 (CPP/OAS) / P2 (US claiming) | Jurisdiction-calculated benefits (see FR‑100..115): US Social Security benefit estimate from … | ✅ verified | CPP/OAS verified end-to-end (ca-cpp-oas, ca-retirement fixtures + planner.ca oracles). US Social Security verified: SSA FRA months + early/late/spousal/survivor factors and amounts by oracle, and the engine streams the benefit from Member.ss_amount_at_fra_cents/ss_claim_age (claim 65 -> 2,080,000/yr; claim 70 -> 3,104,000/yr; claim 62 -> 1,680,000/yr, taxed via the Pub 915 worksheet). No claiming-age explorer (FR-037, P2). |
| FR-036 | P0 | Income pays for spending first: income streams and benefits count toward the year's spending need, reducing … | ◐ partial | verified for salary (single-401k growth: living expense paid from salary, no withdrawals) and RMD cash (rmd fixture: proceeds not re-withdrawn); SS/other income paths not exercised. |
| FR-037 | P2 | Social Security claiming explorer: compare claiming ages 62–70, breakeven, present-value estimate, couple … | ⬜ not started | P2. |
| FR-040 | P0 | Expense entity: name, amount, frequency, timeframe (same time points/frequencies as income), growth rate + … | ✅ verified | expense entity verified: single-401k-contribution-growth pays a $40,000/yr living expense from Start to Retirement exactly; unpaid-tax-residual exercises a lifelong income stream (end None, D4 resolved). |
| FR-041 | P0 (SWR) / P1 (amount+steps) | Spending modes: (a) SWR — spend SWR × portfolio at retirement (pre-tax); (b) target amount — annual spending … | ◐ partial | Amount mode verified by all 7 fixtures; age steps and WithdrawalRate (SWR) mode have no QA fixture yet. |
| FR-042 | P0 | Spending gross-up & shortfall: in amount mode gross up withdrawals iteratively until spending + tax settles … | ✅ verified | shortfall + bankruptcy + depletion age verified by shortfall-bankruptcy (5,000,000c total, age 67, exact), cash-vs-taxable-order, short-return-path and unpaid-tax-residual (unpaid tax added to shortfall, residual reported); D1 fixed (monthly_slice) so annual targets reconcile exactly. Iterative tax gross-up beyond those cases not exercised. |
| FR-043 | P2 | Expense categories & budgeting: essential vs discretionary ("must spend" / "like to spend"), Basic vs … | ⬜ not started | P2 budgeting. |
| FR-044 | P1 (one-time) / P2 (periodic, phases) | One-time & periodic expenses: one-time (inheritances, windfalls, big purchases) and every‑N‑years expenses … | ◐ partial | P1 one-time expenses verified by a QA test (roof 1,000,000 at Start paid in 2026 only; car 500,000 at Age 67 paid in 2028 only; balances/withdrawals exact); every-N-years expenses and spending phases (P2) not started. |
| FR-045 | P2 | Healthcare costs: Medicare premiums & tiering, IRMAA surcharge (2-year MAGI lookback), ACA premium tax … | ⬜ not started | P2. |
| FR-046 | P2 | Charitable giving & QCDs: QCDs from IRAs (≥70½) count toward RMD, excluded from income; deductible charitable … | ⬜ not started | P2. |
| FR-047 | P2 | Property/local taxes and deductible expenses (SALT, mortgage interest, medical expense floor → itemized). | ⬜ not started | P2. |
| FR-048 | P1 | Savings rate per year displayed (savings ÷ income) and withdrawal rate per year (withdrawals ÷ reconstructed … | ✅ verified | YearRow.savings_rate and withdrawal_rate verified by a QA test: drawdown 2,000,000 on 10,000,000 -> 0.20 then 0.25 (opening portfolio reconstructed from the row); accumulation 500,000 contributed on 1,000,000 income -> 0.50, withdrawal_rate 0. UI display not QA-verified. |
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
| FR-072 | P1 | Withdrawal ordering — Canada: RRIF/LIF minimums → fill top of first federal bracket (14%) → TFSA → … | ✅ verified | verified in the engine (fixtures/ca-tfsa-order, ca-savings-drawdown): registered bracket-fill to the top of the 14% federal bracket (never more than the need) -> TFSA -> cash -> non-registered -> remaining registered; no early penalties; ca-rrif-minimums runs the minimums first. Federal-bracket-fill ceiling above 5,852,300c (second bracket) not exercised by a fixture. |
| FR-073 | P1 (order) / P2 (guardrails) | Configurable drawdown order / strategy: user-defined account order, proportional withdrawals, … | ✅ verified | P1 withdrawal order verified: Default + TaxableFirst (cash first), TaxDeferredFirst (401(k) first), RothFirst, Proportional (by balance, within 60c), Custom { order } (ids in order, unknown ids ignored) — all with exact per-account balances and zero tax on a one-row retired plan; guardrails (P2) not started. |
| FR-074 | P0 (US) | RMDs: SECURE 2.0 start age 73 (born <1960) / 75 (born ≥1960), IRS Uniform Lifetime Table (73→26.5 … 120→2.0), … | ✅ verified | rmd fixture: born 1951 -> RMD starts at 75 in this timeline, withdrawal_start_age=80 does not suppress it, amounts 813,008 / 809,578 / 802,507 / 798,859 / 795,073 and the IRA balance path exact; rmd-with-returns proves the January RMD uses the prior Dec-31 balance BEFORE that year's 10% return (813,008 not 886,178) and grows to 890,536 / 971,034; proceeds go to the auto savings bucket. |
| FR-075 | P1 | Canadian minimum withdrawals: RRSP/LIRA convert at 71, first minimum at 72, existing RRIF/LIF every year; … | ✅ verified | verified: planner.ca oracles (factors 1/(90-age) to 70; 5.28% at 71 ... 20.00% at 95+; start 72) and the engine fixture ca-rrif-minimums (RRIF and LIRA at 72/73/74: 540,000 / 523,138 / 506,720 each; RRSP first minimum 270,000 at 72 then 261,569 / 253,360; proceeds to the auto savings bucket). RRSP-to-RRIF account conversion itself is not modelled (RRSP simply pays the same factor from 72). |
| FR-076 | P1 | Withdrawal start ages: per-account start age (default per type, stored only when non-default, validated); … | ◐ partial | defaults exist in `planner.core`; engine does not enforce `withdrawal_start_age` (rmd fixture deliberately sets 80). |
| FR-077 | P0 | Cost basis & basis ordering: taxable withdrawals realise gains by pro-rata cost basis ratio; Roth withdrawals … | ✅ verified | capital-gains-basis fixture: pro-rata 0.60 basis -> 0.40 of each withdrawal is a realised gain (800,000c per $20,000, tolerance 12c for monthly rounding), basis path holds; retirement-spend-down-order exercises Roth contribution basis (no penalty, no tax) and pre-tax ordinary income. |
| FR-078 | P0 (US 10%) / P2 (SEPP) | Penalties: 10% early-withdrawal penalty on US pre-tax withdrawals before 59½ (wherever in the order), 10% on … | ✅ verified | verified: penalty-rate oracle (10% Traditional/Roth under 60, HSA 20% under 65, 0% taxable/savings, CA always 0) and the engine dispatch (e2adc76): a US 401(k) withdrawal at 50 withdraws 1,110,996c with a 111,096c penalty grossed up through settlement (total tax = penalty, federal 0) while a Canadian RRSP withdrawal at 50 pays 0 penalty (1,000,000c withdrawn, tax 0); penalty_rate(plan, kind, age) routing checked for US vs CA plans. SEPP/72(t) and Rule of 55 bypasses (P2) not modelled. |
| FR-079 | P2 | Roth conversions: user-entered conversions and strategy modes (bracket-fill to top of a chosen bracket, fixed … | ◐ partial | verified: planner.us TaxFacts.roth_conversion_cents (5 oracles) and the engine (FixedAmount 20,000 -> federal 611,900c, no penalty, IRA -> Roth move, basis grows; FillBracket 0.12 -> 5,855,000c conversion, tax 580,000c). UI 5d7c7c7 adds Roth-conversion rules (from/to, age range, Fixed amount / Fill bracket, Off/Remove) and a "Roth conv" year-table column (headless tests). P2 parts not modelled: 5-year rule (simplified to immediate basis), pro-rata, ladder, IRMAA-limit / lowest-lifetime-tax / estate strategies. |
| FR-080 | P1 | Portfolio sufficiency: (a) show "portfolio at retirement / portfolio today" with real equivalent and … | ◐ partial | planner.cli metrics = planner.engine.analyze: portfolio at retirement, final balance (+ today's dollars), success, bankruptcy age, retirement spending (funded Retirement rows) verified against the hand-worked sample and all 10 fixtures; portfolio-needed / sustainable-withdrawal / per-account depletion not started. |
| FR-081 | P0 | Sequencing/ordering of phases: phase each year is Accumulation / Retirement / Bankrupt (sticky SWR … | ✅ verified | phases verified: Accumulation -> Retirement at age 40/65 in fixtures; Bankrupt from the first short year (shortfall-bankruptcy 2028 age 67). |
| FR-082 | P0 | Excess income / surplus handling: repay prior shortfall from surplus first, then contribute per contribution … | ◐ partial | leftover Save verified (rmd, rmd-with-returns, employer-match, single-401k growth) and leftover Spend (unpaid-tax-residual, short-return-path); leftover at year end comes from the tax reserve after tax is paid; leftover-saved amounts count in contributions_cents per the D5 decision; shortfall carry repaid from later surplus not QA-verified. |
| FR-090 | P0 | Federal ordinary income tax from versioned, citable bracket tables by filing status (Single, MFJ, HOH), … | ✅ verified | independent QA oracles pass: 2026 single brackets at 10%/12% boundaries (taxable 1,240,000 -> 124,000; 1,241,000 -> 124,120 with marginal 0.12); settle case $20,000 ordinary + $30,000 SS -> 92,500 tax; employer-match fixture pins tax of 1,862,000/yr through the engine (income tax 1,097,000 + FICA). |
| FR-091 | P0 | Standard deduction (by filing status, indexed) applied before brackets, greedily to ordinary income then … | ✅ verified | oracle: 2026 standard deduction Single 16,100 / MFJ 32,200 / HOH 24,150; applied before brackets in the settle oracle; zero-tax results in capital-gains-basis and rmd rely on it. |
| FR-092 | P2 | Itemized deductions (P2): mortgage interest, SALT cap, charitable, medical above AGI floor; `max(standard, … | ⬜ not started | P2. |
| FR-093 | P0 | Long-term capital gains 0/15/20% stacked on taxable ordinary income (US), with qualified vs non-qualified … | ◐ partial | 0% LTCG band verified (capital-gains-basis: $8,000 gains taxed $0); dividend character oracle: qualified dividends $10,000 stack at 0% above $8,900 ordinary ($890 tax) while the same $10,000 as interest is ordinary ($2,020); 15%/20% bands not QA-checked. |
| FR-094 | P1 | Net Investment Income Tax 3.8% on the lesser of net investment income or MAGI above $200k/$250k/$200k … | ◐ partial | NIIT implemented in planner.us (owner tests); no QA oracle yet. |
| FR-095 | P0 | Taxable Social Security via provisional income: 0 / 50% / up to 85% tiers; thresholds frozen (Single/HOH … | ✅ verified | QA oracle: 8 cases across the 0 / 50% / 85% tiers for Single and MFJ (incl. exact base amounts 25,000 / 34,000 and 32,000 / 44,000) plus the full settle case (535,000 taxable SS) — all exact. |
| FR-096 | P1 (FICA), P2 (SE tax) | FICA & payroll (see FR‑033): 7.65% wages; wage-base cap and Additional Medicare tax 0.9% over $200k/$250k; … | ◐ partial | FICA verified via employer-match (7.65% of $100,000 = $7,650/yr); wage base, Additional Medicare and SE tax not QA-exercised. |
| FR-097 | P1 | Capital loss deduction capped at $3,000/yr with unlimited carry-forward, carry-over restored each tax … | ◐ partial | implemented (owner tests); no QA oracle. |
| FR-098 | P1 | Section 121 exclusion on primary residence sale applied as adjustment (see FR‑061). | ⏸ deferred | deferred by decision: Section 121 exclusion depends on physical-asset sale modelling, which moves to V2 with the real-estate scenarios (FR-061/062). Lead/architect decision recorded in DECISIONS/docs. |
| FR-099 | P1 (flat placeholder) / P2 (50 states) | State & local income tax: state selection with state-specific bracket/retirement-income-exemption rules; SALT … | ◐ partial | flat state placeholder implemented; no QA fixture uses a non-zero state rate. |
| FR-100 | P3 | Tax credits (child, saver's, education) with refundable/non-refundable & phase-out; AMT; estate/gift tax; … | ⬜ not started | P3. |
| FR-101 | P0 | Annual tax settlement with iterative convergence: withdrawals used to pay tax can themselves create taxable … | ✅ verified | settlement convergence verified over all 10 fixtures with project_fixed_detailed: every year settles in <= 10 passes with residual 0, except unpaid-tax-residual where residual = 1,317,000c = the unpaid tax shortfall (pension equal to living expense leaves the reserve empty); the tax reserve pays the year's tax first (employer-match $1,862,000/yr paid from the reserve, no withdrawals; remaining reserve routed through the leftover rule). |
| FR-102 | P0 | Tax reporting aggregates: annual AGI, taxable income, ordinary income, capital gains, dividends, investment … | ◐ partial | TaxYear aggregates populated and asserted for total tax (fixtures); AGI/taxable/SS-taxable fields verified at planner.us level; per-type lifetime totals not displayed. |
| FR-103 | P1 (stream) / P2 (claiming) | Social Security benefit modelling: benefit entered at claiming age or computed from earnings; early-claim … | ◐ partial | P1 stream path verified: Member.ss_amount_at_fra_cents / ss_claim_age / ss_benefit_kind -> planner.us benefit factors streamed from the claim age — retired worker 62/65/70 (2,080,000 / 3,104,000 / 1,680,000c), spousal 1,000,000c, survivor 1,716,000c in the engine; Two-member claims verified (QA 084336b): primary claim 70 -> 3,104,000 stops at the primary's life expectancy, spouse claim 65 -> 2,080,000 continues alone in the survivor year (2028 income 2,080,000; household rows to the later life expectancy). UI member fields for SS amount/claim age/benefit type exist (headless tests). P2 earning-based estimate, earnings test, WEP/GPO not started. |
| FR-104 | P2 | IRMAA (2-year lookback MAGI surcharges, bracket/tier insight), ACA premium tax credits (MAGI vs FPL, cliff), … | ◐ partial | Verified (UI 3968e1d adds the switches "Include Medicare Part B+D premiums (age 65+)" and "ACA premium tax credit (before 65)" + benchmark/family-size fields, headless test "Medicare premiums opt-in and ACA premium tax credit fields (US)"): rule oracles (2026 IRMAA Part B/D tiers single/HOH/MFJ + indexing, total Medicare premiums; ACA PTC FPL/applicable %/required contribution/credit/400% cliff/100% floor) and the engine opt-in path — include_medicare charges the standard premium 290,268c/yr or IRMAA tier 1 405,108c/yr from the year the primary turns 65 (YRow.medicare_premium_cents), include_aca_credit refunds 714,012c at $30,000 AGI, 0 above 400% FPL and 0 at 65 (TaxYear.aca_credit_cents; gross tax unchanged). UI switches + captions exist (47 headless UI tests). Not yet: multi-year IRMAA lookback beyond the 3-row case (120,000 prior-year), tier-insight display, ACA cliff planning aid. |
| FR-110 | P1 | Federal tax: indexed brackets (14 / 20.5 / 26 / 29 / 33%) with the basic personal amount as a non-refundable … | ✅ verified | QA oracles: 2026 federal brackets 14/20.5/26/29/33% with the BPA credit at 14% (BPA $16,452, phased out $181,440-$258,482); $100,000 net -> federal 1,439,273c; $150,000 -> 2,645,525c; marginal rates 20.5% / 26%. Also exercised end-to-end through the engine (ca-cpp-oas: federal 37,772c at 19,150 income, 50,582c at 20,065). |
| FR-111 | P1 | Provincial/territorial tax for all 13 jurisdictions: brackets, BPAs, Ontario surtax (20%/36% tiers), Quebec … | ✅ verified | QA oracles: all 13 provincial/territorial tables at $100,000 (AB 695,448; BC 590,228; MB 1,012,926; NB 1,030,826; NL 1,090,789; NT 609,524; NS 1,266,708; NU 453,961; ON 712,784; PE 1,176,789; SK 926,935; YT 642,547; QC 1,362,947), Ontario surtax 20%/36% tiers + health-premium tiers + partial tax reduction, BC tax reduction, Manitoba 47,000/100,000 + BPAMB, Quebec abatement. Engine wiring: the same pension plan with the province varied over all 13 gives exactly the ca.settle oracle values per province (13 distinct provincial results). Ontario plans are fixtured end-to-end (ca-* fixtures). |
| FR-112 | P1 | Capital gains inclusion at 50%, stacked on ordinary income (no separate CG brackets). | ◐ partial | planner.ca implements 50% capital-gains inclusion (ITA s.38(a)) and capital-loss offset against gains only; no QA oracle covers a non-zero gain yet (ca-savings-drawdown and ca-tfsa-order withdraw at a 1.0 basis ratio -> gain 0). |
| FR-113 | P1 | RRIF/LIRA/LIF/FHSA minimum withdrawals (see FR‑075). | ✅ verified | verified by the RRIF minimum oracles (FR-075) and the engine fixture ca-rrif-minimums (RRIF/LIRA/RRSP minimum amounts and balances exact over 2026-2028). |
| FR-114 | P1 | CPP: annual amount at 65, start age 60–70 (clamped), −0.6%/mo early, +0.7%/mo late, 100% taxable. | ✅ verified | QA oracles: max at 65 $18,091.80; claim 60 -> 1,157,875c (-36%), 62 -> 1,418,397c (-21.6%), 65 -> 1,809,180c, 70 -> 2,569,036c (+42%), clamp below 60 / above 70; 100% taxable. Engine: ca-cpp-oas pays CPP $10,000/yr at 65 alongside OAS; a CPP-only plan (no OAS, age 72) streams 1,000,000c/yr with oas_cents 0 and tax 0. Per-age start mid-horizon not in a fixture. |
| FR-115 | P1 | OAS: amount at 65, start 65–70 (+0.6%/mo deferral), +10% from 75, recovery tax (clawback) 15% of prior-year … | ✅ verified | QA oracles: max at 65 $9,150; deferral +0.6%/mo to 70 (+36%), +10% from 75 (1.36 x 1.10 = 1,368,840c), claim at 67 -> 1,046,760c; recovery tax 15% of prior-year income over $93,454 capped at OAS (0 / 150,000 / 915,000c) reported separately and added to total tax (settle case total 403,034c). Engine: ca-cpp-oas applies the 10% increase from the year the member reaches 75 (915,000 -> 1,006,500 from 2029); fixtures/ca-oas-clawback drives the year-1 clawback from TaxSettings.prior_year_income_cents ($100,000 -> 98,190c; tax 216,222c) and shows year-2 uses the settled net income (no clawback, 118,032c); TaxYear.oas_clawback_cents carries it. |
| FR-116 | P1 | Couple/splitting: "taxed as a couple" = twice the tax on half the household income; double bracket-fill … | ◐ partial | QA oracle: couple_split doubles the tax on half the household income (Ontario $200,000 -> 4,304,114c; senior couple split 150,000 -> 2,643,160c both / 2,723,056c one / 2,802,952c none); engine wiring verified: TaxSettings.income_splitting drives the even split (150,000 pension -> 2,802,952c vs 4,162,565c single); UI toggle "Taxed as a couple — even income split" (5d7c7c7, headless test "Canada even income split toggle, province chrome and CPP/OAS breakdown"). Double bracket-fill target not verified. |
| FR-117 | P1 | Tax-table indexation from the tables' own year; fixed (unindexed) thresholds exactly as law. | ◐ partial | planner.ca tables carry 2026 bases and an inflation_index scaling convention (indexed amounts x idx, nearest dollar; statutory thresholds documented per function); no QA oracle at inflation_index != 1.0 yet. |
| FR-120 | P0 | Market assumptions: nominal stock return & dividend yield, bond return & yield, cash return, inflation rate; … | ◐ partial | stock return 5% verified (single-401k-contribution-growth bounds), cash return 0 and zero inflation verified; yields/dividends and validation rules only partially exercise. |
| FR-121 | P0 (fixed) / P1 (MC + historical) | Return providers (pluggable): (a) fixed/deterministic; (b) stochastic seeded — per-asset volatilities, … | ✅ verified | (a) fixed/deterministic verified by fixtures + determinism invariant; (b) seeded stochastic verified (project_stochastic repeats per seed/trial, differs across trials, Philox raw-word vectors in engine tests); (c) historical backtest rejected visibly (no licensed dataset in this build) — as scoped. |
| FR-122 | P1 | Simulation modes: fixed returns · single stochastic · single historical · Monte Carlo stochastic · Monte … | ✅ verified | mode dispatch verified: FixedReturns -> project_fixed; StochasticReturns -> project_single / project_stochastic trial 0; MonteCarloStochastic -> project_many (25 QA/CLI checks); mismatched entry points rejected with tags; historical modes rejected (data pending). |
| FR-123 | P1 | Deterministic RNG contract: engine-independent, seeded, versioned generator; path identity independent of … | ◐ partial | Philox4x32-10 contract + raw-word vectors live in packages/engine/rng.blood / mc_tests; QA verifies the observable consequence (same seed -> byte-identical MultiSummary, different seed -> different, same (seed, trial) -> identical projection); raw-word parity re-check by QA pending. |
| FR-124 | P1 | Return scenarios (Conservative / Expected / Optimistic): shift every return by configurable spreads (default … | ✅ verified | Verified (QA aaa0039 + cli 8e90302 + ui 24e1b4b): TWO scenarios only — Pessimistic (= Conservative: every return shifted down by the spread, default 2 pts, floor -99%, yields capped at the shifted return, inflation unchanged, caller plan untouched) and Average (= Expected: the plan's own assumptions, the most optimistic case shown; no optimistic/above-plan scenario exists in engine, CLI or UI). Engine returns enum has 2 variants; scenario_label = Pessimistic / Average; project_scenario(.Expected) == project_single; Pessimistic lowers the outcome (demo plan final balance Average 813,332,930c vs Pessimistic 141,685,235c, same 55 rows). CLI: --scenario pessimistic|average (aliases conservative|expected, capitalised accepted; optimistic / unknown -> usage error exit 2 naming 'pessimistic or average'); text line 'scenario Average|Pessimistic'; CSV '# scenario: Average|Pessimistic'; help lists pessimistic | average only. UI: two tabs 'Pessimistic' | 'Average' (default Average), switching recomputes and lowers results, footer/report/Methodology say 'Scenario Pessimistic|Average' and 'return scenario: Pessimistic = returns −2 pts, Average = returns as entered', no 'Optimistic' text anywhere (headless test 'scenario switch offers exactly two choices'). Default Average keeps all 14 fixtures byte-identical. |
| FR-125 | P1 | Parallel execution: run Monte Carlo chunks in a worker pool (cores − 1), merge in a worker, progress count, … | ⏸ deferred | deferred by decision: the sequential project_many is deterministic and runs 500 simulations in ~0.8 s including process start (measured), so worker-pool parallelism and cancellation are an accepted limitation for now. |
| FR-126 | P2 | Editable volatility/correlation assumptions (the references hard-code them). | ⬜ not started | P2. |
| FR-130 | P0 | Single-run key metrics: success, retirement age, years to retirement, portfolio at retirement, final … | ◐ partial | planner.cli.metrics_of delegates to planner.engine.analyze and is verified against the hand-worked sample and pinned by all 10 fixtures (retirement age, years to retirement, portfolio at retirement, final balance, bankruptcy age, lifetime taxes/penalties/growth/contributions/withdrawals, shortfall, retirement spending); required portfolio / sustainable withdrawal not started. |
| FR-131 | P1 | Multi-run metrics: probability of success (success definition stated, denominator stated), means, chance of … | ◐ partial | MultiSummary verified: runs denominator, probability_of_success = successes/runs, chance_of_retiring/bankruptcy in [0,1], median/P10/P90 final balance, per-year P10<=P25<=P50<=P75<=P90 bands, bankruptcy-age stats, tax-residual runs, country + province (CA Alberta batch -> .Ca/Some(.Alberta); US -> .Us/None); printed by planner.cli mc (500 runs in 0.79 s incl. process start). Absolute values not hand-checked against an independent distribution oracle. |
| FR-132 | P0 (core 3–4 charts) / P1 (rest) | Charts (selectable views, time range 10/20/30/full, reference lines): net worth/portfolio over time (stacked … | ◐ partial | P0 core charts verified via headless UI tests (62 total): batch 3 (2f9d8d7) — deduction-allowance line + Bracket tops master toggle (bit 24), taxes ticks effective/marginal max, MC fan phase-share strip with legend, one-shot grow-in reveal (ui.spring, snaps under reduced motion); batch 2 (fcb877d) — charts driven by engine chart_data (portfolio lines from net_worth_by_account, taxes stacked from tax_components + marginal-rate step, Taxable income vs bracket tops with bracket_tops overlays + hover readout of ordinary taxable / marginal rate / next bracket top, per-bracket chips); Real (today's $) toggle (real_mode, caption, no dirty); drill view + recompute keep chart data. Batch 1 (6a3ec18): upgraded charts — portfolio (gradient area + account lines + glow total), income vs spending (paired gradient bars + net-savings band), taxes (stacked component bars + effective-rate line + 7 legend toggles); legend chips toggle series (series_hidden, no dirty); axis ticks; pointer Move sets the hover chart + nearest-year caption (chart_hover in packages/ui/charts.blood: frac = (x - left)/span clamped to [0,1], row = round(frac x (n-1)) -> nearest year, moves outside the plot by 3% send HoverLeave; caption switches to that row; headless test asserts Move at centre sets hover + caption and HoverLeave clears); MC fan with P10-P90 / P25-P75 gradient bands, median/mean lines, hover caption; bracket overlay data (bracket_tops, deduction_allowance) and ladders == settle verified for US Single/MFJ/HOH and 13 CA provinces; chart_data series reconcile with rows (all fixtures). Not built yet (P1 breadth): time-range selector (10/20/30/full), returns/contributions/withdrawals charts with RMD marker, phase-distribution chart, donut composition, NIIT/SS threshold reference lines. Layout: charts draw at desktop and narrow widths (the headless test: the initial and demo states draw every tab at desktop and narrow widths); reduced motion: no timers or time-based animation in the draw code (static frames; Scene.prefer(.Instant) in tests; brand mark painted statically), so nothing animates to disable. Rendering not visually verified by QA (headless has no WebGPU adapter). |
| FR-133 | P0 (single-run yearly) / P1 (rest) | Tables: single-run year-by-year tables by category (net worth, cash flow, taxes, returns, contributions, … | ◐ partial | CLI yearly table + CSV verified exactly; UI year-by-year table (now with a Roth conv column, 5d7c7c7) + MC all-simulations and band tables + the Report tab tables exist (headless UI tests), category tabs/footers not QA-verified. |
| FR-134 | P1 | Monte Carlo exploration: sort runs by final value / retirement age / bankruptcy age / mean stock return / … | ◐ partial | UI 5d9d5ac adds the All-simulations table (sort tabs, High/Low toggle, P10/P50/P90 run buttons, clickable rows) and a trial drill-down with a back breadcrumb, built on planner.core.TrialStats (trial index reproduces the path via project_stochastic(plan, seed, trial)); 28 headless UI tests pass; QA has not exercised it interactively. |
| FR-135 | P0 (headline "today's dollars") / P1 (full) | Real vs nominal: every figure produced in nominal dollars; real ("today's dollars") equivalent for headline … | ◐ partial | today's-dollars lines in the CLI report and Real + Inflation Factor CSV columns verified; UI real columns pending. |
| FR-136 | P1 | Explainability: click a key figure/headline → formula + step-by-step derivation + context; methodology tab … | ◐ partial | UI 6cbfdfb (thing3): explain_metric()/draw_explain_dialog() in packages/ui/insights.blood — clickable metric cards open a formula/derivation dialog for the 8 headline figures (key explain_dialog); Methodology "How each headline is derived" + build constants; test "explain panel derives each key figure from engine outputs"; 41 headless UI tests pass; not walked through by QA in a real window. |
| FR-137 | P0 (checklist) / P1 | Warnings & callouts: life expectancy ≤ current/retirement age; portfolio runs out early with fix suggestions; … | ◐ partial | UI (thing3): P0 "Prepare your simulation — k of 5 ready" card (node prepare, hidden at 5/5; prepare_checklist()/checklist_done() in insights.blood) covering Timeline, Filing status, Account, Income, Expenses; "Runs short" callout (node runout + 3 suggestion lines); life-expectancy/retirement warnings in Plan check (core.validate); contribution-limits warning card (node limits, from YearRow.limit_breaches) added in 5d7c7c7 — the demo plan shows it for Roth IRA 7,500 vs 7,000; 47 headless UI tests pass; interactive behaviour not QA-verified. |
| FR-138 | P1 | Results chrome: footer disclaimer; date/dollar-basis/currency/country stamps; state the active return … | ◐ partial | UI: footer stamps disclaimer, nominal dollars, country (CA shows "Canada · <Province>", 5d7c7c7), start, mode, scenario, rules id; mode note line; income/tax chart captions add Medicare premiums, ACA credits, OAS clawback; MC region label from MultiSummary country/province; explain dialog shows CA "provincial/territorial" wording. Headless UI tests pass ("results chrome stamps the run", "Monte Carlo region label follows..."); not QA-verified in a real window. |
| FR-140 | P1 (clone plan) / P2 (true compare) | Scenarios: create scenario variants of a plan (override facts like retirement date, spending, allocation, … | ◐ partial | P1 clone plan verified by headless UI tests (d89a4c1 Clone plan); named scenario variants with overrides and side-by-side compare (P2) not started. |
| FR-141 | P2 | Undo history: full-plan snapshot before each mutation (max ~10), undo with ⌘Z/Ctrl+Z, restore newest. | ⬜ not started | P2. |
| FR-142 | P2 | Onboarding: first-run tour explaining dashboard / simulator / insights / resources; demo plan shortcut; Help … | ⬜ not started | P2. |
| FR-150 | P0 | Local persistence with autosave on change, schema version + migrations, all-or-nothing multi-key writes with … | ◐ partial | UI 9dadb62 native: Save/Load to ~/bloodloss-plan.json (atomic), dirty tracking + close/quit prompt (Runner ClosePolicy.Ask/QuitPolicy.Ask: Save and close / Discard and close / Cancel, Escape cancels), temporary session ~/bloodloss-session.json auto-saved after each message (plan + dark + palette + unsaved) and restored on start — unsaved plan restored dirty with a status note, clean session restores prefs only; Save/Discard clear the draft (11 headless UI tests: dirty flag, close prompt, session round-trip). QA smoke: session file created on launch with the expected shape, a crafted unsaved session survived launch + kill -9. "Discard" writes a clean session rather than deleting the file (no unlink in std.sys.Fs). Browser: dirty flag exists, tab close cannot be intercepted, palette/theme in memory only — documented limitation. Interactive close-prompt clicks not exercised by QA. |
| FR-151 | P0 | JSON save/load: dated pretty-printed file of the whole plan + schema version + timestamp; load validates … | ◐ partial | JSON decode/encode + validation verified (CLI `validate`, 10 fixture plans, `example` roundtrip); documents over 1 MB rejected (cli test), schema_version != 1 rejected, country-incompatible account kinds rejected both ways; UI file save/load + preview pending. |
| FR-152 | P1 | CSV export of the active table view: RFC 4180, UTF‑8 BOM, CRLF, header first, raw numbers (currency to cents, … | ◐ partial | planner.cli export-csv verified by tests: UTF-8 BOM, CRLF only, RFC 4180 quoting through Blood's csv package, formula neutralisation, raw cents + 10-dp rates, real balance + inflation factor columns, metadata block after blank line, deterministic metadata; country-aware header labels (US Tax AGI / State Tax; CA Net Income / Provincial Tax, same 31 column positions); UI active-view export + file naming pending. |
| FR-153 | P1 | Print / Save-as-PDF report: cover, plan inputs, summary with charts, accumulation, retirement, taxes, … | ◐ partial | UI 0a45899: Save report moved into the ⋯ actions menu (Save report / Load plan… / Reset plan…; Reset now always confirms in the modal "Start a new plan?" with Start new plan / Cancel, Escape cancels). report_html() escapes every interpolated string (html_escape: & < > ") and the headless test asserts no <script tag, doctype, title, tables, methodology, US and CA rules ids and MC summary/bands; native Save report writes ~/bloodloss-report.html ($BLOODLOSS_REPORT override) from the same report model (code-inspected; headless test covers the status note only — no programmatic click in QA). 5th top-bar tab Report — print-friendly light view (cover with mode/rules/country/start/scenario stamps + disclaimer, Plan inputs card, headline figures, all year rows with no inner scroll, MC bands table, methodology card), self-contained printable HTML report (report_html: inline CSS, no scripts), native "Save report" writes ~/bloodloss-report.html atomically (BLOODLOSS_REPORT override), web print stylesheet in index.html. Headless UI tests pass (the Report tab renders a light print-friendly report; lays out every year row with no inner scroll; printable HTML report is self-contained); QA did not save/open the HTML or print to PDF interactively. |
| FR-154 | P3 | Sync / sharing (not local-first): accounts, multi-device sync, view-only plan sharing with spouse/advisor, … | ⬜ not started | P3. |
| FR-161 | P0 | Input editing: accordion sections with summary readouts (accounts, profile, income streams, assumptions), … | ◐ partial | formatting/parsing helpers verified (core + cli tests); UI forms with validation exist (25 headless UI tests); interactive editing not QA-verified. |
| FR-162 | P0 (responsive) / P1 (polish) | Results presentation: tabs/category selector, collapsible regions, chart tooltips, responsive (stacked single … | ◐ partial | UI 0a45899 top-bar redesign: brand lockup -> plan name field -> fixed 376pt tabs slot (Plan/Results/Methodology/Help/Report never shrink) -> badges -> actions (primary Save, ⋯ menu, ⚙ Appearance); status moved out of the top bar into a bottom-right toast (overlay, blocks_input=false); modal overlays reserve no layout and leave top-bar layout untouched (headless test "top bar stays stable: tabs keep their width with dialogs open at 900 and 1200 (brand present text)"); Plan tab switches to a single-column stack below 1080pt. 58 headless UI tests pass; responsive/table-scroll behaviour and the toast not QA-verified in a real window. |
| FR-163 | P1 | Theme: System / Light / Dark following OS live, applied before first paint and persisted; theme-color meta. | ◐ partial | UI 0a45899: Light/Dark theme + 5 palettes (Red default, Violet, Blue, Emerald, Amber) chosen from the gear-icon Appearance popover (Theme row theme_dark/theme_light with the active one primary; 5 named palette rows with swatches + ✓ on the active one, keys appearance_backdrop/pop/appearance_dialog/palettes/<0..4>, click labels "Palette Red" etc.; Escape or scrim closes; top-bar colour dots removed). Theme + palette are instant and persisted in the native session (~/bloodloss-session.json dark/palette restored on launch — QA crafted palette 2 + dark false and saw it preserved across launch + kill -9), in memory only in the browser; web shell chrome matches Red (theme-color #EF4444, page/manifest background #141012, theme_color #EF4444; fixed meta, not per-palette). Headless UI tests: "palettes: default is Red, switching recolours through the Look roles" and "the gear opens the Appearance menu; Theme and Palette choices apply through the real input path"; not visually verified; no OS-live System mode. |
| FR-164 | P1 | Accessibility: focus-trapped modals with restore, keyboard operable controls, screen-reader values for key … | ◐ partial | UI 641d465/a7a0747 (9dadb62 adds click labels on the 5 palette dots: "Palette Red" etc.): opening the explain dialog moves keyboard focus to its Close button; Tab traverses focus and the explain dialog keeps focus inside (focus trap); metric cards and section headers carry click labels ("Explain <title>", "Expand/Collapse <title>"); Escape closes explain and import dialogs; describe_switch on toggles; native title-bar insets keep the top bar clear; ACA family size 1-15 validated. 52 headless UI tests pass (two named FR-164 tests); QA did not test screen readers, contrast or reduced-motion in a real browser. |
| FR-165 | P1 | PWA / offline: installable manifest, service worker caching the app shell, network-first pages, … | ◐ partial | verified by QA smoke at a7a0747: apps/web ships manifest.webmanifest (parses: name, standalone, 192x192 + 512x512 icons), icon-192/512.png, sw.js (cache `bloodloss-shell-v2` since dcc86a9 so the fast 1.27 MB bundle replaces the cached v1 shell; precache list names index.html, manifest, icons, host/window/render/abi/editor/trap JS, ui.wgsl, surface.wasm; network-first navigations, stale-while-revalidate assets); index.html links manifest + theme-color + apple-touch-icon and registers ./sw.js; every shell file and surface.wasm returns HTTP 200; headless load clean with manifest/theme-color present in the DOM. Service-worker activation (https/localhost) and an offline reload are not verified end to end (needs a persistent browser profile). |
| FR-166 | P2 | Keyboard shortcuts (undo, leave drill-down), feedback drawer, help centre. | ⬜ not started | P2. |
| FR-167 | P0 (static) / P1 (Docker) | Deployment: static hosting (GitHub Pages / any host with base path) and/or Docker; optional self-host server … | ◐ partial | static web bundle built and served locally by QA (HTTP 200 for index.html, js/host.js, surface.wasm); no hosted deploy/Docker. |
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
10. UI interactive flows in a real window (plan editing, Save/Load dialogs, tabs, undo) and the
    rendered canvas (WebGPU): builds + headless tests + headless page load are verified; visual
    rendering needs a real GPU browser.
11. Performance (FR-184) and a behaviour-level parity report against the reference apps (FR-183).
13. Canada: 7 CA plan fixtures run the engine (ca-savings-drawdown, ca-tfsa-order,
    ca-rrif-minimums, ca-cpp-oas, ca-contribution-limits, ca-retirement, ca-oas-clawback) plus 8
    rule-oracle tests; the 13 provincial tables are wired (same plan, province varied, ==
    ca.settle oracle); CPP-only and couple even-split (income_splitting) covered. Still missing: a
    non-zero capital-gains inclusion fixture, CA indexation at inflation > 0, a mid-horizon
    CPP/OAS start age, and a full CA projection for provinces other than Ontario (only the
    first-year tax is compared per province).
14. FR-124 scenarios: engine functions, the CLI --scenario pessimistic|average flag and CSV/header stamps, and the UI two-tab switch + footer/report stamps are verified (headless UI test); not walked through interactively. FR-048: row fields verified; UI columns exist (headless tests).
15. Not yet QA-verified despite landing: FR-104/045 engine opt-in Medicare premiums + ACA credit
    (98bb41a; rule-level oracles exist), US catch-up/HSA/415(c) limit tables, UI interactive flows
    for FR-136/137/138 and the limit-exceeded warning. Earlier items (FR-029 glide, FR-079 Roth
    conversions, FR-035/103 SS stream, FR-027 limit_breaches, CA cpp/oas/province/income_splitting)
    are now covered by QA tests in c0ad8a0.
12. UI smoke (native/web build, headless UI tests): UI at 5d9d5ac, 28 headless tests pass; a
    real GPU screenshot is not possible from this environment (headless Chrome has no WebGPU
    adapter; `screencapture` cannot read the display from this process) — thing3 verified
    rendering via ui.Window(.Headless) + read_pixels. UI redesign (purple palette, macOS
    title-bar inset) not yet on main when this snapshot was taken.

## Next wave (in flight from the lead's note — QA checks queued, not yet landed on main)

When these push, QA will verify and record evidence here:

1. ✅ **Engine chart series (thing1 0b73bab) — DONE** (1 QA test over all fixtures): lengths == rows; net-worth stacks == total_balance; income/spending/tax components == row totals; contributions/growth/withdrawals/shortfall/rates/real CAGR reconciled.
2. ✅ **Bracket ladders (thing2 f602b58) — DONE** (2 QA tests): US Single/MFJ/HOH ladders equal settle at every boundary + mid-band, preferential ladder == LTCG tax, marginal_rate_at, SS thresholds, IRMAA tiers; CA federal (Alberta + Quebec abatement) and all 13 provincial ladders == settle basic tax.
3. ✅ **Chart/data-viz upgrade (thing3 6a3ec18 + batch 2 fcb877d) — DONE** (headless tests):
   chart_worth / chart_flow / chart_tax / chart_bracket draw, legend chips + ticks, chip toggles,
   hover Move sets chart + nearest year, MC fan bands + hover caption; batch 2: ChartData-driven
   account lines (up to 6, toggle bits 0..7), Real (today's $) switch on the portfolio chart
   (real_mode, caption says today's dollars, no dirty), taxes stacked from tax_components +
   effective-rate and marginal-rate step lines, Taxable-income-vs-bracket-tops chart with
   bracket_tops overlay lines and hover readout (ordinary taxable, marginal rate, next bracket
   top), per-bracket chips (bits 16..23), drill view + recompute keep chart data; batch 3
   (2f9d8d7): deduction-allowance line + "Bracket tops" master toggle (bit 24), taxes ticks show
   the effective and marginal maxima, MC fan gains a phase-share strip (Accumulation/Retirement/
   Bankrupt from YearPercentiles) with legend, and a one-shot grow-in reveal (ui.spring + canvas
   clip; pkg/ui motion snaps under reduced motion — headless tests draw with Scene.prefer(.Instant)
   and QA cannot toggle the OS setting). (Visual pixels not verifiable headlessly.)
4. ✅ **Top-bar redesign + gear-icon Appearance menu (0a45899) — DONE**: headless tests for the
   gear -> Appearance (Theme + Palette via real Activate events, Escape/scrim close), actions menu
   + Reset confirmation, and "top bar stays stable: tabs keep their width with dialogs open at 900
   and 1200".
5. ✅ **BloodLoss brand lockup (0a45899) — DONE**: brand mark canvas + wordmark nodes present
   (hidden below 960pt), covered by the top-bar stability test.
6. ✅ **Re-smoke (0ae87bf) — DONE**: native 2,697,517 B launches; wasm 2,001,040 B; all shell files
   200; headless load rc 0, error box hidden, theme-color #EF4444, 0 JS exceptions; manifest/sw
   intact; session file shape verified earlier.

## Browser perf fix (verified on 191f728 + sw v2 dcc86a9)

Reported by Moalam ("browser build runs so slow"). Root cause per thing3: the brand-mark sheen was a drifting stroke, so the window asked for frames forever (60 fps idle repainting ~3,200 canvas ops); plus full-size debug wasm (2.03 MB) and uncoalesced pointermove hover dispatch. QA re-verified with headless Chromium over CDP (Canvas 2D fallback — "Using Canvas 2D: No WebGPU adapter", the same path as Brave/Safari without WebGPU):

- **Build size:** `scripts/build-web.sh` now `--release --opt z --lto full`: `apps/web/surface.wasm` 1,273,739 B (was 2,031,819 B); deterministic rebuild (same byte size). `sw.js` cache `bloodloss-shell-v2`. Native binary unchanged 2,780,173 B.
- **Idle (measured via CDP, 3 s after load, app rendered with 60 HTML controls, #error hidden):** 0 requestAnimationFrame callbacks, 0 timers fired, TaskDuration 0.4 ms / ScriptDuration 0.0 ms (before: 240 frames / 532 ms per 2 s per thing3). After pointer activity: idle again 0 rAF, TaskDuration 0.1–0.2 ms per 1.5–2 s.
- **Hover coalescing (host.js pointermove, one dispatch per animation frame while hovering; immediate only while dragging; cleared on leave/teardown):** 300 pointermoves fired back-to-back → **4** rAF wakeups (matches thing3's 300+ sends → 4); 60 moves at ~4 ms spacing → 36 rAF (coalesced); idle after → 0 rAF.
- **Load:** time to first rendered controls 49–53 ms (DOMContentLoaded 13–16 ms; wasm 1.27 MB); `--dump-dom` rc 0, #error hidden, 0 JS exceptions, theme-color #EF4444; all 13 served files HTTP 200 (index.html, js/host.js, render.js, abi.js, window.js, editor.js, trap.js, ui.wgsl, surface.wasm, manifest.webmanifest, sw.js, icon-192/512).
- **Charts:** `apps/web/surface.blood` sets `State.animate = false` (no grow-in springs in the browser; charts appear instantly); charts sample `sample_n(n, 17)` per series (<=17 points, ~20% fewer strokes). Headless test "the UI settles to idle" (ui 68/68) passes for animate true and false (idle streak >= 20 frames after reveal; 0 non-idle frames with animate=false; brand mark paints no drifting stroke).
- **Not verifiable here:** real-GPU WebGPU frame times (headless has no adapter) and real-window interactive smoothness; the Canvas 2D fallback numbers above are the proxy. Native re-smoke: builds, launches, alive after 4 s, no stderr, session file mtime unchanged over 3 s idle.

## HiDPI text + double-boot web fix (verified on 1dc42ef, sw v3)

Root cause per thing3: the vendored `apps/web/js` had come from the HEAD Blood checkout (render.js `sizeMilli / 64`, abi.js `targetPx`, newer WGSL) while surface.wasm is built against the locked v0.0.25 ui package (`size_milli` = 1/16 pt, no targetPx) -> every text run drew at 1/4 size (half size at DPR 2); and `host.js` auto-started on import while `index.html` also called `start()` -> two boots, duplicate inputs, stale DOM controls, double step/paint per event. QA re-verified via CDP + screenshots at DPR 1 and DPR 2 (1200x800; Canvas 2D fallback):

- **Vendored JS matched to v0.0.25:** diff shows render.js `(sizeMilli / 64)` -> `(sizeMilli / 16)`, `targetPx` removed from abi.js/render.js, WGSL replaced; index.html now only `import "./js/host.js"`. Two local patches remain and are commented in code: host.js pointermove coalescing (line 872) and render.js paintRun slack clip (line 1229, `slack = 0.75 * size + 6`). (docs/development.md documents the coalescing + vendored-JS pitfall; the paintRun slack patch is documented in the code comment only.)
- **One app instance:** 1 `#surface`, 4 canvases, 45 accessible controls, 0 JS exceptions. Inputs: Plan tab 13 (`Plan name`, `Start year`, `Start month (1-12)`, `Retirement age` (strategy), `Name`, `Birth year`, `Birth month`, `Retirement age` (member), `Life expectancy`, `Salary $/yr`, `Real raise %/yr`, `Social Security at FRA $/yr` shown as `0 = none`, `Claim age (62-70)`); Results / Methodology / Help / Report 1 (`Plan name`). No duplicated controls (the only repeated labels are the top-bar `Save` vs the Leftover `Save` toggle and the two distinct `Retirement age` fields). thing3's note said 14 on Plan; measured 13 in the Minimal-plan start state.
- **Text legible at DPR 1 and DPR 2:** screenshots (2400x1600 at DPR 2, 1200x800 at DPR 1) show the same layout at half the pixels; all text (top bar, cards, captions, footer) is crisp and proportioned like native.
- **Hover at DPR 2:** Results chart hover at (800, 960) draws the vertical crosshair under the pointer (x = 800) with the marker circle and updates the caption; moving the pointer across the chart changes it: x=200 "2034 · age 43 · income $0 · expenses $0 · net $0", x=800 "2064 · age 73 · income $0 · expenses $1,183 · net −$1,183", x=1000 "2074 · age 83 · income $0 · expenses $1,514 · net −$1,514"; Plan-panel chart hover shows the crosshair + point under the pointer at DPR 2.
- **Idle + coalescing on the new wasm:** idle 2 s -> 0 rAF (TaskDuration 0.2 ms DPR 1 / 0.4 ms DPR 2); 1.2 s after hover -> 0 rAF; 300 pipelined pointermoves -> 2 rAF wakeups; 60 moves at ~4 ms -> 17 rAF; idle 1.5 s after -> 0.
- **SW + assets:** `sw.js` CACHE `bloodloss-shell-v3`; all 13 served files HTTP 200; `--dump-dom` rc 0, `#error` hidden. Native rebuilt 2,780,173 B, launches, alive after 4 s, no stderr.

## Native polish after the browser perf pass (verified on 46c4e18)

- **Brand sheen, native only:** `State.brand_sweep` starts at 1.0 (web `initial_state`, so the browser never animates it and never receives BrandTick). Native launch sets 0.0 and declares the shell timer `brand_sheen` (every 16 ms, `Msg.BrandTick`) only while `brand_sweep < 1.0`; each tick adds 0.05 -> rest at 1.0 after 20 ticks, then no timer is declared. `BrandTick` is in the `noisy` set (apply.blood:21) so it never bumps `rev` and the native host does not write the session for it. QA: cputime 0.12 s at 3 s and still 0.12 s at 8 s after launch (idle 0.0% CPU after settle); session file mtime identical at 1 s / 3 s / 8 s; headless test "brand sheen sweep is one-shot: BrandTick advances to rest at 1.0 without bumping rev" (also draws mid-sweep 0.35 and the web's 17-point sampling cleanly).
- **Chart sampling:** `State.chart_points` 31 native / 17 web (`apps/web/surface.blood` sets 17 along with animate=false); `charts.blood` uses `sample_n(n, s.chart_points)` on every series.
- **Charts polish:** the income-vs-spending net band joins consecutive samples of the same sign only (no bridging across the retirement sign flip -> no wedge); softer shortfall fill; shorter member benefit labels with "0 = none" placeholder hints (no SS/CPP/OAS row wrap).
- **Web re-check on the new wasm (1,274,471 B):** idle 3 s -> 0 rAF, 0 timers, TaskDuration 0.2 ms; 300 pipelined moves -> 4 rAF; idle after -> 0 rAF; first rendered controls 47 ms; 13 served files HTTP 200; --dump-dom rc 0, #error hidden, 0 JS exceptions. Native 2,780,173 B, launches, alive after 3 s, no stderr.

## Scenario rename + performance round (verified on 286e541 / 24e1b4b / 8e90302 / aaa0039)

- **Return scenarios (two only):** verified above under FR-124 — engine enum `{Conservative, Expected}` with labels Pessimistic / Average, CLI `--scenario pessimistic|average` (aliases conservative|expected; `optimistic` rejected exit 2), text + CSV stamps, UI two tabs (default Average), no Optimistic text in engine/CLI/UI strings; all 14 fixtures and every default projection unchanged.
- **D8 fixed (286e541):** `build_us_facts` splits primary/spouse wages; two $200k earners payroll 3,002,800c (oracle), 30M+0 = 1,623,900c, Single/HOH ignore spouse_wages. The failing QA test now passes.
- **UI snappiness (24e1b4b, headless ui 67/67, 3 new tests):**
  - `State.rev` counter: UI-only messages (Hover/HoverLeave, Explain, ToggleSection, Tab, SelectToggle, DrillTrial/Back/Percentile, TrialSort/Dir, ToggleSeries, ToggleReal, Appearance/More open-close, ResetAsk/Cancel, CancelImport, RecalcNow, RunMonteCarlo, Close/QuitRequested) do NOT bump `rev`; native writes the session file only `if s.rev != rev_before` (apps/native/main.blood:115). Edits/replacements bump rev. Hover is redraw-only (apply only sets hover_chart/hover_row).
  - Typing debounced: `Set` marks `pending_recalc` (plan.name cosmetic and rejected edits excluded); `on`/`web_on` schedule `Msg.RecalcNow` after 300 ms; RecalcNow recomputes only if pending and bumps rev only then; mode note reads '… · Return scenario: … · updating…' while pending; structural actions (tabs/switches/add/remove/templates/scenario/sim mode) recompute at once.
  - Monte Carlo on demand: selecting MC / editing an MC plan never runs the batch (`recompute` marks `mc_stale`, keeps the last summary); no run yet -> idle card "Monte Carlo hasn't been run yet" + primary button `mc_run` "Run Monte Carlo (N runs)"; after a run, edits show the warn line and `mc_controls` run button; RunMonteCarlo runs project_many with the plan's sims/seed (500 runs ~0.4 s release).
- **Engine perf (286e541):** bracket-fill secant solver in settle. QA timing on the demo plan (`planner.core.demo_us`, 55 rows, native engine as run by `blood test`): project_fixed 1.65–1.77 ms/call (200 calls 330–354 ms), chart_data 0.065 ms/call (200 calls 13 ms), project_many 500 825–833 ms (1.65 ms/sim); engine bench release numbers: project_fixed 0.35 ms (was 1.07), MC 500 0.21 s (was 0.46), chart_data 0.02 ms. CLI wall incl. ~83 ms process start (same machine, before/after): `run --json` demo min 0.101 s (baseline 0.189 s), `mc --sims 500 --seed 9521` min 0.798 s (baseline 1.239 s), `run --scenario pessimistic` 0.094 s. Hover/typing responsiveness in a native window cannot be measured headlessly; reasoned from code (no write, no recompute, no MC on hover/keystroke) plus the 300 ms debounce and the per-call costs above.
- **Re-smoke (smoke copy of main aaa0039):** native `bloodloss-native` 2,780,173 B builds, launches and is alive after 4 s (fresh Minimal plan session); wasm `apps/web/surface.wasm` 2,031,819 B; index.html, js/host.js, render.js, abi.js, window.js, editor.js, trap.js, ui.wgsl, surface.wasm, manifest.webmanifest, sw.js, icon-192/512 all HTTP 200; headless Chrome load rc 0, #error hidden, theme-color #EF4444, 0 JS exceptions.

## Re-verification checklist (for QA as things land)

- [x] D1 fixed (engine 0.2.0 monthly_slice) -> `blood test packages/qa`: 24 passed, 0 failed.
- [x] D7 decided -> `analyze.success = reached && no shortfall`; zero-return-savings-drawdown / retirement-spend-down-order pin success = true at $0 final.
- [x] convergence test un-skipped (project_fixed_detailed settlement notes) -> passes over all 10 fixtures.
- [x] D5 decided by architect: contributions_cents = total deposits to accounts (employee + employer + leftover Save, RMD reroutes included); employer-match / rmd / rmd-with-returns / single-401k fixtures already pin it, no oracle change.
- [x] smoke build `packages/ui`, `apps/native`, `apps/web` + headless UI tests (28 passed on 5d9d5ac) — done; interactive/visual walkthrough still open.
- [x] Monte Carlo: QA seeded-MC invariants + `planner.cli mc` (summary and `--json`) — done (25 QA tests, 33 CLI tests, 0 skipped).
- [x] Household wave (QA 084336b): US MFJ couple, two SS claims + survivor years, CA couple split off/on, inheritance + supportive presets, thing2 spouse_wages oracles, single-member fixtures unchanged — pass; **D8** open (engine payroll 1,858,900 != 3,002,800).
- [x] Scenario rename + perf round (QA aaa0039, cli 8e90302, engine 286e541, ui 24e1b4b): two scenarios only (Pessimistic/Average), CLI aliases + optimistic rejected, D8 fixed (payroll 3,002,800c), rev gate/debounce/MC-on-demand verified, timings recorded, re-smoke ok.
- [x] Browser perf fix (191f728 + sw v2): wasm 1,273,739 B, idle 0 rAF / 0.4 ms per 3 s (CDP), 300-move burst -> 4 rAF, charts instant + <=17 points, "the UI settles to idle" passes (ui 68/68), 13 assets 200, native unchanged; suite 407/407.
- [x] Native polish 46c4e18: one-shot brand sweep (BrandTick no rev bump, native cputime 0.12 s flat 3 s->8 s), chart_points 31/17, band sign-flip seam, short labels; suite 408/408 (ui 69), wasm 1,274,471 B, native 2,780,173 B.
- [x] HiDPI/double-boot fix 1dc42ef: DPR 1 + 2 screenshots legible, 1 surface, Plan 13 inputs / Results-Help-Report-Methodology 1 input, hover crosshair under pointer + caption changes (2034/2064/2074), idle 0 rAF, 300-move burst -> 2 rAF, sw v3, wasm 1,275,346 B, native 2,780,173 B; suite 408/408.
