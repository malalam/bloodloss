# Project docs index

| File | What it is |
|---|---|
| `../ARCHITECTURE.md` | Implementation architecture proposal (Rust core + Wasm + TS/React UI), module boundaries, API, testing/parity plan, milestones (from the `architect` session). |
| `../DECISIONS.md` | Open decisions D‑001…D‑009 with recommendations; blocking items D‑001 (language), D‑002 (licence/provenance), D‑003 (household/couple scope), D‑004 (country/tax scope). D‑009 records Boldin as a north-star benchmark only. |
| `features.md` | **Master specification**: unified, deduplicated requirement list FR‑001…FR‑187 with priorities (P0–P3), coverage against both references and the Boldin benchmark, conflict resolutions (C‑1…C‑12), delivery slices (M0–M4). |
| `use-cases.md` | Personas P1–P8 and 20 use cases UC‑01…UC‑20, each mapped to FRs with acceptance signals. |
| `research/ignidash-features.md` | Exhaustive behavior inventory of `schelskedevco/ignidash` (843 lines, IGN‑001…166). |
| `research/mjcrepeau-retirement-planner-features.md` | Exhaustive behavior inventory of `mjcrepeau/retirement-planner` (830 lines, MJC‑001…159). |
| `research/boldin-features.md` | Commercial benchmark notes on Boldin (BOLD‑001…028) + gap table vs the two references. |

How to read: start with `features.md` §2–§4, then `DECISIONS.md` for open questions to answer before coding, then `ARCHITECTURE.md` for how the engine is structured.
