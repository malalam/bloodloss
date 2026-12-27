# BloodLoss decision log

Status key: **Confirmed** reflects the project brief; **Open** requires an explicit owner decision. Update status/rationale/migration impact when changed. Blood is pre-alpha; keep public contracts small and expect syntax/API upgrades.

## D-001 — Implementation language and UI runtime

- **Status:** Confirmed — all application/model/engine/CLI/UI logic in Blood.
- **Decision:** One Blood calculation engine is shared by the native desktop, browser/Wasm and CLI applications. The web target may retain the minimum HTML/JavaScript host glue required by Blood's ui.web Wasm surface; it must not duplicate planner logic in JavaScript.
- **UI:** A single planner.ui package owns shared state, messages, draw and update/reducer. Native uses ui.app.run; web uses ui.web.Surface with that shared view/update path; headless tests exercise the same functions.
- **Chrome/theme:** Keep the inset top bar in the shared draw tree and use semantic palette tokens from planner.ui.look. Native window traffic lights remain host chrome; current State carries inset_top/inset_left (macOS host sets 36pt/78pt, web uses zero). If content-under-titlebar or mobile safe areas evolve, group these as a logical ChromeInsets value supplied by each host; do not fork the UI draw tree by platform. Verify the native inset against ui.app.run's actual titlebar content area.
- **Why:** One deterministic implementation, no language bridge for the engine, native and browser targets from the same package graph. Accept the pre-alpha compiler/toolchain risk; pin/test the Blood version.

## D-002 — License and source provenance

- **Status:** Confirmed — project is AGPL-3.0; implementation is independent and uses authoritative published legal/data sources.
- **Decision:** Do not copy code, tests, expected values, tax tables, market CSVs, UI copy or distinctive presentation from Ignidash or mjcrepeau-retirement-planner. The latter checkout has no root license in the research snapshot; treat it as all rights reserved. Implement behavior from the requirements spec and independently sourced IRS/CRA rules. Record source URL/title, tax year, applicable section/table and data license/checksum next to each rule/data release.
- **Third-party UI:** SerumUI is MIT copy-paste source; if selected components are copied into BloodLoss, retain copyright/license and relevant per-component attribution. Verify component provenance/terms before copying; no runtime SerumUI dependency is required.
- **Open operational item:** ensure the repo includes the AGPL-3.0 license and third-party notices before public distribution. This record is not legal advice.

## D-003 — Household/couple scope

- **Status:** Resolved boundary for the first public scope; full couple planning is V2.
- **Decision:** Keep the household/member-shaped document extensible from day one. M0 plan editing/projection is single-member only. M1 may support a basic US MFJ tax unit over combined household income streams and pooled accounts on the primary timeline; label that a joint-filing estimate, not full couple planning. The current engine uses members[0] for timeline/salary and does not consistently apply Account/Income owner, so a second Member must be rejected or prominently warned until member-specific behavior exists—never silently saved but ignored.
- **V2:** independent spouse timelines/salaries, member-owned account and contribution-limit logic, separate CPP/OAS/SS claims, survivor/spousal benefits and couple optimization. FR-003 schema support does not imply these features are shipped.
- **Canada:** FR-116 “taxed as a couple” even-income split is a separate explicit M4 approximation, controlled by TaxSettings.income_splitting; it is not US MFJ and not full joint filing.
- **Requirement sync:** amend FR-004/M1/UC-10 wording to say “aggregate MFJ tax-unit estimate” if that is all M1 ships. If owner wants complete spouse-specific planning in M1 instead, treat it as a scope expansion with acceptance tests; do not infer it from the MFJ enum.

## D-004 — Country/tax scope

- **Status:** Confirmed — US federal first in M0; Canada federal/province rules are the M4 scope. Core CA tables and first engine integration have landed; release acceptance remains subject to M4-specific output, country-context and QA checks.
- **Decision:** Engine dispatches on Plan.country and calls planner.us or planner.ca pure functions directly. Country packages provide law-specific facts/results; engine normalizes results to planner.core DTOs. No tax strategy/service layer object is needed for this runtime country enum; Blood layers are for substitutable capabilities such as storage/host I/O. M0 scopes out state taxes; the flat placeholder is later and must be clearly disclosed.
- **Open scope note:** M0 delivery text groups FR-070–072, but FR-072 describes Canada withdrawal order while M0 narrative is US-only. Keep Canada withdrawal rules in M4 and fix the requirement range or document the exception.

## D-005 — Time and money convention

- **Status:** Confirmed — monthly ledger, integer cents, nominal ledger, real display.
- **Decision:** Use calendar month steps from Plan.start_year/start_month; tax settlement at the calendar-year close. All monetary values are integer cents; all rates are decimal fractions. Rates/returns are annualized assumptions converted to effective monthly rates. Account facts/ledger are nominal; use per-year cumulative inflation index to derive real/today-dollar report figures. Use one explicit ties-away-from-zero cent-posting rule and annual-exact monthly proration for scheduled annual amounts. Validate overflows/rates rather than silently wrapping. Locale formatting remains UI/reporting behavior. The engine holds current-year post-spending surplus (after contribution rules) in an uninvested tax reserve; at year-end it pays taxes from that reserve before portfolio withdrawals and routes residual/refund through the leftover rule.
- **D5 contribution metric semantics (resolved by the lead/QA):** YearRow.contributions_cents and lifetime_contributions_cents mean employee account-rule contributions + employer contributions + surplus saved via leftover Save, including RMD proceeds routed to Extra savings. This is total account inflow/savings, not “qualified retirement-plan deferrals” for tax-limit purposes. AccountYear.employer_cents remains separately visible; statutory-limit checks use only eligible employee rule contributions. UI labels/methodology should call the aggregate “contributions/saved” or otherwise explain the included surplus/RMD transfers.

## D-006 — Seeded stochastic RNG

- **Status:** Confirmed and implemented in engine: Philox4x32-10, RNG_VERSION 1.
- **Decision:** Counter layout is (trial index, calendar-year index, domain, block), keyed by the 64-bit master seed. Each path is independent of task order/scheduling. Raw words have exact test vectors; Box-Muller/lognormal transformed floating values use the documented tolerance. Generator, key/counter packing, draw domains and transform changes increment RNG_VERSION and are recorded in multi-run results. OS randomness is permitted only in the UI/app when obtaining a new seed, which is passed into the run.
- **Remaining:** Worker-pool progress/cancellation is not implemented (FR-125/184); historical return mode remains blocked by D-007. UI now dispatches fixed/stochastic/MC and drills selected percentile trial IDs.

## D-007 — Historical market data

- **Status:** Deferred until redistribution rights are confirmed.
- **Decision:** No historical CSV copied from either reference. Require a licensed/redistributable source with monthly stock total returns/yield, bond return/yield, cash return, inflation, source/version/date range and checksum. Engine receives an immutable dataset value; data I/O/parsing is outside the core. Historical backtest is a planned M1 capability but is blocked until this dataset gate is resolved; otherwise re-scope the slice publicly rather than substituting unlicensed data.

## D-008 — Local-first persistence

- **Status:** Confirmed — no account/backend/telemetry; native local PlanStore is in M0. Browser persistence is deferred in the current implementation scope (browser state is in-memory), per the UI owner's update.
- **Decision:** JSON Plan is the portable saved document. Native uses a local file PlanStore with atomic writes, schema checks, migration warnings and import preview. The browser remains static/local with no network transfer, but does not yet persist across reloads. No plan/result leaves the device unless the user explicitly invokes a future optional integration. If app sync is considered, add a separate privacy/security decision first.
- **Requirements reconciliation still needed:** docs/features.md FR-150 and UC-15/UC-16 describe local save/load/offline use without a native-only exception. Either update those acceptance statements to say browser persistence is deferred, or add a browser-local PlanStore before claiming that cross-platform M0 requirement done. In-memory-only browser state is private/local but not durable persistence.

## D-009 — Boldin commercial benchmark

- **Status:** Confirmed — Boldin is a P2/P3 north-star benchmark only.
- **Decision:** Do not copy its product/code/copy/presentation. Keep its extra breadth (scenario portfolio, net-worth tracker, extensive state tax, healthcare/IRMAA/ACA, estate tools, AI/advisor/document vault, advanced real-estate and claiming strategies) out of M0/M1 unless the owner explicitly reprioritizes. Track current FR priorities and delivery slices rather than promising general Boldin parity.

## D-010 — P1 vs V2 scope triage

- **Status:** Recommended; mirrors the existing feature priorities and delivery slices. Some P2 helpers have landed early; that does not make the entire feature P1 or an M1 acceptance gate.
- **V2/P2 defer:** full FR-029 tax-aware glide-path rebalancing (a linear bond-allocation preview/toggle is only partial); FR-034 advanced pension/annuity treatments (survivor fractions, exclusion ratio, Simplified Method); FR-043 detailed budgeting/categories; and full FR-045 healthcare cost planning (long-term care and complete Medicare/IRMAA/ACA planning). Opt-in Medicare/IRMAA and ACA-credit helpers already in the engine remain partial P2 capability, not a full healthcare feature. Plain pension stream handling is separate FR-031 scope.
- **Keep in M1/P1:** FR-124 Conservative/Expected/Optimistic return scenarios. The engine/UI view-only scenario switch and CLI text/CSV metadata are implemented; keep the label/spread in exports per FR-124. It is listed P1 in features.md and M1 §4. If delivery capacity forces it to V2, reclassify FR-124 and update §4/use cases; do not silently drop a P1 requirement.
- **Explicitly later:** FR-126 editable volatility/correlation and Boldin-scale health/tax/estate breadth remain P2/P3.
