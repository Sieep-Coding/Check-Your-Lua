## Check Your Lua Quick Reference

**Latest version: 1.4.0** · Supports Lua 5.1–5.4 and LuaJIT · No dependencies

[Read the Full Guide](https://learn-lua-with-tests.vercel.app/check-your-lua/overview/) · [Quick Reference](https://learn-lua-with-tests.vercel.app/reference/quick-reference/)

[Check Your Lua](https://github.com/Sieep-Coding/Check-Your-Lua/) is a single-file Lua unit testing framework. Portable and easy to run. Available on [Luarocks.](https://learn-lua-with-tests.vercel.app/getting-started-with-lua/setup-check-your-lua/)


## What's New in 1.4.0

* **Moq-style mocking:** `cyl.mock()` creates mock objects with `setup(...):returns(...)`, `throws(...)`, `calls(...)`, and `verify(...)` for call assertions.
* **Argument matchers:** `cyl.is.any()`, `cyl.is.value()`, `cyl.is.match()`, `cyl.is.contains()`, `cyl.is.nil_value()`, and `cyl.is.not_()` for flexible setup/verification.
* **Call inspection:** `mock:calls(name)`, `mock:reset_calls()`, `mock:reset()`, and `mock:verify_no_other_calls()`.
* Existing test, assertion, and runner APIs remain compatible.

## What's New in 1.3.0

* **Suite lifecycle:** `before_all()` and `after_all()` run once around selected tests in each nested `describe()` block.
* **Test controls:** `it.skip()` supports a reason; `it.only()` focuses the run while respecting filters.
* **New assertions:** `same`, `empty`, `one_of`, and `instance_of`, with expected/actual table snapshots for equality failures.
* **Runner options:** per-test durations, `--verbose`, `--list`, `--fail-fast`, reproducible `--seed=N`, and `--json` reports.
* Existing `it(name, fn, enabled)`, per-test hooks, and parameterized tests remain supported.

---

## Installation & Setup

Install the framework directly from the official repository via LuaRocks:

```bash
luarocks install checkyour
```

Alternatively, download `checkyour.lua` and place it in your project root, then require it.

```lua
local cyl = require('checkyour')
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- Parses command-line flags

-- Tests go here...

cyl.report()
cyl.exit() -- Returns 0 if pass, 1 if fail
```

`describe()` and `it()` register tests; execution starts at `cyl.report()` (or `cyl.exit()`). This lets the runner apply focus, filters, listing, and seeded ordering to the complete test tree.

Run the complete test suite, including isolated runner-control regressions, with:
```bash
make test
```

Run a single test file directly with:
```bash
lua tests.lua
```

### Examples (by aspect)

Runnable examples live in [`examples/`](./examples/) (see [`examples/README.md`](./examples/README.md)):

| File | Focus |
| :--- | :--- |
| [`examples/basic.lua`](./examples/basic.lua) | Minimal `describe`/`it`/`expect` setup and exit codes |
| [`examples/hooks.lua`](./examples/hooks.lua) | `before`/`after` and `before_all`/`after_all` lifecycle |
| [`examples/parameterized.lua`](./examples/parameterized.lua) | `cyl.theory` + `cyl.inline_data` data-driven tests |
| [`examples/assertions.lua`](./examples/assertions.lua) | Assertion catalog with practical cases |
| [`examples/mocking.lua`](./examples/mocking.lua) | Moq-style mocks, matchers, verification, call inspection |
| [`examples/control_flow.lua`](./examples/control_flow.lua) | `it.skip`/`it.only`/legacy skip and filtering |
| [`examples/runner_options.lua`](./examples/runner_options.lua) | CLI/programmatic runner options (`--list/--json/--seed/...`) |
| [`examples/custom_assertions.lua`](./examples/custom_assertions.lua) | Building custom assertions with `strict_eq`/`tohstring` |

Run any example with `lua examples/<name>.lua` (from the repo root).

---

## Organizing Tests

### Describe & It Blocks
Group test cases logically. Describe blocks can be nested seamlessly. `describe`/`it` register tests; execution happens at `cyl.report()`.

```lua
describe("authentication", function()
  describe("validation", function()
    it("accepts valid email addresses", function()
      expect.matches("a@b.com", "^[^@]+@[^@]+$")
    end)

    it("rejects missing @", function()
      expect.not_matches("invalid", "@")
    end)
  end)
end)
```

See: [`examples/basic.lua`](./examples/basic.lua)

### Parameterized Tests (Theory / Inline Data)
Use `cyl.theory(name, callback, ...)` with one `cyl.inline_data(...)` row per case. Every row runs as a separate test (later rows still run after a failure). Arguments preserve all Lua values, including `nil`.

```lua
cyl.theory("addition", function(a, b, expected)
  expect.equal(a + b, expected)
end,
  cyl.inline_data(1, 2, 3),
  cyl.inline_data(-1, 1, 0),
  cyl.inline_data(2.5, 0.5, 3.0))

cyl.theory("optional name", function(input, expected)
  expect.equal(input or "anonymous", expected)
end,
  cyl.inline_data(nil, "anonymous"),
  cyl.inline_data("Ada", "Ada"))
```

Behavior details:
- Test names include case number and formatted arguments.
- Invalid attributes / arity mismatches are reported as failed cases (other rows still run).
- On Lua 5.1 (no `debug.getinfo` param metadata), some arity mismatches surface when the callback detects them.

See: [`examples/parameterized.lua`](./examples/parameterized.lua)

### Lifecycle Hooks
Per-test hooks run around every `it` in the current scope (including nested scopes):

```lua
describe("database suite", function()
  local db
  cyl.before(function(name) db = connect_db(); db.current = name end)
  cyl.after(function() db:close() end)

  it("queries records", function()
    expect.exist(db)
    expect.type(db.current, "string")
  end)
end)
```

Order:
1. `before` hooks, outermost -> innermost
2. test
3. `after` hooks, innermost -> outermost

Per-test hook notes:
- Hooks in the same block run in registration order.
- Each hook receives the test name.
- Teardown hooks still run after setup/test failures.
- Use `cyl.cleanbefores(fn)` / `cyl.cleanafter(fn)` with the same function reference to remove a hook from the current block.

Suite hooks (`before_all` / `after_all`) run once per selected suite:

```lua
describe("database suite", function()
  local db
  cyl.before_all(function() db = connect_db() end)
  cyl.after_all(function() db:close() end)

  it("queries records", function() expect.exist(db:query("SELECT 1")) end)
  it("queries more", function() expect.exist(db:query("SELECT 2")) end)
end)
```

Suite hook notes:
- `before_all` runs outer-to-inner; `after_all` runs inner-to-outer.
- If `before_all` fails, the suite's tests are reported as skipped and its `after_all` still runs.
- Hook failures are reported as test failures without aborting unrelated tests.

See: [`examples/hooks.lua`](./examples/hooks.lua)

### Skipping and Focusing Tests
`it.skip(name, fn, reason?)` skips a test. `it.only(name, fn)` focuses tests (only focused tests run, except focused tests filtered out by `--filter`). Legacy `it(name, fn, false)` is still supported.

```lua
it("normal", function() expect.truthy(true) end)
it.skip("waiting on upstream", function() end, "upstream fix is pending")
it("legacy skip", function() end, false)

-- During local debugging:
-- it.only("investigate this case", function() ... end)
```

CLI examples:
```bash
lua tests.lua --filter="mocking"
lua tests.lua --list --filter="mocking"
```

See: [`examples/control_flow.lua`](./examples/control_flow.lua)

---

## Mocking (Moq-style)

Use `cyl.mock(name?)` to create a mock controller. Call methods on `mock.object`; configure behavior with `mock:setup(...)`; assert interactions with `mock:verify(...)`.

```lua
local m = cyl.mock('userRepo')

m:setup('find', 42):returns({id = 42, name = 'Ada'})
m:setup('save', cyl.is.any('table')):returns(true)
m:setup('delete'):throws('not allowed')
m:setup('compute', 3):calls(function(n) return n * n end)

local user = m.object.find(42)
expect.equal(user.name, 'Ada')
expect.truthy(m.object.save({id = 42}))
expect.equal(m.object.compute(3), 9)
expect.raises(function() m.object:delete() end, 'not allowed')

m:verify('find', 42):once()
m:verify('save', cyl.is.match(function(v) return v.id == 42 end)):called(1)
m:verify('missing'):never()
```

#### Setup

```lua
local m = cyl.mock('service')
m:setup('fetch', 1):returns({id = 1})        -- exact args
m:setup('fetch'):returns(nil)                 -- any args (fallback when placed earlier/later as needed)
m:setup('save'):with({id = 1}):returns(true)  -- explicit arg constraint
m:setup('ping'):throws('timeout')             -- raise error
m:setup('calc', 2):calls(function(n) return n * 10 end) -- delegate
```

Notes:
- `setup(name, ...)` constrains arguments; omit args to match any call. Use `:with(...)` to specify/override expected arguments (including zero-arg `:with()`).
- The last matching setup wins.
- Method-style calls like `obj:save(x)` are recorded as `save(x)` (the self argument is stripped when it is the mock object).
- `returns(...)` can return multiple values. `throws(message)` raises. `calls(fn)` delegates and returns its return values.

#### Verification

```lua
m:verify('save'):once()
m:verify('save', cyl.is.any('table')):called(1)
m:verify('ping'):never()
m:verify('save'):at_least(1)
m:verify('save'):at_most(2)
m:verify_no_other_calls('save') -- no calls to this method
```

- `verify(name, ...)` defaults to "any arguments" unless arguments/matchers are given.
- Chain `:once()`, `:never()`, `:called(n)`, `:times(n)`, `:at_least(n)`, `:at_most(n)`.

#### Matchers (`cyl.is`)

```lua
cyl.is.any()                 -- any value
cyl.is.any('number')         -- type check
cyl.is.value({a=1})          -- deep structural equality
cyl.is.match(function(v) return v > 0 end, 'positive')
cyl.is.contains('@')         -- plain string substring
cyl.is.nil_value()           -- nil
cyl.is.not_(nil)             -- negation (matcher or deep-equal value)
```

#### Inspection / reset

```lua
local calls = m:calls('save')   -- { {name=..., args=..., raw_args=...}, ... }
local all   = m:calls()         -- all calls
m:reset_calls()                 -- clear call history, keep setups
m:reset()                       -- clear calls and setups
```

See: [`examples/mocking.lua`](./examples/mocking.lua)

Tip: use mocks at module boundaries (DB, HTTP, filesystem, clock). For pure logic, prefer real inputs/outputs and assertions without mocks.

## Assertions Reference

| Matcher | Description |
| :--- | :--- |
| `expect.exist(v)` | Passes if `v` is not `nil`. |
| `expect.not_exist(v)` | Passes if `v` is specifically `nil`. |
| `expect.truthy(v)` | Passes if `v` is not `nil` and not `false`. |
| `expect.falsy(v)` | Passes if `v` is `nil` or `false`. |
| `expect.equal(actual, expected)` | Asserts deep structural equality, including matching metatables. |
| `expect.not_equal(a, b)` | Asserts that `a` and `b` structurally differ. |
| `expect.same(a, b)` | Asserts raw/reference equality (`rawequal`). |
| `expect.empty(v)` | Asserts that a string is empty or a table has no keys. |
| `expect.one_of(v, choices)` | Asserts structural equality with one value in a sequence. |
| `expect.instance_of(v, class)` | Checks a table/userdata metatable class, including table-based inheritance. |
| `expect.gte(a, b)` | Greater than or equal assertion. It passes when a is greater than or equal to b. |
| `expect.gt(a, b)` | Strict greater than assertion. It passes when a is greater than b. |
| `expect.lte(a, b)` | Less than or equal assertion. It passes when a is less than or equal to b. |
| `expect.lt(a, b)` | Strict less than assertion. It passes when a is less than b. |
| `expect.type(v, t)` | Checks type matches string `t` (e.g., `"table"`, `"number"`). |
| `expect.near(a, b, d)` | Asserts numbers `a` and `b` are within delta `d` (floats). |
| `expect.matches(s, pattern)` | Passes if string `s` matches the Lua pattern. |
| `expect.not_matches(s, pattern)` | Passes if string `s` does not match the Lua pattern. |
| `expect.contains(t, v)` | Checks if array `t` contains value `v` (tables compared by identity), or plain substring if `t` is a string. |
| `expect.not_contains(t, v)` | Passes if array `t` does not contain `v` (tables only). |
| `expect.length(v, n)` | Asserts that `#v == n` for strings or sequences. |
| `expect.raises(func, [msg])` | Asserts that `func` raises an error, optionally checking that the error message contains `msg`. |
| `expect.fail(func, [msg])` | Alias for `expect.raises()`. |
| `expect.not_fail(func)` | Passes if calling `func` executes cleanly. |

### Custom assertions

Use `expect.tohstring(v)` for readable values and `expect.strict_eq(actual, expected, name)` when you want a deep-equality check that returns `(ok, err)` instead of raising:

```lua
local function expect_even(n)
  if type(n) ~= "number" or n % 2 ~= 0 then
    error("expected an even number, got: " .. expect.tohstring(n), 2)
  end
end

local ok, err = expect.strict_eq(actual, expected, "payload")
if not ok then error(err, 2) end
```

See: [`examples/custom_assertions.lua`](./examples/custom_assertions.lua)

---

## Runner and Reporting

- `cyl.parseargs(arg_table?)` parses CLI flags (from `_G.arg` by default). Call it before `cyl.report()` so list/filter/json/seed/etc. take effect.
- `cyl.report()` executes the registered tests and prints output (human summary, list output, or JSON).
- `cyl.exit()` calls `report()` if needed, then exits with code `0` (all passed) or `1` (any failure). Use this in CI/scripts.

```lua
local cyl = require("checkyour")
cyl.parseargs()

-- register tests...

cyl.report() -- run + print summary
-- or:
-- cyl.exit() -- run + exit with pass/fail code
```

Output modes:
- Default: colored human-readable pass/skip/fail lines + per-suite totals + final summary.
- `--quiet`: dot-per-pass (failures/skips still detailed).
- `--verbose`: show every test line with duration.
- `--list`: discover selected tests without running hooks/callbacks.
- `--json`: emit one JSON object (`version`, `seed`, `listed`, `summary`, `tests[]`).

See: [`examples/runner_options.lua`](./examples/runner_options.lua)

## Configuration Flags

Pass configuration switches via environment variables or command-line flags. Flags require `cyl.parseargs()` and override environment variables.

| Environment Variable | CLI Flag | Description |
| :--- | :--- | :--- |
| `CYL_QUIET=true` | `--quiet` | Compact output: a dot per passing test; failures and skips remain detailed. |
| `CYL_VERBOSE=true` | `--verbose` | Prints every test and its duration, even in quiet mode. |
| `CYL_LIST=true` | `--list` | Lists selected tests without running hooks or test callbacks. |
| `CYL_FAIL_FAST=true` | `--fail-fast` | Stops after the first failure, runs teardown hooks, and reports remaining cases as skipped. |
| `CYL_STOP_ON_FAIL=true` | `--stop-on-fail` | Backward-compatible alias for fail-fast. |
| `CYL_FILTER="pattern"` | `--filter="pattern"` | Runs/lists only tests whose full name matches the Lua pattern. |
| `CYL_SEED=123` | `--seed=123` | Reproducibly shuffles tests within each suite using a private PRNG. |
| `CYL_JSON=true` | `--json` | Writes one JSON object with summary, statuses, durations, reasons, and errors. |
| `CYL_SHOW_TRACEBACK=false` | `--no-show-traceback` | Suppresses tracebacks on failures. |
| `CYL_SHOW_ERROR=false` | `--no-show-error` | Suppresses error messages on failures. |
| `CYL_UTF8TERM=false` | `--no-utf8term` | Uses `o` instead of `●` in quiet mode. |
| `CYL_COLOR=false` | `--color`, `--no-color` | Enables or disables ANSI color output. |

```bash
lua tests.lua --list
lua tests.lua --filter="user" --seed=123 --verbose
lua tests.lua --fail-fast
lua tests.lua --json > test-results.json
```

A seeded run preserves the same ordering for a fixed registered test tree and seed; it does not call `math.randomseed()` or change global random state. To turn off colors, set `cyl.color = false`.

---

## Compatibility Notes

The package has no runtime dependencies and supports Lua 5.1–5.4 and LuaJIT. Lua 5.1 does not expose a function's fixed parameter count through `debug.getinfo`; on that runtime, parameterized argument-count mismatches are reported when the callback itself detects them rather than by preflight validation.
