# Decision log

Status key: **Proposed** means a recommendation, not an approved decision. Record the date, owner, rationale, and migration impact when resolved.

## D-001 — Calculation language and UI boundary

- **Status:** Proposed: Rust core + TypeScript/React/Vite UI; compile core to WebAssembly and native.
- **Alternatives:** TypeScript end-to-end (lowest integration friction, but user requested another language); Go (simple deploy/native, less direct browser/Wasm ergonomics); Python (fast research, weaker browser deployment/performance).
- **Why Rust:** good numeric-loop performance, compile-time domain modeling, native/Wasm reuse, and deterministic control over RNG. Keep Rust out of the UI and avoid exposing internal structs as a long-lived wire format.
- **Open:** Is browser-only/offline a must-have? Is the team comfortable owning Rust/Wasm builds? If not, a TypeScript engine with a separately specified language-neutral contract may be the lower-risk choice.
- **Resolve before:** M0 implementation.

## D-002 — License and source-derived behavior

- **Status:** Blocking decision; no code or test fixtures copied.
- **Observed:** Ignidash checkout declares AGPL-3.0. The inspected mjcrepeau/retirement-planner checkout has no root LICENSE file; absent written permission, treat it as all rights reserved. The claimed Retivo Apache-2.0 documentation source and the scope of that license have not been verified here.
- **Options:** (A) choose an AGPL-compatible product/release and obtain review; (B) obtain written permissions/licenses; (C) pursue a genuinely independent implementation based on original requirements, authoritative tax sources, and independently authored tests, with source/spec separation reviewed by counsel. Merely switching languages or rewriting code is not enough to conclude that an implementation is clean-room or license-safe.
- **Recommendation:** Decide product license and process before using source-level details as acceptance criteria. Avoid copying code, test text/data, tax tables, historical CSVs, UI copy, or distinctive presentation. Have counsel review license compatibility and provenance. This log is not legal advice.
- **Open:** Is the desired project permissively licensed/proprietary, or is AGPL acceptable? What precise Retivo repository/files are believed to be Apache-2.0, and do they include code, docs only, or datasets?
- **Resolve before:** M0 begins; re-review before importing any reference fixture or dataset.

## D-003 — Single person vs household/couple

- **Status:** Proposed: model household and per-member ownership/timelines from day one; ship a deliberately narrower first workflow if needed.
- **Reason:** Late addition of a spouse affects ownership, contribution limits, filing, benefits, retirement dates, and results. A single-person UI can still use a household-shaped contract.
- **Scope constraint:** V1 need not simulate survivor benefits, spousal optimization, or complex ownership splits; unsupported behavior must be explicit, not silently approximated.
- **Open:** Must the first release include a true two-member projection and joint tax unit, or is it enough to make the data model extensible while supporting one member initially?
- **Resolve by:** M0 domain/schema freeze.

## D-004 — Country and tax scope

- **Status:** Proposed: US federal first; Canada second. State/province tax requires its own phased scope.
- **Reason:** A jurisdiction interface should isolate rules, but detailed tax compliance is a substantial versioned-data and validation effort. Start with one accurately scoped ruleset rather than a misleading universal estimate.
- **V1 guardrails:** Pin a tax year and disclose exclusions (at minimum state tax, ACA/IRMAA and any unsupported credits/benefit rules). Expose tax ruleset/version in results. Canada requires federal and province-specific data and behavior, not just renamed account types.
- **Open:** Is US-only useful for the intended first audience? Which state/province and filing situations matter? Should the first release be educational/projection-only or claim tax-estimate coverage?
- **Resolve by:** M1 tax scope freeze; jurisdiction interface can be established during M0.

## D-005 — Time, amount basis, and rounding

- **Status:** Proposed: monthly calendar steps, January–December annual tax settlement; explicit nominal vs base-year real amount basis; signed integer minor-unit ledger; rate calculations in floating point; nearest-cent/ties-away posting policy.
- **Reason:** Avoid hidden mismatches between monthly cash flow, annual tax, inflation-linked payments, and displayed dollars.
- **Open:** Should output preserve exact transaction-level cash flow or only annual summaries by default? Is another tax-year calendar required by target jurisdictions?
- **Resolve by:** M0 fixture review.

## D-006 — Monte Carlo RNG compatibility

- **Status:** Proposed: versioned counter-based generator (e.g. Philox4x32-10), keyed by run seed, trial, step, and draw domain.
- **Contract:** Exact parity is required for raw integer RNG words. Transformed floating results use documented tolerances unless deterministic math is implemented. Path identity is independent of parallel scheduling. Changing RNG or transformation increments a version and is recorded in result provenance.
- **Open:** Does “bit parity” mean raw RNG stream only, or the full projection output across languages/platforms? Full bitwise math parity has a meaningful implementation cost.
- **Resolve by:** M2 design, but choose the fixture format at M0.

## D-007 — Historical/market data

- **Status:** Proposed: provider interface is monthly; datasets are separately licensed, attributed, checksummed, and versioned.
- **Open:** Which asset classes, market series, inflation measure, fee assumptions, and date range are required? Are the cited reference repository's CSVs licensed for redistribution? Do not assume the source repository license covers embedded third-party data.
- **Resolve by:** M2 data selection.

## D-008 — Local-first persistence

- **Status:** Proposed: browser-local storage and scenario JSON import/export; no account data sent to a service in v1.
- **Open:** Is sync/multi-device or shared household access needed? If yes, specify threat model and privacy/security requirements before adding a backend.
- **Resolve by:** M3 UI scope.

## D-009 — Commercial benchmark scope (Boldin)

- **Status:** Proposed: Boldin is a *north-star benchmark only*; nothing from it is copied, and its features are P2/P3 roadmap items (see `docs/features.md` §2/§4).
- **Reason:** Boldin (NewRetirement, closed source) defines the commercial ceiling: real-estate lifecycle, pensions/annuities, Social Security claiming explorer, Roth Conversion Explorer, IRMAA/ACA/LTC, state taxes, itemized deductions/QCDs, up to 10 scenarios with comparison, Investments insights, Document Vault, plan sharing, AI over plan + documents.
- **Gap statement:** Ignidash + mjcrepeau cover the deterministic core; Boldin-only capabilities are listed as FR‑034, 037, 043–047, 062/063, 079, 092, 099(50 states), 103, 104, 154, 170–173 in `docs/features.md`.
- **Open:** which Boldin capabilities, if any, must be in v1 (e.g. US Social Security claiming optimization, Roth conversion strategies, scenario comparison)?
- **Resolve by:** V2 planning; not a blocker for M0.
