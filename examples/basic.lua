-- Basic structure: describe/it/expect + report/exit.
-- Run: lua examples/basic.lua

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/etc from CLI

describe("math", function()
  it("adds numbers", function()
    expect.equal(1 + 2, 3)
  end)

  it("compares values", function()
    expect.not_equal("lua", "LuA")
    expect.truthy("non-empty strings are truthy")
    expect.falsy(nil)
  end)
end)

cyl.report()
cyl.exit() -- exit code 0 on success, 1 on failure
