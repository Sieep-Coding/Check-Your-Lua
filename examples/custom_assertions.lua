-- Extending assertions with expect.strict_eq / expect.tohstring.
-- Run: lua examples/custom_assertions.lua

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/--no-color/etc

-- Example: a reusable custom assertion that returns a clear failure message.
local function expect_even(n)
  if type(n) ~= "number" or n % 2 ~= 0 then
    error("expected an even number, got: " .. expect.tohstring(n), 2)
  end
end

-- Example: compose with strict_eq when you want a boolean+message check.
local function expect_same_shape(actual, expected)
  local ok, err = expect.strict_eq(actual, expected, "shape")
  if not ok then
    error(err, 2)
  end
end

describe("custom assertions", function()
  it("uses a simple custom assertion", function()
    expect_even(4)
    expect.raises(function() expect_even(3) end, "expected an even number")
  end)

  it("uses strict_eq for deep checks without throwing directly", function()
    local ok, err = expect.strict_eq({x = 1}, {x = 2}, "point")
    expect.falsy(ok)
    expect.matches(err, "point%.x")

    expect_same_shape({name = "Ada", tags = {"lua"}}, {name = "Ada", tags = {"lua"}})
  end)

  it("formats values with tohstring", function()
    local s = expect.tohstring("hi\nthere")
    expect.type(s, "string")
    expect.contains(s, "hi")
  end)
end)

cyl.report()
cyl.exit()
