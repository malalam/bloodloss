# Design review 002 — Canada integration, couple scope and UI chrome

Date: 2026-12-27
Reviewed code snapshot: 6f26f86 (Canada M4 engine integration; pre-follow-up QA correction)
Scope: review requested by lead. Recommendations are design findings; implementation remains with the owning agents.

## Executive recommendation

**Must-fix before Canada M4 is called complete:** (1) use a dedicated Canada even-split setting, not US MarriedFilingJointly; (2) map Canadian provincial tax and OAS recovery into distinct result fields; (3) include country/province/rules provenance in single and multi-run outputs; (4) dispatch early-penalty policy through the country boundary; and (5) update the stale UI test that still expects Canada to be blocked. Member-level CPP/OAS amount-at-65 and claim-age fields are the right schema direction; do not add generic IncomeKind.CPP/OAS variants.

**Defer:** full per-spouse retirement timelines/ownership/limits and survivor or spousal-benefit optimization to V2. Keep the M4 Canadian even-split feature as a clearly labeled approximation. Keep FR-029/034/043/045 in V2; retain FR-124 as P1/M1 unless product scope is deliberately changed.

## 1. Canada plan schema: CPP/OAS and province

### CPP/OAS inputs

The implemented Member fields (CPP amount at age 65 + start/claim age; OAS amount at age 65 + start/claim age) are a better fit than new generic IncomeKind.CPP/OAS variants. CPP/OAS are jurisdiction-calculated benefits with claim-age adjustments and an OAS age-75 uplift, not ordinary flat income streams. Benefits are claimant-specific, so Member is the right owner. Keep US SocialSecurity distinct. If a user needs manual CPP/OAS overrides, add an explicit override mode rather than silently bypassing the benefit formulas.

Engine currently generates CPP/OAS only for members[0]. That is acceptable only for the current single-primary-member integration; a two-member Canadian plan needs one benefit path per claimant. Keep that out of the M4 “even-split” approximation unless the UI/result contract and tests explicitly support it.

### Province / tax unit

Core currently stores a Province enum on each Member and engine.country maps it to planner.ca.Province using members[0]. This is workable for single-member M4, but tax residence belongs to the tax unit; either move it to TaxSettings/Plan or enforce/document that the current Canada workflow has one primary tax residence. The duplicate core and CA Province enums need exhaustive mapping tests and should eventually be consolidated.

planner.ca.TaxFacts has couple_split, but engine.country sets it from Plan.tax.filing_status == MarriedFilingJointly. This is a **must-fix** semantic leak: MFJ is a US filing-status label; FR-116's Canadian “taxed as a couple” is a best-case even-income-split approximation. Add a dedicated Canada income-splitting field (default false), validate/show it only for CA, and label the approximation. Never infer this from member count or reuse the US label.

For OAS recovery, TaxSettings.prior_year_income_cents now supplies the initial prior-year amount, and later years use the prior settled CA net income. Keep the first-year fallback visible when this value is absent.

## 2. Country dispatch, result contract and provenance

The country-aware engine module is the right architecture: direct exhaustive Country matching in the loop, pure country-specific facts/results, no tax service/layer object. It now dispatches tax settlement, bracket-fill thresholds, contributions, mandatory minima and CPP/OAS benefits. Remaining checks:

- sim.take still calls planner.us.early_penalty_rate for pre-tax/Roth/HSA. CA account kinds happen to produce zero by default, but this depends on an unrelated US function's default branch. Dispatch explicitly through a country helper (CA returns zero) and test no CA penalties.
- Core TaxYear already has oas_clawback_cents, but engine.country.TaxOutcome does not carry/map planner.ca.TaxResult.oas_clawback_cents. OAS recovery is therefore lost from the annual output even though it may be included in total tax. Add the field to the normalized outcome and map it.
- Canadian provincial tax currently maps through TaxOutcome.state to TaxYear.state_tax_cents. The core comment calls this “sub-national,” but the field, CLI and likely some UI labels say state. Add a distinct provincial_tax_cents or a tagged jurisdiction breakdown; do not report an Ontario tax as a US state tax.
- TaxYear.agi_cents is filled with Canadian net income (T1 line 236); label it as “Net income” for Canada or give the country-specific tax details a typed union. CPP/OAS benefit amounts should be separately reportable for FR-102/FR-115, not just buried in income_cents.
- RunContext/MultiSummary need country and region/province alongside rules_id/tax year. `ca-2026.v1` identifies the module/year but not the selected province. MultiSummary in planner.core is the right value-only JSON contract; keep engine types out of it while carrying enough provenance to label/export a Canadian fan/chart.
- `planner.ca` rules are based on 2026 published tables and have province fixtures; check any per-province assumptions/citations before generalizing “all provinces supported.”

## 3. Couple scope (D-003 recommendation)

DECISIONS.md records the proposed resolution:

- Schema has a household/member collection from day one; M0 UI/projection remains one US member.
- If M1 keeps the “single/joint” promise, support only a documented household-aggregate MFJ tax unit over combined income streams on one primary timeline. That is not a full couple projection.
- Full two-member timelines, spouse-owned salary/contributions, per-person shared limits, different retirements, spousal/survivor benefits and claiming optimization remain V2.
- The Canadian even-split tax mode is a separate explicit M4 approximation and is not true joint filing.

The current engine primarily simulates members[0] and owner indexes are not interpreted consistently. Do not market the `members` vector or MFJ enum as full couple support. The M1 aggregate-MFJ recommendation needs Moalam's confirmation because the existing M1 narrative says “single/joint”; update FR-004/M1/UC-10 to match.

## 4. P1-to-V2 triage (D-010)

| Requirement | Existing priority | Recommendation |
|---|---:|---|
| FR-029 glide path | P2 | Defer to V2. |
| FR-034 advanced pension/annuity tax treatments (survivor fractions, annuity exclusion ratio, Simplified Method) | P2 | Defer to V2. A plain pension stream, if in scope, is FR-031—not the advanced FR-034 planner. |
| FR-043 detailed budgeting/categories | P2 | Defer to V2. |
| FR-045 Medicare/IRMAA/ACA/LTC healthcare costs | P2 | Defer to V2; do not imply those costs are modeled in the MVP. |
| FR-124 Conservative/Expected/Optimistic return shifts | P1 | Keep in M1: it is a deterministic view-only spread adjustment with a -99% floor and is listed in M1 §4. If capacity forces it to V2, reclassify FR-124 and update use cases/milestones explicitly. |

## 5. Top-bar inset and palette-token review

The latest UI implementation keeps a shared planner.ui draw/update path and has a centralized violet Pal in planner.ui.look. It is directionally sound. The native host sets inset_top=36pt and inset_left=78pt on macOS; web sets zero; the shared top bar applies the values.

- Keep OS traffic lights in native chrome; do not draw fake traffic-light controls in shared planner.ui. ui.app.run owns the standard title bar. Verify whether the client content already starts below it: if so, a further 36pt top pad double-reserves space; if content is under the titlebar, reserve the measured host inset.
- Prefer a typed logical ChromeInsets value (points, top/leading/bottom/trailing) over separate State floats before adding other platforms/safe areas. The host supplies insets; shared draw consumes them once. For mobile web, pass CSS safe-area insets in the same logical units; desktop web can remain zero.
- Keep semantic palette tokens centralized: background/surface/text/muted/purple accent/focus/status/chart series. Purple is not a success/warn/danger color. Verify ui.kit tabs/buttons use the same accent instead of default kit colors; check dark/light contrast, focus and chart distinction.
- Headless rectangle tests validate inset math but not native titlebar placement. Verify a real macOS screenshot and real-GPU browser screenshot before freezing 36/78; retain the shared draw tree and headless tests.

## 6. Must-fix vs defer

**Must-fix before calling M4 complete:** separate CA income splitting from MFJ; populate OAS clawback and CPP/OAS result fields; provide a distinct provincial-tax breakdown and country/region provenance; explicitly dispatch penalty rules; run CA fixture/oracle tests across the claimed province/account/benefit scope; fix the stale UI test expecting CA to be blocked.

**Defer to V2:** full multi-member couple projection, per-member retirement/limits/benefit ownership, survivor/spousal optimization, FR-029/034/043/045; adjustable covariance/volatility and worker progress/cancel. Keep FR-124 in M1/P1. Historical backtest is separately blocked on licensed monthly data (D-007).

**Current test status at the reviewed M4 commit:** blood check passes; blood test has one stale UI failure (expects CA blocked) on the 6f26f86 snapshot. Re-run after the owner updates the UI test and Canada tax-result mapping.
