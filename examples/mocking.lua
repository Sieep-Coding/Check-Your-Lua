-- Moq-style mocking: setup, returns/throws/calls, matchers, verify.
-- Run: lua examples/mocking.lua

package.path = "./?.lua;" .. package.path
local cyl = require("checkyour")
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs() -- enables --filter/--list/--json/--no-color/etc

describe("mocking examples", function()
  it("stubs return values (Moq Setup/Returns)", function()
    local repo = cyl.mock("repo")
    repo:setup("find", 42):returns({id = 42, name = "Ada"})
    repo:setup("find", 99):returns(nil)

    expect.equal(repo.object.find(42).name, "Ada")
    expect.not_exist(repo.object.find(99))
  end)

  it("matches arguments with matchers (Moq It.IsAny/It.Is)", function()
    local mailer = cyl.mock("mailer")
    mailer:setup("send", cyl.is.any("string"), cyl.is.contains("@"))
      :returns(true)

    local ok = mailer.object.send("hello", "ada@example.com")
    expect.truthy(ok)

    -- no setup matched => default nil return
    expect.not_exist(mailer.object.send("hello", "not-an-email"))
  end)

  it("stubs exceptions (Moq Setup/Throws)", function()
    local api = cyl.mock("api")
    api:setup("boom bang"):throws("network down")
    expect.raises(function() api.object.boom() end, "network down")
  end)

  it("verifies calls (Moq Verify/Times)", function()
    local svc = cyl.mock("svc")
    svc.object:save({id = 1})
    svc.object:save({id = 2})
    svc.object:ping()

    svc:verify("save"):called(2)       -- exactly 2
    svc:verify("save"):at_least(1)
    svc:verify("save"):at_most(2)
    svc:verify("ping"):once()
    svc:verify("missing"):never()

    -- argument-specific verification
    svc:verify("save", cyl.is.match(function(v) return v.id == 1 end)):once()
  end)

  it("throws or delegates to a callback", function()
    local api = cyl.mock("api")
    api:setup("boom"):throws("network down")
    api:setup("square", cyl.is.any("number")):calls(function(n) return n * n end)

    expect.raises(function() api.object.boom() end, "network down")
    expect.equal(api.object.square(9), 81)
  end)

  it("inspects and resets recorded calls", function()
    local m = cyl.mock()
    m:setup("now"):returns(123)

    m.object.now()
    m.object.log("hello")

    local calls = m:calls("log")
    expect.length(calls, 1)
    expect.equal(calls[1].args[1], "hello")

    m:reset_calls()            -- keeps setups
    expect.length(m:calls(), 0)
    expect.equal(m.object.now(), 123)

    m:reset()                  -- clears setups too
    expect.not_exist(m.object.now())
  end)
end)

cyl.report()
cyl.exit()
