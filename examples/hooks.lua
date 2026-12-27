-- Hooks: before/after (per test) and before_all/after_all (per suite).
-- Run: lua examples/hooks.lua

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/--no-color/etc

describe("database-like resource", function()
  local db = {}
  local opened = 0

  cyl.before_all(function()
    opened = opened + 1
    db.connected = true
    db.rows = {}
  end)

  cyl.after_all(function()
    db.connected = false
  end)

  cyl.before(function(name)
    -- runs before each test; receives test name
    db.rows[#db.rows + 1] = "setup:" .. name
  end)

  cyl.after(function()
    -- teardown still runs after a failing test
    db.last = "cleaned"
  end)

  it("sees suite setup once", function()
    expect.equal(opened, 1)
    expect.truthy(db.connected)
  end)

  it("runs per-test hooks for each test", function()
    expect.equal(opened, 1) -- before_all did not run again
    expect.length(db.rows, 2)
    expect.equal(db.last, "cleaned") -- from previous test's after()
  end)

  describe("nested scope", function()
    local nested_ready = false

    cyl.before_all(function() nested_ready = true end)
    cyl.after_all(function() nested_ready = false end)

    it("inherits parent hooks and adds nested hooks", function()
      expect.truthy(db.connected)
      expect.truthy(nested_ready)
    end)
  end)
end)

cyl.report()
cyl.exit()
