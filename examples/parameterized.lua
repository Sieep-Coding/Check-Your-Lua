-- Parameterized tests with cyl.theory + cyl.inline_data.
-- Run: lua examples/parameterized.lua

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/--no-color/etc

describe("parameterized tests", function()
  cyl.theory("addition", function(a, b, expected)
    expect.equal(a + b, expected)
  end,
    cyl.inline_data(1, 2, 3),
    cyl.inline_data(-1, 1, 0),
    cyl.inline_data(2.5, 0.5, 3.0))

  -- nil and complex values are preserved
  cyl.theory("normalizes optional names", function(input, expected)
    local name = input or "anonymous"
    expect.equal(name, expected)
  end,
    cyl.inline_data(nil, "anonymous"),
    cyl.inline_data("Ada", "Ada"))

  -- each row is reported independently
  cyl.theory("table equality per case", function(actual, expected)
    expect.equal(actual, expected)
  end,
    cyl.inline_data({a = 1}, {a = 1}),
    cyl.inline_data({1, 2, 3}, {1, 2, 3}))
end)

cyl.report()
cyl.exit()
