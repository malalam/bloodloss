# Development guide

For anyone (human or agent) changing BloodLoss code. Read
[`docs/working-agreement.md`](working-agreement.md) first — it names the package owners and the
non-negotiables. This page is the toolchain, the Blood pitfalls we hit, the build recipes and
troubleshooting.

## 1. Toolchain

```sh
export PATH="$HOME/.blood/bin:$PATH"     # blood 0.0.25
blood --version                          # blood 0.0.25 (store vintage #...)
```

- **Blood 0.0.25** (pre-alpha). Install from [anomalyco/blood](https://github.com/anomalyco/blood)
  via the release installer (`~/.blood`, `blood update` later); `blood guide`/`blood --help-all`
  documents every command.
- **Clang 16+** (`$BLOOD_CC`) to build executables. **macOS 15+ arm64** (Xcode Command Line Tools
  16.3+); Linux x86-64-v3 or arm64; Windows 10/11 x86-64-v3 is experimental in Blood (Clang 16+,
  `lld-link`, MSVC C++ Build Tools, Windows SDK).
- `blood check` and `blood test` need no C toolchain; `blood build`/`blood run` do.
- Language references (read before editing Blood): `/tmp/bloodref/blood/skills/blood/SKILL.md`,
  `docs/guide/language.md`, `docs/guide/packages.md`, `docs/guide/ui.md`,
  `pkg/ui/README.md`. SerumUI (MIT, copy-paste components) is in `/tmp/bloodref/serumui/`.

## 2. Repository layout

```text
workspace.blood          members: packages/*, apps/*
packages/core            planner.core   — plan model, JSON, validation, demo plans, format, result shapes
packages/engine          planner.engine — projection loop, withdrawals, RMDs, providers, analysis
packages/us              planner.us     — US federal rules + tables
packages/ca              planner.ca     — Canada rules + tables
packages/ui              planner.ui     — shared screens (draw/on)
packages/cli             planner.cli    — CLI
apps/native              bloodloss.app  — native entry (ui.app.run)
apps/web                 bloodloss.web  — Wasm export + browser host
fixtures/, tests         QA: independent oracle fixtures, parity checks
docs/                    this documentation set
```

Every folder member has a `package.blood`:

```blood
Package {
    name: "planner.engine"          // namespace prefix; every .blood file in the package uses namespace planner.engine
    version: "0.0.1"
    deps: [Dep { name: "planner.core", source: .Path { path: "../core" } }]
}
```

Rules of the dependency map (see `ARCHITECTURE.md`): `planner.core` depends on nothing in the
workspace; `planner.engine` depends on core + jurisdiction packages; jurisdiction packages depend
on core; the UI/CLI depend on core/engine and never reimplement financial rules. An executable
package names its default entry: `entry: "planner.cli.main"`.

**Ownership**: only the owner of a package edits it (table in `working-agreement.md`).
Contract changes (types in `planner.core`, signatures in `planner.us`/`planner.engine`) must be
announced to the lead and reflected in docs.

## 3. Everyday commands

| Goal | Command |
|---|---|
| Typecheck everything | `blood check` |
| Typecheck one package / symbol (fast) | `blood check packages/core`, `blood check planner.core.validate` |
| Run all tests | `blood test` |
| Run one package's tests | `blood test packages/core` |
| Filter / list tests | `blood test packages/core -k "money"`, `blood test --list` |
| Re-run failures | `blood test --failed` |
| Slowest tests / test output | `blood test --slowest 5`, `blood test --show-output` |
| Trace one test | `blood test --trace "validation catches bad input"` |
| Build the native app | `scripts/build-native.sh` → `./bloodloss-native` (or in `apps/native`: `blood pkg lock && blood build -o ../../bloodloss-native`) |
| Run a workspace program | `blood run planner.cli.main -- <args>` (from the package folder: `blood run -- <args>`) |
| Build web Wasm | `scripts/build-web.sh` → `apps/web/surface.wasm` (runs `blood pkg lock`; `blood build bloodloss.web --cdylib --release --opt z --lto full --target wasm32-unknown-unknown -o apps/web/surface.wasm` → ~1.27 MB) |
| Serve the web build | `scripts/serve-web.sh [port]` → `http://localhost:8080/` (python3 http.server over `apps/web`) |
| Build a CLI binary | `blood build planner.cli.main -o bloodloss-cli` |
| Signature / docs of a symbol | `blood show planner.core.Plan --docs` |
| Package outline | `blood map packages/core --outline` |
| Formatting/lint gate | `blood lint` (report; `--fix` to apply) |
| Format a JSON file | `blood --help` → `std.json.format_pretty` (used by tooling) |

`blood test` with zero matching tests exits **2**. Piped output is compact. Builds and checks
never modify source files (`--update` on tests can, only use it deliberately).

### Test conventions

- Tests live in a sibling `*_tests.blood` file next to the code, in their own namespace
  (`namespace planner.core_tests`), as `test "name" { assert x == y }`.
- `blood test packages/core` runs the package's tests and their 1-hop callers.
- A test may `provide` layers (`provide { std.sys.MemFs } { ... }`) and use `?`.
- Useful helpers: `std.test.assert_eq(label, got, want)`, `std.sys.Stdio.Capture` (CLI tests),
  `std.sys.Clock.Fixed`/`Test`, `std.r#test.TempDir`, `ui.Window.headless(.Dark)` (UI tests).
- QA owns independent oracle fixtures (`fixtures/`, `tests/`): hand-computed expected values,
  tax bracket-boundary cases pinned to the table year, invariants (conservation, no negative
  balances, determinism), RNG vectors. Never copy another project's tests or expected values.

## 4. Blood pitfalls (learned the hard way)

- `let x = 1` — local bindings are **mutable**; `let mut x` is a syntax error.
- `@derive(Copy, Eq, Show, std.Json)` — never `#[derive(...)]`.
- `pub` on items **and on every exported struct field**; `priv` on internal ones.
- Return type comes **before** effects: `fn f(x: T) -> U needs { S } fails { E }`.
- **Strings are not `+`**: use interpolation `"${a}${b}"` or `let s = a.clone(); s.push(b)`.
  `s.push(",")` takes a `str`, `s.push_byte(b)` a `u8`; `std.text.show(x)` stringifies.
- No `as` casts: `x.to_u64()`, `x.to_i32()`, `x.to_f64()`.
- Ownership: a value you store/return must be owned — `.clone()` a `str`/`Vec` borrow you keep.
  Parameters are read borrows unless `mut`/`move` (dot receivers borrow `mut` automatically).
- `match` is exhaustive and copies enum payloads; `if x is .Some(v)` for one-arm checks;
  `let .Some(v) = x else { return }`.
- Ranges: `for i in 0..n` (exclusive) and `1..=n` (inclusive). `continue(..)`/`break` for `loop`.
- `std.json.decode<T>(text)` returns `Result` that fails with `std.json.Bad`; use `?? fallback`
  or `catch { e => ... }`. `blood show std.json --docs` for the API.
- No `/* */` comments — `//` and `///` only; one statement per line; no trailing `;`.
- `blood test` exit code 2 = no test matched (not a failure).

More: `/tmp/bloodref/blood/skills/blood/SKILL.md` and `docs/guide/traps.md`.

## 5. Non-negotiables for code

1. **Pure engine**: no clock, file, network, OS randomness or UI in `packages/engine`,
   `packages/us`, `packages/ca`, `packages/core`. "Today" is `plan.start_year/start_month`.
   A projection is reproducible from `(plan, return stream, seed)`.
2. **Integer cents, decimal rates** (see `docs/agent-guide.md` §2.2). Never floats for money.
3. **Cite every tax table**: source (IRS revenue procedure / publication, CRA), year, and
   version in the comment above the table; bump the package's `rules_id()` when a table changes.
4. **No copying** from `ignidash`, `mjcrepeau/retirement-planner` or any other source: no code,
   tests, tables, CSV data, fixture values, UI wording or presentation. Write your own fixtures
   from hand calculations. See `docs/working-agreement.md`.
5. Keep the public contract small: `planner.core` types are the JSON document; internal structs
   are not a wire format.

## 6. Building the apps

### Native (desktop)

```sh
scripts/build-native.sh     # -> ./bloodloss-native (macOS arm64; Linux; Windows experimental)
./bloodloss-native
```

The script runs `blood pkg lock` and `blood build -o "$root/bloodloss-native"` in `apps/native`
(entry `bloodloss.app.main`). A Blood UI app is `draw: (S, mut ui.View<Msg>) -> ()` +
`on: (mut S, move Msg, mut ui.Cmds<Msg>) -> ()` run by `ui.app.run(title, w, h, state, draw, on)`
inside `provide { ui.WindowHost } { ... }`. `apps/native/main.blood` wraps `planner.ui.draw` /
`planner.ui.on` and wires **Save**/**Load** to `~/bloodloss-plan.json` with `std.sys.Fs`. UI
packages declare the Blood `ui` dependency with `allow_ffi: true` and the callback (see
`docs/guide/ui.md`); `package.lock` is committed at the repo root — after changing deps run
`blood pkg lock`. See `docs/user-guide.md` for what the screens do.

### Web (Wasm)

```sh
scripts/build-web.sh     # builds apps/web/surface.wasm (--release --opt z --lto full)
scripts/serve-web.sh     # serves apps/web at http://localhost:8080/
```

The underlying Blood command is `blood build bloodloss.web --cdylib --release --opt z --lto full
--target wasm32-unknown-unknown -o apps/web/surface.wasm` — the size/speed flags shrink
`surface.wasm` from ~2.03 MB to ~1.27 MB with equal/faster step times (~3.9 ms open in node vs
5.8 ms unoptimised). `apps/web/` holds the committed page: `index.html`, `surface.blood` (15
exported ABI functions: `open_surface`, `step_surface`, `edit_surface`, `read_surface_*`), `js/`
(host, renderer, ABI, editor, window, `ui.wgsl` shader). Only `surface.wasm` is built and it is
git-ignored (`*.wasm`, `apps/web/dist/`). The browser build keeps the plan in memory only. See
`docs/guide/ui.md` (iOS/Web: `ui.App<Msg>` + `ui.web.Surface<Msg>`) and `pkg/ui/examples`.

**Browser build performance (`191f728`, `dcc86a9`)**: the brand mark is static (no perpetual
frame requests — idle 2 s main-thread time 532 ms → 0.6 ms; native plays a one-shot sheen sweep via
`BrandTick`, `46c4e18`), chart grow-in reveal is off in the browser (`State.animate = false` set in
`apps/web/surface.blood`; the native app keeps it), pointer moves are coalesced to at most one
hover dispatch per animation frame (a 300-move burst sends 4 messages), and chart curves sample
17 points in the browser (native 31, `State.chart_points`, `46c4e18`). The service-worker cache is
**`bloodloss-shell-v3`** (`1dc42ef`; v2 was `dcc86a9`) so a cached old shell is replaced. After
rebuilding, reload (a hard reload, or wait for the new service worker to activate and take over) to
pick up the new bundle.

**Pitfall — vendored web JS must match the compiler's `ui` package (`1dc42ef`)**: the JS/`ui.wgsl`
in `apps/web/js` assume the layout the **v0.0.25** `ui` package emits (`size_milli` in 1/16 pt, no
`targetPx`). Vendoring `pkg/ui/web` JS from a newer Blood checkout (HEAD) makes every text run
render at 1/4 size (half size, blurry at DPR 2) and mismatches the WebGPU bindings (`size_milli`
1/16 pt vs 1/64, the `targetPx` binding). **Re-copy `apps/web/js/{abi,editor,host,render,trap,window}.js`
+ `ui.wgsl` from the compiler's locked `ui.web`/`ui` packages whenever the Blood toolchain version
changes** — in `~/.cache/blood/v1/pkgs/<hash>/js` and `~/.cache/blood/v1/pkgs/<hash>/linux/shaders.wgsl.inc`
— then re-apply the two local patches:
- `host.js`: the pointer-move coalescing (≤ 1 hover dispatch per animation frame);
- `render.js`, in `paintRun` (~line 1229): widen the run-box clip by `slack = 0.75 * size + 6`.
  The wasm lays text out with `ui.web`'s fixed-advance `OutlineText`, which under-estimates real
  browser fonts by 10–20% (bold digits/capitals); clipping at the estimated width cut the last
  glyphs (`$24,273` → `$24,27`). Container bounds still bound the overflow.

And remember `host.js` **auto-starts on import** — `index.html` must **only import
`./js/host.js`** (a second `start()` call boots the app twice: two Surface instances, duplicate
inputs, stale DOM controls, every event stepped and painted twice). Verified legible at DPR 1, 1.5
and 2 with hover crosshair under the pointer and idle 0 rAF (QA re-check: 1 surface, 13 Plan inputs
/ 1 on Results-Help-Report-Methodology, wasm 1,275,346 B, suite 408/408).

## 7. Documentation workflow

- The **documenter** owns everything in `docs/` except `docs/research/` (reference inventory) and
  the root `ARCHITECTURE.md`/`DECISIONS.md` (architect).
- When a slice lands, message `documenter` with: what works, which FRs it closes, the rules/tables
  and sources, and any new CLI/UI surface. The documenter updates `docs/features-status.md`,
  `docs/methodology.md`, `docs/agent-guide.md`, `docs/user-guide.md` and the README status.
- PRs/commits use the area prefix: `[core]`, `[engine]`, `[us]`, `[ca]`, `[ui]`, `[web]`, `[cli]`,
  `[qa]`, `[docs]`, `[design]`. Commit small; `git pull --rebase origin main` before pushing;
  never force-push; never commit `target/`, `.blood/`, `*.wasm`, `apps/web/dist/`.

## 8. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `package.lock: external dependency 'ui' in package 'planner.ui' needs blood pkg lock` | A package added a Blood registry dependency (`ui`); run `blood pkg lock` (and `blood pkg fetch` if offline) at the workspace root, then commit `package.lock`. |
| `expected exactly one build entry: <name>` | The package's `entry` (or the name you passed) doesn't match a `pub fn main()` whose namespace is the package name; check `package.blood` and the file's `namespace`. |
| `dependency 'planner.core' at '...' does not resolve to a workspace member` | Path deps must point at members of the same `workspace.blood`; run from the repository root (or from inside the member folder for `blood run`). |
| `blood test` exits 2 with no output | No test matched the target/`-k` filter. |
| `no method .x on T` / type errors | `blood show T --docs`, `blood map packages/core --sig`; check ownership (`mut`/`move`/`.clone()`). |
| `str has no +` | Use interpolation or `push`. |
| Native build fails without Clang | Install Xcode Command Line Tools 16.3+ (macOS) or Clang 16+ (`$BLOOD_CC`). |
| `blood run` says a `needs`/capability is missing | Run it in `provide { std.sys.Host } { ... }` from a `main() -> u8`, or declare the caps/grants in `package.blood`. |
| Stale results after editing | `blood test` caches per package; run `blood check packages/<name>` or `blood test packages/<name>` directly. |
| `git pull --rebase` refuses because of unstaged changes | Commit or stash your changes first; keep one agent per clone. |
