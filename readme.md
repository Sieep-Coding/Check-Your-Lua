## Check Your Lua Quick Reference

**Latest version: 1.1.0** · Requires Lua 5.1 or newer · No dependencies

[Read the Full Guide](https://learn-lua-with-tests.vercel.app/check-your-lua/overview/) · [Quick Reference](https://learn-lua-with-tests.vercel.app/reference/quick-reference/)

[Check Your Lua](https://github.com/Sieep-Coding/Check-Your-Lua/) is a single-file Lua unit testing framework. Portable and easy to run. Available on [Luarocks.](https://learn-lua-with-tests.vercel.app/getting-started-with-lua/setup-check-your-lua/)


## What's New in 1.1.0

* **New assertions:** `raises`, `gt`, `gte`, `lt`, `lte`, `near`, `type`, `matches`, `not_matches`, `contains`, `not_contains` and `length`.
* **Predictable hook order:** nested `before()` hooks run parent first, and `after()` hooks run child first. If a teardown relied on the old order, check it after upgrading.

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

Run tests using the standard interpreter:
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

Hooks in the same block run in the order they were registered. Each hook receives the test name as its argument.

Use `cyl.cleanbefores(fn)` or `cyl.cleanafter(fn)` to remove a hook from the current block. Pass the same function you registered.

### Skipping Tests
Pass `false` as the third argument to `it()` to skip execution temporarily.

```lua
it("wip feature", function()
  expect.equal(1, 2)
end, false)
```

---

## Assertions Reference

| Matcher | Description |
| :--- | :--- |
| `expect.exist(v)` | Passes if `v` is not `nil`. |
| `expect.not_exist(v)` | Passes if `v` is specifically `nil`. |
| `expect.truthy(v)` | Passes if `v` is not `nil` and not `false`. |
| `expect.falsy(v)` | Passes if `v` is `nil` or `false`. |
| `expect.equal(actual, expected)` | Asserts deep structural equality, including matching metatables. |
| `expect.not_equal(a, b)` | Asserts that `a` and `b` structurally differ. |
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
| `CYL_QUIET=true` | `--quiet` | Compact output: a dot per passing or skipped test, full details for failures. |
| `CYL_STOP_ON_FAIL=true` | `--stop-on-fail` | Aborts the run on the first failure. |
| `CYL_FILTER="pattern"` | `--filter="pattern"` | Runs only tests whose full name matches the Lua pattern. |
| `CYL_SHOW_TRACEBACK=false` | `--no-show-traceback` | Suppresses tracebacks on failures. |
| `CYL_SHOW_ERROR=false` | `--no-show-error` | Suppresses error messages on failures. |
| `CYL_UTF8TERM=false` | `--no-utf8term` | Uses `o` instead of `●` in quiet mode. |

```bash
# Examples:
CYL_QUIET=true lua tests.lua
lua tests.lua --filter="user" --stop-on-fail
```

To turn off colors, set `cyl.color = false` in your test file.

---

## Known Issues in 1.1.0

* `--no-color` and `CYL_COLOR=false` have no effect. Use `cyl.color = false`.
* `--stop-on-fail` exits without running `after` hooks or printing the final report.
* An error inside a hook stops the whole run.
* `near`, `gt`, `gte`, `lt` and `lte` pass when given NaN.