-- Runner/reporting options (programmatic).
-- Run: lua examples/runner_options.lua
-- Try: lua examples/runner_options.lua --list
-- Try: lua examples/runner_options.lua --filter="math" --verbose
-- Try: lua examples/runner_options.lua --json
-- Try: lua examples/runner_options.lua --seed=123

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

-- CLI flags override env/defaults when parseargs() is called.
cyl.parseargs()

-- You can also set options in code (CLI flags parsed above take precedence
-- only for flags that were actually passed).
if cyl.filter == "" then
  -- cyl.filter = "math" -- uncomment to pre-filter
end

describe("math", function()
  it("adds", function() expect.equal(2 + 2, 4) end)
  it("multiplies", function() expect.equal(3 * 4, 12) end)
end)

describe("strings", function()
  it("concatenates", function() expect.equal("a" .. "b", "ab") end)
end)

-- report() runs the registered tests and prints summary / JSON / list output.
cyl.report()

-- exit() is optional for scripts; useful for CI (0 pass, 1 fail).
cyl.exit()
