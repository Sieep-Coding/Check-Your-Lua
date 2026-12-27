-- Basic structure: describe/it/expect + report/exit.
-- Run: lua examples/basic.lua

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/etc from CLI

local helper_for_functions_as_returns = function()
  return function() return 42 end
end

local inline_data_usage = {
  {1, 2, 3},
  {-1, 1, 0},
  {2.5, 0.5, 3.0},
  {0, 0, 0},
}

--TODO: refactor into a separate file for math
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

describe("functions", function()
  it("accepts functions as arguments", function()
    local function minus(a,b)return a-b end
    expect.equal(minus(5, 3), 2)
  end)
  it("accepts anonymous functions as arguments", function()
    expect.not_equal((function() return 1 end)(), (function() return 2 end)())
  end)
  it("accepts functions as returns", function()
    expect.equal(helper_for_functions_as_returns()(), 42)
  end)
end)

--TODO: refactor into a separate file for strings
describe("strings", function()
  it("concatenates strings", function()
    expect.equal("hello " .. "world", "hello world")
  end)
  it("finds substrings", function()
    expect.truthy(string.find("hello world", "world"))
  end)
  it("matches patterns", function()
    expect.truthy(string.match("hello world", "h%a+"))
  end)
end)

--TODO: refactor into a separate file for tables
describe("tables", function()
  it("does deep equality checks", function()
    expect.equal({1, 2, 3}, {1, 2, 3})
    expect.not_equal({1, 2, 3}, {3, 2, 1})
    expect.equal({a = 1, b = {c = 2}}, {a = 1, b = {c = 2}})
  end)

  it("accepts inline data for parameterized tests", function()
    for _, data in ipairs(inline_data_usage) do
      local a, b, expected = table.unpack(data)
      expect.equal(a + b, expected)
    end
  end)

  it("manipulates table contents", function()
    local t = {1, 2, 3}
    table.insert(t, 4)
    expect.equal(#t, 4)
    table.remove(t)
    expect.equal(#t, 3)
    table.sort(t, function(a, b) return a > b end)
    expect.equal(t, {3, 2, 1})
  end)

  --subset allows for partial table comparisons, accepts 3 arguments (table, key, value)
  it("does subset checks", function()
    local table1 = {a = 0, b = 1, c = 2}
    expect.subset(table1, "a", 0)
    expect.subset(table1, "b", 1)
    expect.subset(table1, "c", table1.c)
    expect.not_subset(table1, "a", table1.a + 1)
  end)
end)

cyl.report()
cyl.exit() -- exit code 0 on success, 1 on failure
