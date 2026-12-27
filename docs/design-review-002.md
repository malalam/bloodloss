# Design review 002 — Canada integration, couple scope and UI chrome

Date: 2026-12-27
Reviewed code snapshot: 015dbdb (M4 Canada dispatch + US/CA age credits + return scenarios)
Scope: review requested by lead. Recommendations are design findings; implementation remains with the owning agents.

## Executive recommendation

**Must-fix before Canada M4 is called complete:** (1) wire TaxSettings.income_splitting into planner.ca.TaxFacts.couple_split instead of inferring it from US MarriedFilingJointly; (2) give provincial tax a clearly named result/UI representation and confirm OAS recovery is preserved; (3) include country/province/rules provenance in single and multi-run results; (4) dispatch early-penalty policy through the country boundary; and (5) get CA/age-credit/tax-reserve QA fixtures green against independent CRA/IRS arithmetic. Member-level CPP/OAS amount-at-65 and claim-age fields are the right schema direction; do not add generic IncomeKind.CPP/OAS variants.

**Defer:** full per-spouse retirement timelines/ownership/limits and survivor or spousal-benefit optimization to V2. Keep the M4 Canadian even-split feature as a clearly labeled approximation. Keep FR-029/034/043/045 in V2; retain FR-124 as P1/M1 unless product scope is deliberately changed.

## 1. Canada plan schema: CPP/OAS and province

### CPP/OAS inputs

The implemented Member fields (CPP amount at age 65 + start/claim age; OAS amount at age 65 + start/claim age) are a better fit than new generic IncomeKind.CPP/OAS variants. CPP/OAS are jurisdiction-calculated benefits with claim-age adjustments and an OAS age-75 uplift, not ordinary flat income streams. Benefits are claimant-specific, so Member is the right owner. Keep US SocialSecurity distinct. If a user needs manual CPP/OAS overrides, add an explicit override mode rather than silently bypassing the benefit formulas.

Engine currently generates CPP/OAS only for members[0]. That is acceptable only for the current single-primary-member integration; a two-member Canadian plan needs one benefit path per claimant. Keep that out of the M4 “even-split” approximation unless the UI/result contract and tests explicitly support it.

### Province/tax unit

Core stores a Province enum on Member, and engine.country maps it to planner.ca.Province using members[0]. This is workable for a single-member M4 plan. For a household tax unit, province is normally tax-residence context; either move it to TaxSettings/Plan or enforce/document that the current Canada workflow uses one primary-member province. The duplicate core and CA Province enums need exhaustive mapping tests and can be consolidated later.

TaxSettings now has an explicit income_splitting flag, but engine.country.build_ca_facts still derives couple_split from FilingStatus.MarriedFilingJointly. This is a **must-fix** semantic leak: MFJ is a US filing-status label; FR-116's Canadian “taxed as a couple” is a best-case even-income-split approximation. Wire the dedicated flag, validate/show it only for CA, and label the approximation. Never infer it from member count or reuse the US label.

OAS recovery uses prior-year net income after the first simulated year. TaxSettings.prior_year_income_cents supplies the initial prior-year value and the engine carries later values; disclose the fallback if the user lacks prior-year data.

## 2. Country dispatch, result contract and provenance

The country-aware engine module is the right architecture: direct exhaustive Country matching in the loop, pure country-specific facts/results, no tax service/layer object. It dispatches settlement, low-bracket tests, contribution limits, mandatory minima and CPP/OAS. Remaining checks:

- sim.take still calls planner.us.early_penalty_rate for pre-tax/Roth/HSA. CA account kinds happen to produce zero by default, but that relies on an unrelated US function's default branch. Dispatch explicitly through a country helper (CA returns zero) and test no CA penalties.
- TaxYear now has oas_clawback_cents and YearRow has cpp_cents/oas_cents. Verify engine.country carries planner.ca.TaxResult.oas_clawback_cents into TaxYear and keep the CPP/OAS year amounts populated; these are required FR-102/FR-115 outputs.
- Provincial tax currently flows through TaxOutcome.state to TaxYear.state_tax_cents. Core describes this as “sub-national,” but the field, CLI and UI label may still say “state.” Use a province-aware label or a clearly named regional/provincial tax value so an Ontario tax cannot be mistaken for US state tax.
- TaxYear.agi_cents is filled with Canadian net income (T1 line 236); label it “Net income” for Canada or supply a country-specific detail view rather than calling it US AGI.
- RunContext now stores the selected Province, but MultiSummary should carry province/country as well as rules_id/tax year. A CA results export or MC fan cannot depend on the current form still being open to know which province was taxed.
- Province-specific table assumptions/citations need QA for every province before generalizing “all provinces supported.” Manitoba and other rules with an explicit TODO/alternate source need verification, not only a compile/test pass.

## 3. D-003 couple scope

DECISIONS.md records the recommended first-public-scope boundary:

- Schema has a household/member collection from day one; M0 UI/projection remains one US member. Validation/UI must reject or prominently warn on an extra unmodeled member.
- M1 may support a basic US MFJ tax-unit estimate on combined household income streams and pooled accounts on the primary timeline, if the product keeps the “single/joint” promise. Label it a joint-filing estimate, not full couple retirement planning.
- Full two-member timelines, spouse-owned salary/contributions, per-person shared limits, different retirements, spousal/survivor benefits and claiming optimization remain V2.
- The Canadian even-split tax mode is a separate explicit M4 TaxSettings.income_splitting approximation, not US MFJ or true joint filing.

The current engine primarily simulates members[0] and owner indexes are not interpreted consistently. Do not market the members vector or MFJ enum as full couple support. Because the existing M1 narrative says “single/joint,” Moalam should confirm the aggregate-MFJ approximation and update FR-004/M1/UC-10 to match.

## 4. P1-to-V2 triage (D-010)

| Requirement | Existing priority | Recommendation |
|---|---:|---|
| FR-029 glide path | P2 | Defer to V2. |
| FR-034 advanced pension/annuity tax treatments (survivor fractions, annuity exclusion ratio, Simplified Method) | P2 | Defer to V2. A plain pension stream, if in scope, is FR-031—not the advanced FR-034 planner. |
| FR-043 detailed budgeting/categories | P2 | Defer to V2. |
| FR-045 Medicare/IRMAA/ACA/LTC healthcare costs | P2 | Defer to V2; do not imply those costs are modeled in the MVP. ACA PTC helper functions alone do not equal an integrated healthcare-cost simulation. |
| FR-124 Conservative/Expected/Optimistic return shifts | P1 | Keep in M1: deterministic view-only spread adjustment with a -99% floor; return-scenario API exists and the requirement is listed in M1 §4. If capacity forces it to V2, reclassify FR-124 and update use cases/milestones explicitly. |

## 5. Top-bar inset and palette-token review

The latest UI implementation keeps a shared planner.ui draw/update path and has a centralized violet Pal in planner.ui.look. It is directionally sound. The native host sets inset_top=36pt and inset_left=78pt on macOS; web sets zero; the shared top bar applies the values.

- Keep OS traffic lights in native chrome; do not draw fake traffic-light controls in shared planner.ui. ui.app.run owns the standard title bar. Verify whether client content already starts below it: if so, a further 36pt top pad double-reserves space; if content is under the titlebar, reserve the measured host inset.
- Prefer a typed logical ChromeInsets value (points, top/leading/bottom/trailing) over separate State floats before adding other platforms/safe areas. The host supplies insets; shared draw consumes them once. For mobile web, pass CSS safe-area insets in the same logical units; desktop web can remain zero.
- Keep semantic palette tokens centralized: background/surface/text/muted/purple accent/focus/status/chart series. Purple is not a success/warn/danger color. Verify ui.kit tabs/buttons use the same accent instead of default kit colors; check dark/light contrast, focus and chart distinction.
- Headless rectangle tests validate inset math but not native titlebar placement. Verify a real macOS screenshot and real-GPU browser screenshot before freezing 36/78; retain the shared draw tree and headless tests.

## 6. Must-fix vs defer

**Must-fix before calling M4 complete:** wire the explicit CA income_splitting flag; preserve provincial and OAS tax detail in results; include country/province provenance in MultiSummary; make early penalty dispatch explicitly country-specific; verify all province/account/benefit tax fixtures against cited CRA sources; update the UI test that still expects Canada to be blocked.

**Defer to V2:** full multi-member couple projection, per-member retirement/limits/benefit ownership, survivor/spousal optimization, FR-029/034/043/045; adjustable covariance/volatility and worker progress/cancel. Keep FR-124 in M1/P1. Historical backtest is separately blocked on licensed monthly data (D-007).

**Current verification at the 6f26f86 M4 snapshot:** blood check passed; blood test was 236/237 with one UI test still expecting CA to be blocked. Subsequent US age-credit/return-scenario commits introduced additional QA/arity failures in the latest run; do not use the 6f26 count as the current green verdict. Re-run after the owners resolve the current QA failures.
