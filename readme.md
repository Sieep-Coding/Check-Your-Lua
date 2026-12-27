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

---

## Organizing Tests

### Describe & It Blocks
Group test cases logically. Describe blocks can be nested seamlessly.

```lua
describe("authentication", function()
  describe("validation", function()
    it("accepts valid email addresses", function()
      -- Assertions here
    end)
  end)
end)
```

### Parameterized Tests (Theory / Inline Data)
Use `cyl.theory(name, callback, ...)` with one `cyl.inline_data(...)` attribute per row. Every row runs as a separate test, so failures do not prevent later data rows from running. Arguments support all Lua values, including `nil` and multiple return positions.

```lua
cyl.theory("addition", function(a, b, expected)
  expect.equal(a + b, expected)
end,
  cyl.inline_data(1, 2, 3),
  cyl.inline_data(-1, 1, 0),
  cyl.inline_data(2.5, 0.5, 3))
```

Output includes the case number and formatted arguments. Non-`inline_data` attributes and argument-count mismatches are reported as failed cases; other rows continue. On Lua versions that expose function parameter metadata, fixed-arity mismatches are detected before calling the test function.

### Lifecycle Hooks
Run setup or teardown logic before and after every `it` block within the current scope.

```lua
describe("database suite", function()
  local db
  cyl.before(function() db = connect_db() end)
  cyl.after(function() db:close() end)

  it("queries records", function() expect.exist(db) end)
end)
```

Hooks also apply to nested `describe()` blocks, and run in this order:

1. `before` hooks, from the outermost block to the innermost
2. The test
3. `after` hooks, from the innermost block to the outermost

Per-test hooks in the same block run in registration order. Each receives the test name. Teardown hooks still run after setup or test failures.

`cyl.before_all(fn)` and `cyl.after_all(fn)` run once per selected suite, outer-to-inner for setup and inner-to-outer for teardown. If a `before_all` hook fails, its suite's tests are reported as skipped, and that suite's `after_all` cleanup still runs. Hook failures are reported independently.

```lua
describe("database suite", function()
  local db
  cyl.before_all(function() db = connect_db() end)
  cyl.after_all(function() db:close() end)
  it("queries records", function() expect.exist(db) end)
end)
```

Use `cyl.cleanbefores(fn)` or `cyl.cleanafter(fn)` to remove a per-test hook from the current block. Pass the same function you registered.

### Skipping and Focusing Tests
`it.skip(name, fn, reason)` skips a test and reports its optional reason. The existing `it(name, fn, false)` form remains supported. `it.only(name, fn)` runs focused tests instead of ordinary tests; filters still apply, and non-focused matching tests are reported as skipped.

```lua
it.skip("waiting on upstream", function() end, "upstream fix is pending")
it.only("critical regression", function() expect.truthy(fix_is_present()) end)
```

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

Notes:
- `setup(name, ...)` constrains arguments; omit args to match any call. Use `:with(...)` to specify/override expected arguments.
- The last matching setup wins.
- Method-style calls like `obj:save(x)` are recorded as `save(x)` (the self argument is stripped when it is the mock object).
- `returns(...)` can return multiple values. `throws(message)` raises. `calls(fn)` delegates to a function.
- `verify(name, ...)` defaults to "any arguments" unless arguments/matchers are given. Chain `:once()`, `:never()`, `:called(n)`, `:times(n)`, `:at_least(n)`, `:at_most(n)`.
- `cyl.is` matchers: `any(type?)`, `value(expected)`, `match(predicate, label?)`, `contains(text)`, `nil_value()`, `not_(expected)`.
- Inspect/reset: `mock:calls(name?)`, `mock:reset_calls()`, `mock:reset()`, `mock:verify_no_other_calls(name?)`.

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

For custom assertions, `expect.strict_eq(a, b, name)` returns `true`, or `false` and a message, without raising. `expect.tohstring(v)` formats a value with non-printable bytes escaped.

---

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
