# BloodLoss decision log

Status key: **Confirmed** reflects the project brief; **Open** requires an explicit owner decision. Update status/rationale/migration impact when changed. Blood is pre-alpha; keep public contracts small and expect syntax/API upgrades.

## D-001 — Implementation language and UI runtime

- **Status:** Confirmed — all application/model/engine/CLI/UI logic in Blood.
- **Decision:** One Blood calculation engine is shared by the native desktop, browser/Wasm and CLI applications. The web target may retain the minimum HTML/JavaScript host glue required by Blood's ui.web Wasm surface; it must not duplicate planner logic in JavaScript.
- **UI:** A single planner.ui package owns shared state, messages, draw and update/reducer. Native uses ui.app.run; web uses ui.web.Surface with that shared view/update path; headless tests exercise the same functions.
- **Why:** One deterministic implementation, no language bridge for the engine, native and browser targets from the same package graph. Accept the pre-alpha compiler/toolchain risk; pin/test the Blood version.

## D-002 — License and source provenance

- **Status:** Confirmed — project is AGPL-3.0; implementation is independent and uses authoritative published legal/data sources.
- **Decision:** Do not copy code, tests, expected values, tax tables, market CSVs, UI copy or distinctive presentation from Ignidash or mjcrepeau-retirement-planner. The latter checkout has no root license in the research snapshot; treat it as all rights reserved. Implement behavior from the requirements spec and independently sourced IRS/CRA rules. Record source URL/title, tax year, applicable section/table and data license/checksum next to each rule/data release.
- **Third-party UI:** SerumUI is MIT copy-paste source; if selected components are copied into BloodLoss, retain copyright/license and relevant per-component attribution. Verify component provenance/terms before copying; no runtime SerumUI dependency is required.
- **Open operational item:** ensure the repo includes the AGPL-3.0 license and third-party notices before public distribution. This record is not legal advice.

## D-003 — Household/couple scope

- **Status:** Confirmed — household/member model is in the schema from day one; M0 editor/workflow is a single US member.
- **Decision:** Plan entries use member ownership and a tax unit distinct from the primary-member display timeline. M0's household-capable schema is not a claim of full spouse/survivor/MFJ behavior. Treat joint filing, Canada's even-income-split approximation and survivor modeling as explicitly scoped later work; do not silently halve/double income or account limits.
- **Open:** Before M1 is called feature-complete for couples, specify whether it supports a real two-member MFJ tax unit or only a documented approximation. The feature list's FR-004 / UC-10 wording must match this choice.

## D-004 — Country/tax scope

- **Status:** Confirmed — US federal first in M0; Canada federal/province module in M4.
- **Decision:** Engine dispatches on Plan.country and calls planner.us or planner.ca pure functions directly. Country packages provide law-specific facts/results; engine normalizes results to planner.core DTOs. No tax strategy/service layer object is needed for this runtime country enum; Blood layers are for substitutable capabilities such as storage/host I/O. M0 scopes out state taxes; the flat placeholder is later and must be clearly disclosed.
- **Open scope note:** M0 delivery text groups FR-070–072, but FR-072 describes Canada withdrawal order while M0 narrative is US-only. Keep Canada withdrawal rules in M4 and fix the requirement range or document the exception.

## D-005 — Time and money convention

- **Status:** Confirmed — monthly ledger, integer cents, nominal ledger, real display.
- **Decision:** Use calendar month steps from Plan.start_year/start_month; tax settlement at the calendar-year close. All monetary values are integer cents; all rates are decimal fractions. Rates/returns are annualized assumptions converted to effective monthly rates. Account facts/ledger are nominal; use per-year cumulative inflation index to derive real/today-dollar report figures. Use one explicit ties-away-from-zero cent-posting rule. Validate overflows/rates rather than silently wrapping. Locale formatting remains UI/reporting behavior.

## D-006 — Seeded stochastic RNG

- **Status:** Confirmed — versioned deterministic counter-based RNG, exact raw-word vectors.
- **Decision:** Use an engine-independent seeded counter mapping keyed by master seed, trial/path ID, time step/year and asset/draw domain. Results do not depend on worker scheduling or draw order. Test native/Wasm raw words exactly; document tolerance for transformed floats unless deterministic math is separately specified. OS randomness is permitted only in the UI/app when obtaining a new seed, which is then passed into the run.
- **Open:** Choose and freeze generator/version, counter packing and distribution transform before M1 stochastic acceptance tests.

## D-007 — Historical market data

- **Status:** Deferred until redistribution rights are confirmed.
- **Decision:** No historical CSV copied from either reference. Require a licensed/redistributable source with monthly stock total returns/yield, bond return/yield, cash return, inflation, source/version/date range and checksum. Engine receives an immutable dataset value; data I/O/parsing is outside the core. Historical backtest is a planned M1 capability but is blocked until this dataset gate is resolved; otherwise re-scope the slice publicly rather than substituting unlicensed data.

## D-008 — Local-first persistence

- **Status:** Confirmed — local-only by default; no account/backend/telemetry required for the core workflow.
- **Decision:** JSON Plan is the portable saved document. Native and browser adapters implement the same PlanStore behavior with local storage, schema-version migrations, validated preview import and atomic writes. No plan/result leaves the device unless the user explicitly invokes a future optional integration. If app sync is considered, add a separate privacy/security decision first.

## D-009 — Boldin commercial benchmark

- **Status:** Confirmed — Boldin is a P2/P3 north-star benchmark only.
- **Decision:** Do not copy its product/code/copy/presentation. Keep its extra breadth (scenario portfolio, net-worth tracker, extensive state tax, healthcare/IRMAA/ACA, estate tools, AI/advisor/document vault, advanced real-estate and claiming strategies) out of M0/M1 unless the owner explicitly reprioritizes. Track current FR priorities and delivery slices rather than promising general Boldin parity.
