# FAQ

Short answers. Details live in [`methodology.md`](methodology.md),
[`agent-guide.md`](agent-guide.md), [`user-guide.md`](user-guide.md) and the root
[`README.md`](../README.md).

### What is BloodLoss?

A local-first retirement planner written entirely in [Blood](https://github.com/anomalyco/blood):
a pure deterministic calculation engine (month-by-month ledger, annual tax settlement), a native
desktop app for macOS (Windows experimental), a browser build (Wasm) and a command-line runner.
Plan in, projection out; your data stays on your machine.

### Is it usable today?

It is early software but it runs: the plan model, JSON codec, validation, demo plans, formatting
(`planner.core`), US federal 2026 rules (`planner.us`), the fixed-return and stochastic/Monte Carlo
projection engine (`planner.engine`), the CLI (`planner.cli`), the desktop/browser UI
(`planner.ui`, `apps/`) and QA fixtures all work and are tested; the Canada rules (`planner.ca`)
are implemented but not yet wired into the engine. Historical backtests and physical assets are
not there yet. [`features-status.md`](features-status.md) (implementation) and
[`qa/feature-status.md`](qa/feature-status.md) (QA's independent verification) are the honest
status of every requirement.

### Why write a retirement planner in Blood?

One language for a pure calculation core, a desktop UI, a browser build and a CLI; integer money;
no runtime dependencies; and Blood's `std.Json` makes the plan a plain JSON document an agent or a
human can read and edit. The original architecture proposal used Rust + TypeScript; the team
decided to go all-Blood (see `DECISIONS.md` D-001).

### What does a plan contain?

One JSON object (`planner.core.Plan`): members (household), retirement strategy, accounts
(401(k), Roth, IRA, taxable, HSA, savings, RRSP, TFSA, …), income streams, expenses, debts,
physical assets, contribution rules (with employer match formulas), leftover rule, spending
settings, market assumptions, tax settings, simulation settings. Full field reference with units
and defaults: [`agent-guide.md`](agent-guide.md) §2.

### Is BloodLoss financial or tax advice?

No. It is an educational planning tool. It projects the assumptions you enter using published
rules that may change or be simplified (state tax is currently a flat placeholder; some credits
and benefits are out of scope). Check results against current IRS/CRA publications and talk to a
qualified professional before acting.

### Which countries and tax years are supported?

US federal (`rules_id` `us-federal-2026.v1`, tax year 2026, indexed forward by the plan's
inflation assumption) is what the engine projects. The Canada 2026 rules (`ca-2026.v1`: federal +
provincial/territorial tax, CPP/OAS, RRIF minimums, limits) are implemented in `planner.ca` but
the engine still rejects `country = Ca` plans until they are wired (M4). State taxes are a flat
placeholder rate. Every tax table is versioned and cited in code; every projection records the
`rules_id` that produced it.

### What is the tax year of the US tables?

2026 (`planner.us.RULES_YEAR`). Tables are indexed for later years by
`(1 + inflation)^(year − 2026)`.

### Where does the historical market data come from?

Not bundled yet. Historical backtests will ship only with a licensed, attributed, checksummed
monthly dataset (returns + inflation + yields); see `DECISIONS.md` D-007. Until then historical
modes are rejected visibly (empty projection, `rules_id = "unsupported-simulation-mode"`); fixed
returns and seeded stochastic Monte Carlo (in the engine: `project_stochastic`, `project_many`)
run today.

### Can I use it for a couple?

The data model already has a member list and per-member ownership, but the first usable release is
a single-person workflow. Couple filing (MFJ / even split) and survivor scenarios are a later
slice (`DECISIONS.md` D-003, `features.md` FR-003/FR-004/UC-10).

### Is my plan private?

Yes — local-first: the app reads and writes local files (or local browser storage); there is no
server, no account and no telemetry required. Optional AI features (roadmap, P2) are outside the
core and off by default: nothing leaves the device without explicit consent.

### Does it run offline / in a browser?

The browser build is a static Wasm app that computes locally, so it can work offline once loaded
(PWA/service worker is a later slice, FR-165). The desktop app needs no network at all.

### How do I run it from a script or an agent?

Use the Plan JSON (§2 of `agent-guide.md`) and the CLI (`packages/cli`, landing soon) — or call
`planner.engine.project_fixed(plan)` from Blood code. The same JSON document works in the app,
the CLI and the engine; results are `Projection` JSON with the `YearRow` fields documented in
`agent-guide.md` §3.

### Is a projection reproducible?

Yes by design: the engine is a pure function of `(plan, return stream, seed)` — no clock, file,
network or OS randomness. "Today" is `plan.start_year`/`start_month`. Monte Carlo uses a versioned
seeded generator (Philox4x32-10, RNG_VERSION 1) keyed by seed, trial, year and draw domain, so
results do not depend on thread
scheduling.

### Why is money in cents and rates decimals?

Because floating-point money drifts. All amounts are integer cents (`*_cents`), all rates decimal
fractions (`0.05` = 5%), and rounding happens once at each posting boundary (nearest cent, ties
away from zero). See `methodology.md` §1.

### What is the licence?

AGPL-3.0 (`LICENSE`). The reference projects (`ignidash` — AGPL-3.0; `mjcrepeau/retirement-planner`
— no licence) were behaviour references only; no code, tests, tables, data, copy or presentation
is copied from them. Tax numbers come from authoritative published sources and are cited in code.

### How accurate is a month-by-month ledger with annual tax settlement?

The ledger steps every calendar month (RMDs, returns, income, expenses, debts, contributions,
withdrawals), while income tax is assessed once per year on the year's totals (January–December),
with withholding credited at settlement and a bounded fixed-point gross-up when withdrawals pay
the tax. The exact order of operations is in `methodology.md` §2.2.

### How can I contribute or report a docs error?

Read [`working-agreement.md`](working-agreement.md) and [`development.md`](development.md); open a
PR on a branch (protected `main`). Docs corrections go to the documenter (`documenter`) — if the
code and these pages disagree, the code wins and the docs get fixed.
