-- Skip, only, and filters.
-- Run: lua examples/control_flow.lua
-- Try: lua examples/control_flow.lua --filter="runs"
-- Try: lua examples/control_flow.lua --list

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/--no-color/etc

describe("control flow", function()
  it("runs normally", function()
    expect.truthy(true)
  end)

  it.skip("skipped with reason", function()
    error("not executed")
  end, "waiting on dependency")

  -- Legacy form still works:
  it("legacy skip", function()
    error("not executed")
  end, false)

  -- Uncomment to focus:
  -- it.only("focused", function() expect.truthy(true) end)
end)

cyl.report()
cyl.exit()
