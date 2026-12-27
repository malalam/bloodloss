# Design review 002 — Canada integration, couple scope and UI chrome

Date: 2026-12-27
Reviewed code snapshot: 6f26f86 (Canada M4 engine integration; pre-follow-up QA fix)
Scope: review requested by lead. Recommendations are design findings; implementation remains with the owning agents.

## Executive recommendation

**Must-fix before calling the Canada M4 slice complete:** (1) make Canada income-splitting an explicit CA setting, not a reuse of US MarriedFilingJointly; (2) preserve provincial tax and OAS clawback as distinct result values; (3) add country/province to run provenance; (4) route every country-specific penalty/minimum/benefit through explicit dispatch; (5) add CA-specific fixtures and correct the stale UI test that still expects Canada to be blocked. Member-level CPP/OAS amount-at-65 and claim-age fields are the right model choice; do not add generic IncomeKind.CPP/OAS variants.

**Defer:** full per-spouse retirement timelines/ownership/limits and survivor or spousal-benefit optimization to V2. Keep the M4 Canadian even-split feature as a clearly labeled approximation. Keep FR-029/034/043/045 in V2; retain FR-124 as P1/M1 unless product scope is deliberately changed.

## 1. Canada plan schema: CPP/OAS and province

### CPP/OAS: Member-owned benefit settings are the right choice

The current Member fields (CPP amount at age 65 + start age; OAS amount at age 65 + start age) line up with planner.ca.cpp_benefit_cents and oas_benefit_cents: each entitlement and claim age belongs to the individual, and OAS can change again at age 75. Do not overload IncomeKind.SocialSecurity, and do not add generic CPP/OAS IncomeKind variants just to feed TaxFacts. A generated benefit is not a flat ordinary-income stream. If manual CPP/OAS overrides are needed, model that as an explicit override mode and preserve the CPP/OAS tax character.

Must retain separate cash-flow/reporting identity for CPP vs OAS. TaxFacts has separate cpp_cents/oas_cents, but YearRow currently exposes only income_cents, and TaxYear does not expose the benefit amounts. Add country-aware income breakdowns (or explicit cpp_benefit_cents/oas_benefit_cents) so FR-102/FR-133 reports can explain the source.

The current engine calculates benefits from members[0]. This is acceptable only for the current single-primary-member CA workflow; add a second claimant only with per-member timeline/basis/benefit accounting. That is part of the D-003 couple boundary, not a hidden M4 feature.

### Province/tax unit

Core now serializes a Province enum on Member, and engine.country maps it to planner.ca.Province using members[0]. That is workable for the single-member M4 workflow, but province is fundamentally tax-residence context. Before couple support, either move it to the tax unit/Plan or enforce/document that the even-split approximation uses one shared province. Avoid silently using member 0 if member provinces differ. The duplicate core and CA Province enums also need exhaustive mapping tests; longer term, one canonical wire enum avoids drift.

`planner.ca.TaxFacts.couple_split` is currently set from `Plan.tax.filing_status == MarriedFilingJointly`. This is a **must-fix** semantic leak: MFJ is a US filing-status label, while FR-116's Canadian “taxed as a couple” is a documented even-income-split best-case approximation. Add an explicit Canadian option (for example TaxSettings.canada_income_splitting: bool, default false), validate it only for CA, and label the approximation in the UI/methodology. Never infer it from members.len or the US MFJ enum.

OAS recovery requires prior-year net income. TaxSettings.prior_year_income_cents now supplies the first projected year's value; subsequent years should use the previous settled CA net-income result. Keep the first-year fallback explicit and in the result warnings/methodology when the user has not supplied history.

## 2. Engine dispatch, tax result and provenance

The current planner.engine.country layer is the right architecture: direct exhaustive Country matching in the engine, pure country-specific facts/results, no tax service/layer object. It dispatches tax settlement, bracket-fill threshold, contributions, mandatory minima and CPP/OAS. Complete the dispatch audit:

- sim.take still calls planner.us.early_penalty_rate directly. Canadian account kinds currently fall through to zero, but this is accidental reliance on the US default; route early penalty through an explicit country helper (CA returns zero) and test no CA penalties.
- Keep US RMD/age 73/75 and CA RRSP/RRIF/LIRA/LIF minimum rules isolated. Test conversion/minimum boundary ages and that each CA account type is treated correctly.
- TaxOutcome maps planner.ca.provincial_tax_cents to its generic state field; the common TaxYear emits state_tax_cents. The current comment says “sub-national,” but the field/CLI/UI label remains US-state-shaped. Add a dedicated provincial_tax_cents or a tagged jurisdiction breakdown. Do not make a Canadian province appear as a US state.
- TaxYear has an oas_clawback_cents field, but country mapping does not populate it from planner.ca.TaxResult.oas_clawback_cents. This is a release blocker for FR-115: preserve OAS recovery separately from federal/provincial tax and total tax. Preserve CPP/OAS benefit amounts as well.
- In Canada, country.country TaxOutcome.agi is populated with CA net income (T1 line 236); user-facing tables should label this “Net income,” not “AGI.” If a common field remains, provide a country-specific display label/detail type.
- RunContext/MultiSummary should carry country, region/province and tax-table year/rules ID. MultiSummary is correctly located in planner.core as a value-only wire DTO; it should not depend on engine types, but it must preserve the jurisdiction context used to produce its paths.

The current Canadian settlement/withdrawal order and tax tables are a strong base. Do not claim M4 complete until the result mapping, explicit income-split setting, and dispatch audit above are covered by independent CRA-source fixtures.

## 3. D-003 couple scope recommendation

Record the following boundary:

- **Schema:** household/member collection and ownership fields exist from day one.
- **M0 UI/projection:** single-member US only.
- **M1:** if the product keeps the “single/joint” promise, support at most a documented household-aggregate MFJ tax unit over combined income streams on the primary timeline. This is not a full couple projection; spouse-specific retirement dates, account ownership/contribution limits, separate benefit claims, and survivors are not supported.
- **V2:** full two-member lifecycle/ownership/limits, Social Security spousal/survivor planning, and couple optimization.
- **M4 Canada:** even-split couple tax is a separate explicit approximation; it does not imply full Canadian couple or survivor support.

The current engine and schema have member owner indexes but primarily simulate members[0]. Do not label the product “couple planner” until the documented M1 aggregate behavior exists and has tests. Update FR-004/M1/UC-10 to match whichever scope Moalam confirms.

## 4. P1 triage: do not silently demote FR-124

The existing priorities and delivery slices support this split:

| Requirement | Priority in docs/features.md | Recommendation |
|---|---:|---|
| FR-029 glide path | P2 | Defer to V2; do not add to M1. |
| FR-034 advanced pensions/annuities (survivor fractions, exclusion ratios, Simplified Method) | P2 | Defer to V2. Plain pension stream tax treatment is separate FR-031 scope. |
| FR-043 detailed budgeting/categories | P2 | Defer to V2. |
| FR-045 healthcare/Medicare/IRMAA/ACA/LTC | P2 | Defer to V2; avoid claiming these costs are modeled in the MVP. |
| FR-124 Conservative/Expected/Optimistic return shifts | P1 | Keep in M1: it is a deterministic view-only spread adjustment with a -99% floor and is already listed in M1 §4. If capacity forces deferral, reclassify FR-124 to P2 and update use cases/milestones explicitly. |

## 5. Top-bar inset and palette-token review

The shared planner.ui architecture is the right choice: one draw/update path is reused by apps/native and apps/web. The current redesign uses a centralized Pal in planner.ui.look, a purple accent and semantic status/chart colors, plus inset_top/inset_left in State. Native sets 36pt/78pt on macOS; web leaves them at zero.

- Keep native traffic lights in the OS title bar; do not draw fake traffic-light controls in shared planner.ui. ui.app.run already owns window chrome. Verify whether the standard client area begins below the titlebar; if so, a 36pt top inset could double-reserve space. A host-provided inset is appropriate only if content actually extends under titlebar chrome.
- Treat inset values as logical UI points and group top/leading/bottom/trailing into a typed ChromeInsets value before the design expands. The shared draw consumes the inset; platform wrappers supply it. Do not fork native and web screen trees.
- Keep all roles semantic and centralized (background/surface/text/muted/accent/focus/success/warn/danger/series). Check components that still take ui.tokens.Theme (tabs/buttons) so they do not fall back to a different accent than Pal. Purple is not a status color.
- Must verify contrast/focus/readability in dark and light, chart-series distinction, responsive widths and reduced motion. Headless geometry tests validate layout math; native titlebar placement needs a real macOS screenshot, and web rendering needs a real-GPU browser screenshot (headless Chrome has no WebGPU adapter).

## Current verification and scope blockers

On the current 6f26f86 M4 integration snapshot, blood check passes; blood test is 236/237 because a planner.ui test still asserts that CA plans are blocked. That test must be updated for the new engine path and replaced with a supported-CA render/validation check before calling M4 green. Browser persistence is native-only in current M0; docs/features-status explicitly marks FR-150 partial. The remaining M4 blockers are the tax-result/couple-setting/early-penalty dispatch issues above, not the general package layout.
