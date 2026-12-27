# Design review 002 — Canada integration, couple scope and UI chrome

Date: 2026-12-27
Reviewed code snapshot: 3968e1d, with latest QA/docs sync dba606a (Blood 0.0.25)
Scope: review requested by lead. Recommendations are design findings; implementation remains with the owning agents.

## Executive recommendation

**Must-fix/confirm before Canada M4 is called complete:** (1) update the stale core FilingStatus comment that says MFJ selects Canada splitting; engine now uses the explicit income_splitting field; (2) keep provincial tax/net-income labels country-aware through CLI, UI and reports; (3) validate/account for the primary-member-only province/benefit limitation; and (4) complete independent QA for every province/table rule before saying all 13 jurisdictions are verified. Early-penalty country dispatch, CPP/OAS result fields, OAS clawback mapping, and MultiSummary country/province context are now implemented.

**Defer:** full per-spouse retirement timelines/ownership/limits and survivor or spousal-benefit optimization to V2. Keep the M4 Canadian even-split feature as a clearly labeled approximation. Keep FR-029/034/043/045 full-scope work in V2; narrow helpers already landed are partial P2 capability. Keep FR-124 as P1/M1 unless product scope is deliberately changed.

## 1. Canada plan schema: CPP/OAS and province

### CPP/OAS inputs

The implemented Member fields (CPP amount at age 65 + start/claim age; OAS amount at age 65 + start/claim age) are the right representation for claimant-specific, formula-adjusted benefits. Do not add generic IncomeKind.CPP/OAS variants. Keep US SocialSecurity distinct. If a user needs manual CPP/OAS overrides, add an explicit override mode. YearRow now exposes cpp_cents/oas_cents; TaxYear has oas_clawback_cents and engine maps the CA clawback result.

Engine currently calculates benefits from members[0]. That is acceptable only for a single-primary-member M4 plan; a second claimant needs their own benefit timing and tax facts. Full two-person benefit support belongs with the D-003 couple V2 scope.

### Province/tax unit

Core Province is now shared directly with planner.ca (the duplicate enum is gone). Province remains on Member and the engine uses members[0]. This is acceptable for the current single-member M4 workflow; before couple support either move province to the tax unit/Plan or enforce/document a shared-province assumption. RunContext and MultiSummary now carry country/province/rules provenance.

TaxSettings.income_splitting is wired to planner.ca.TaxFacts.couple_split. The UI label should remain “taxed as a couple (even split)” and the methodology should state it is a best-case approximation. Do not infer this option from member count. One stale model comment still says FilingStatus.MarriedFilingJointly selects Canadian splitting; update the comment to match the explicit setting.

TaxSettings.prior_year_income_cents supplies the initial OAS recovery-tax lookback; subsequent years use the prior settled CA net income. Keep the first-year fallback visible when this value is absent.

## 2. Country dispatch, results and provenance

The country-aware engine module uses direct runtime Country matching and pure country modules. It dispatches settlement, low-bracket thresholds, contribution limits, mandatory minima, early penalties and CPP/OAS.

- CA early-withdrawal penalties are explicitly routed to planner.ca.early_penalty_rate (0); this is preferable to relying on a US default branch.
- CA provincial tax maps to the shared sub-national field, and the CLI now emits a country-aware “Provincial Tax” column; CA net income is labeled “Net Income.” Keep these mappings/labels in tests and maintain a generic/subnational core comment rather than calling a province a state.
- MultiSummary and RunContext include country/province and rules context. Keep that metadata on exported reports and every simulation summary.
- OAS clawback and CPP/OAS annual amounts are separately represented. QA has ON/AB/QC fixtures, but the other province/territory tables need independent oracle coverage and source confirmation before claiming all 13 are verified. Manitoba/source-note thresholds and any table TODOs need authoritative resolution.
- The current `FilingStatus` model comment still implies MFJ activates Canada income-splitting, although the engine uses the explicit Canada flag. Fix that schema comment; keep the actual UI control named separately.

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
| FR-029 glide path | P2 | Full tax-aware rebalancing, taxable gain realization and drift control remain V2. Linear bond-allocation interpolation/toggle exists as a partial early implementation, not an M1 acceptance gate. |
| FR-034 advanced pension/annuity tax treatments | P2 | Defer survivor fractions, annuity exclusion ratio and Simplified Method to V2. A plain pension stream, if in scope, is FR-031—not the advanced FR-034 planner. |
| FR-043 detailed budgeting/categories | P2 | Defer to V2. |
| FR-045 healthcare costs | P2 | Full healthcare (LTC and comprehensive Medicare/IRMAA/ACA planning) remains V2. Opt-in Medicare/IRMAA and ACA-credit helpers have landed as partial P2 capability; do not claim the full FR-045 planner. |
| FR-124 return scenarios | P1 | Keep in M1. Conservative/Expected/Optimistic shifts and UI controls are implemented; selected scenario/spread still needs to be stamped into RunContext/CSV metadata per FR-124. Reclassify only by an explicit owner update to §4/use cases. |

## 5. Top-bar inset and palette-token review

The shared planner.ui draw/update architecture is correct. The UI uses a centralized violet Pal in planner.ui.look; native sets inset_top=36pt/inset_left=78pt on macOS, web uses zero.

- Keep OS traffic lights in native chrome; do not draw fake controls in shared planner.ui. ui.app.run owns the standard title bar. Verify whether client content already starts below it: if so, a further 36pt top pad double-reserves space; if content is under the titlebar, reserve the measured host inset.
- Prefer a typed logical ChromeInsets value (points, top/leading/bottom/trailing) over separate State floats before adding other platforms/safe areas. The host supplies insets; shared draw consumes them once. For mobile web, pass CSS safe-area insets in the same logical units; desktop web can remain zero.
- Keep semantic palette tokens centralized: background/surface/text/muted/purple accent/focus/status/chart series. Purple is not a success/warn/danger color. The new custom controls should use the same palette; check dark/light contrast and chart distinction.
- Headless rectangle tests validate inset math but not native titlebar placement. Verify a real macOS screenshot and real-GPU browser screenshot before freezing 36/78; retain the shared draw tree and headless tests.

## 6. Must-fix vs defer

**Must-fix/confirm before M4 complete:** update the stale FilingStatus comment; validate the primary-member province/benefit scope; retain country-aware regional-tax/net-income labels and rules provenance; verify province tables against authoritative CRA sources; and visually verify the native topbar/titlebar inset.

**Defer to V2:** full multi-member couple projection, per-member retirement/limits/benefit ownership, survivor/spousal optimization, full FR-029/034/043/045, adjustable covariance and worker progress/cancel. Keep FR-124 P1/M1 and stamp its scenario in exports. Historical backtest is separately blocked on licensed monthly data (D-007).

## Verification

On snapshot dba606a, the docs/QA status reports 349 passed, 0 failed, 0 skipped. The last direct architect run on 3fe90f5 was also fully green (344/344). Re-run after later engine/UI changes; the earlier 6f26 CA-only stale test failure is no longer present.
