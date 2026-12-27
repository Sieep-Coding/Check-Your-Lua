-- Assertions overview.
-- Run: lua examples/assertions.lua

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/--no-color/etc

describe("assertions", function()
  it("equality and identity", function()
    expect.equal({a = {1, 2}}, {a = {1, 2}}) -- deep structural
    expect.not_equal({1}, {2})

    local t = {}
    expect.same(t, t) -- same reference
  end)

  it("truthiness, existence, and type", function()
    expect.truthy(0)      -- Lua: 0 is truthy
    expect.falsy(false)
    expect.exist("")
    expect.not_exist(nil)
    expect.type("Lua", "string")
  end)

  it("numbers and floating point", function()
    expect.gt(5, 1)
    expect.gte(5, 5)
    expect.lt(1, 2)
    expect.lte(2, 2)
    expect.near(0.1 + 0.2, 0.3, 1e-9)
  end)

  it("strings, tables, and collections", function()
    expect.matches("Lua 5.5", "^Lua %d")
    expect.not_matches("hello", "%d")
    expect.contains("hello world", "world")  -- plain substring
    expect.contains({"a", "b", "c"}, "b")
    expect.not_contains({"a", "b"}, "z")
    expect.length("abc", 3)
    expect.length({1, 2, 3}, 3)
    expect.empty("")
    expect.empty({})
    expect.one_of("b", {"a", "b", "c"})
  end)

  it("errors", function()
    expect.raises(function() error("boom") end, "boom")
    expect.fail(function() error("boom") end) -- alias
    expect.not_fail(function() return 42 end)
  end)

  it("class/instance checks", function()
    local Animal = {}
    Animal.__index = Animal
    local Dog = setmetatable({}, {__index = Animal})
    Dog.__index = Dog

    local d = setmetatable({}, Dog)
    expect.instance_of(d, Dog)
    expect.instance_of(d, Animal) -- inheritance via metatable __index
  end)
end)

cyl.report()
cyl.exit()
