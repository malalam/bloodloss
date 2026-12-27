# Design review 002 — Canada integration, couple scope and UI chrome

Date: 2026-12-27
Reviewed code snapshot: 3968e1d (Blood 0.0.25)
Scope: review requested by lead. Recommendations are design findings; implementation remains with the owning agents.

## Executive recommendation

**Must-fix/confirm before Canada M4 is called complete:** (1) dispatch early-penalty policy through the country boundary instead of relying on the US function returning 0 for CA account kinds; (2) label provincial tax and net income correctly in CLI/UI; (3) make sure MultiSummary carries country/province (recent core work added it); and (4) update the stale FilingStatus comment so it no longer says MFJ controls CA income-splitting. Explicit TaxSettings.income_splitting, CPP/OAS result fields and OAS clawback mapping are now implemented.

**Defer:** full per-spouse retirement timelines/ownership/limits and survivor or spousal-benefit optimization to V2. Keep the M4 Canadian even-split feature as a clearly labeled approximation. Keep FR-029/034/043/045 full-scope work in V2; opt-in/linear helpers that have landed are partial P2 capability. Keep FR-124 as P1/M1 unless product scope is deliberately changed.

## 1. Canada plan schema: CPP/OAS and province

### CPP/OAS inputs

The implemented Member fields (CPP amount at age 65 + start/claim age; OAS amount at age 65 + start/claim age) are the right representation for claimant-specific, formula-adjusted benefits. Do not add generic IncomeKind.CPP/OAS variants. Keep US SocialSecurity distinct. If a user needs manual CPP/OAS overrides, add an explicit override mode rather than silently bypassing the formulas. YearRow now exposes cpp_cents/oas_cents and TaxYear has oas_clawback_cents; engine maps the CA clawback result.

Engine currently calculates CPP/OAS from members[0]. That is acceptable only for the current single-primary-member M4 scope; a second claimant needs one benefit path per person. Full spouse-specific benefits are V2 under D-003.

### Province/tax unit

Core Province is now shared directly with planner.ca; the duplicate Province enum has been removed. Province remains stored on Member and the engine uses members[0]. This is acceptable for single-member M4, but before couple support either move province to the tax unit/Plan or enforce/document a shared-province assumption.

TaxSettings.income_splitting is now explicit and engine.country maps it to planner.ca.TaxFacts.couple_split. This is the correct FR-116 boundary: the UI should label “taxed as a couple (even split)” and methodology should state the best-case approximation. Do not infer it from member count. Correct the stale model comment that still says MarriedFilingJointly selects Canadian splitting.

TaxSettings.prior_year_income_cents supplies the initial OAS recovery-tax lookback; subsequent years use the prior settled CA net income. Keep the first-year fallback visible when this value is absent.

## 2. Country dispatch, results and provenance

The country-aware engine module uses direct runtime Country matching and pure country modules. It dispatches settlement, bracket-fill thresholds, contribution limits, mandatory minima and CPP/OAS. Must-fix/QA points:

- sim.take still calls planner.us.early_penalty_rate for pre-tax/Roth/HSA. CA account kinds currently yield zero through the US helper's default branch; use an explicit country helper (CA returns zero) so a future account-type change cannot inherit US law accidentally.
- TaxYear.oas_clawback_cents and YearRow CPP/OAS amounts are now populated. Keep them visible in UI/CLI and pinned by age-claim/clawback fixtures.
- Canadian provincial tax still maps through TaxOutcome.state to TaxYear.state_tax_cents. The core comment calls it sub-national, but CSV currently labels the column “State Tax.” Use a country-aware “Provincial tax” label or a clearly generic regional-tax output. Likewise, TaxYear.agi_cents is Canadian net income (T1 line 236); label it “Net income,” not US AGI.
- RunContext now includes Province, and current MultiSummary includes country/province. Preserve that context in JSON/CSV outputs and UI captions.
- Verify table data/credits and CPP/OAS/age-65 calculations against authoritative CRA sources; the current QA snapshot is green, but an implementation pass does not replace source/year review.

## 3. D-003 couple scope

DECISIONS.md records the recommended first-public-scope boundary:

- Household/member shape exists from day one; M0 UI/projection remains one US member. Validation/UI must reject or prominently warn on an extra unmodeled member.
- M1 may support a basic US MFJ tax-unit estimate on combined household income streams and pooled accounts on the primary timeline, if the product keeps the “single/joint” promise. Label it a joint-filing estimate, not full couple retirement planning.
- Full two-member timelines, spouse-owned salary/contributions, per-person shared limits, different retirements, spousal/survivor benefits and claiming optimization remain V2.
- Canadian even-split is a separate explicit M4 approximation, not US MFJ or full joint filing.

The engine still primarily simulates members[0] and owner indexes are not interpreted consistently. Do not market the members vector/MFJ enum as full couple support. Sync FR-003/FR-004/M1/UC-10 to the aggregate-MFJ boundary; full spouse-specific M1 behavior is a scope expansion requiring fixtures.

## 4. P1-to-V2 triage (D-010)

| Requirement | Existing priority | Recommendation |
|---|---:|---|
| FR-029 glide path | P2 | Full tax-aware rebalancing, taxable gain realization and drift control remain V2. A linear bond-allocation interpolation/toggle exists as a partial early implementation, not an M1 acceptance gate. |
| FR-034 advanced pension/annuity tax treatments | P2 | Defer survivor fractions, annuity exclusion ratio and Simplified Method to V2. A plain pension stream, if in scope, is FR-031—not the advanced FR-034 planner. |
| FR-043 detailed budgeting/categories | P2 | Defer to V2. |
| FR-045 healthcare costs | P2 | Full healthcare (LTC and comprehensive Medicare/IRMAA/ACA planning) remains V2. Opt-in Medicare/IRMAA and ACA-credit helpers have landed as partial P2 capability; do not claim the full FR-045 planner. |
| FR-124 return scenarios | P1 | Keep in M1. Conservative/Expected/Optimistic shifts are implemented and have UI controls; retain the selected scenario/spread in result and export metadata per FR-124. Reclassify only by an explicit owner update to §4/use cases. |

## 5. Top-bar inset and palette-token review

The shared planner.ui draw/update architecture is correct. The UI uses a centralized violet Pal in planner.ui.look; native sets inset_top=36pt/inset_left=78pt on macOS, web uses zero.

- Keep OS traffic lights in native chrome; do not draw fake controls in shared planner.ui. ui.app.run owns the standard title bar. Verify whether client content already starts below it: if so, a further 36pt top pad double-reserves space; if content is under the titlebar, reserve the measured host inset.
- Prefer a typed logical ChromeInsets value (points, top/leading/bottom/trailing) over separate State floats before adding other platforms/safe areas. The host supplies insets; shared draw consumes them once. For mobile web, pass CSS safe-area insets in the same logical units; desktop web can remain zero.
- Keep semantic palette tokens centralized: background/surface/text/muted/purple accent/focus/status/chart series. Purple is not a success/warn/danger color. The new custom controls should use the same palette; check dark/light contrast and chart distinction.
- Headless rectangle tests validate inset math but not native titlebar placement. Verify a real macOS screenshot and real-GPU browser screenshot before freezing 36/78; retain the shared draw tree and headless tests.

## 6. Must-fix vs defer

**Must-fix/confirm before M4 complete:** country-aware provincial-tax and net-income labels; explicit CA early-penalty dispatch; validate/report primary-member province scope; preserve country/province/rules provenance in all outputs; correct the stale FilingStatus comment; and verify the actual native titlebar inset visually.

**Defer to V2:** full multi-member couple projection, per-member retirement/limits/benefit ownership, survivor/spousal optimization, full FR-029/034/043/045, adjustable covariance and worker progress/cancel. Keep FR-124 P1/M1. Historical backtest is separately blocked on licensed monthly data (D-007).

## Verification

On snapshot 3968e1d, blood check and blood test pass (323/323, no failures or skips). Re-run after later engine/UI changes; the earlier 6f26 CA-only stale test failure is no longer present.
