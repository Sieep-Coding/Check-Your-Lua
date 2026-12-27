
local cyl = require('checkyour')
local describe, it, expect = cyl.describe, cyl.it, cyl.expect

cyl.parseargs()

-- Hooks
describe("hooks", function()
    local flag = false
    local order = {}

    cyl.before(function()
        flag = true
        table.insert(order, "before")
    end)

    cyl.after(function()
        flag = false
        table.insert(order, "after")
    end)

    assert(not flag)

    it("before sets flag", function()
        assert(flag)
        expect.equal(order[#order], "before")
    end)

    assert(not flag)

    it("after resets flag between tests", function()
        assert(flag)
        expect.equal(order[#order], "before")
    end)
end)

-- Skip
describe("skip", function()
    it("this test runs", function()
        expect.truthy(true)
    end)

    it("this test is skipped", function()
        assert(false, "should never run")
    end, false)

    it("enabled=true explicitly runs", function()
        expect.truthy(true)
    end, true)
end)

-- Equality
describe("expect.equal and expect.not_equal", function()
    it("compares numbers", function()
        expect.equal(1, 1)
        expect.not_equal(1, 2)
    end)

    it("compares strings", function()
        expect.equal("lua", "lua")
        expect.not_equal("hello", "world")
    end)

    it("compares booleans", function()
        expect.equal(true, true)
        expect.equal(false, false)
        expect.not_equal(true, false)
    end)

    it("deep-compares flat tables", function()
        expect.equal({1, 2, 3}, {1, 2, 3})
        expect.not_equal({1, 2}, {1, 3})
    end)

    it("deep-compares nested tables", function()
        expect.equal({a = {b = 1}}, {a = {b = 1}})
        expect.not_equal({a = {b = 1}}, {a = {b = 2}})
    end)

    it("deep-compares mixed key tables", function()
        expect.equal(
            {name = "Ada", age = 36},
            {name = "Ada", age = 36}
        )
    end)
end)

-- Truthiness
describe("expect.truthy and expect.falsy", function()
    it("truthy values", function()
        expect.truthy(true)
        expect.truthy(1)
        expect.truthy(0)
        expect.truthy("")
        expect.truthy({})
        expect.truthy(1.23)
        expect.truthy("non-empty")
    end)

    it("falsy values", function()
        expect.falsy(false)
        expect.falsy(nil)
    end)
end)

-- Existence
describe("expect.exist and expect.not_exist", function()
    it("exist passes for non-nil", function()
        expect.exist(0)
        expect.exist(false)
        expect.exist("")
        expect.exist({})
        expect.exist(function() end)
    end)

    it("not_exist passes only for nil", function()
        expect.not_exist(nil)

        local t = {}
        expect.not_exist(t.missing_key)
    end)
end)

-- Errors
describe("expect.fail and expect.not_fail", function()
    it("fail catches errors", function()
        expect.fail(function()
            error("boom")
        end)

        expect.fail(function()
            error()
        end)
    end)

    it("fail matches a substring", function()
        expect.fail(function()
            error("something went wrong")
        end, "went wrong")
    end)

    it("not_fail passes for clean functions", function()
        expect.not_fail(function() end)
        expect.not_fail(function()
            return 42
        end)
    end)

    it("fail catches runtime errors", function()
        expect.fail(function()
            local t = nil
            return t.field
        end)
    end)
end)

-- Types
describe("expect.type", function()
    it("identifies primitive types", function()
        expect.type(42, "number")
        expect.type(3.14, "number")
        expect.type("hello", "string")
        expect.type(true, "boolean")
        expect.type(false, "boolean")
        expect.type(nil, "nil")
        expect.type({}, "table")
        expect.type(print, "function")
        expect.type(function() end, "function")
    end)

    it("identifies coroutines as thread", function()
        local co = coroutine.create(function() end)
        expect.type(co, "thread")
    end)
end)

-- Near
describe("expect.near", function()
    it("passes within default delta", function()
        expect.near(1.0, 1.0)
        expect.near(0.1 + 0.2, 0.3, 1e-9)
    end)

    it("passes with custom delta", function()
        expect.near(10, 10.5, 1.0)
        expect.near(math.pi, 3.14, 0.01)
    end)

    it("fails when values exceed delta", function()
        expect.fail(function()
            expect.near(1.0, 2.0, 0.5)
        end)
    end)
end)

-- Patterns
describe("expect.matches and expect.not_matches", function()
    it("matches digit patterns", function()
        expect.matches("hello123", "%d+")
    end)

    it("matches start anchors", function()
        expect.matches("Lua 5.5", "^Lua")
    end)

    it("does not match absent patterns", function()
        expect.not_matches("hello", "%d+")
    end)

    it("matches date patterns", function()
        expect.matches(
            "2024-05-17",
            "%d%d%d%d%-%d%d%-%d%d"
        )
    end)

    it("fails when a string does not match", function()
        expect.fail(function()
            expect.matches("abc", "%d+")
        end)
    end)
end)

-- Contains
describe("expect.contains and expect.not_contains", function()
    it("finds values in sequence tables", function()
        expect.contains({1, 2, 3}, 2)
        expect.contains({"a", "b", "c"}, "b")
    end)

    it("does not contain absent values", function()
        expect.not_contains({1, 2, 3}, 99)
    end)

    it("finds substrings", function()
        expect.contains("hello world", "world")
        expect.contains("Lua 5.5", "5.5")
    end)

    it("fails when a table value is missing", function()
        expect.fail(function()
            expect.contains({1, 2, 3}, 99)
        end)
    end)
end)

-- Length
describe("expect.length", function()
    it("checks string length", function()
        expect.length("Lua", 3)
        expect.length("", 0)
        expect.length("Hello, World!", 13)
    end)

    it("checks table sequence length", function()
        expect.length({}, 0)
        expect.length({1, 2, 3}, 3)
        expect.length({"a", "b"}, 2)
    end)

    it("fails on incorrect length", function()
        expect.fail(function()
            expect.length("abc", 5)
        end)
    end)
end)

-- Strict equality
describe("expect.strict_eq", function()
    it("returns true for equal primitives", function()
        local ok = expect.strict_eq(1, 1)
        expect.truthy(ok)
    end)

    it("returns false for mismatched types", function()
        local ok, msg = expect.strict_eq(1, "1")

        expect.falsy(ok)
        expect.exist(msg)
        expect.matches(msg, "mismatch")
    end)

    it("returns false with path hint for nested mismatch", function()
        local ok, msg = expect.strict_eq(
            {a = {b = 1}},
            {a = {b = 2}}
        )

        expect.falsy(ok)
        expect.matches(msg, "a%.b")
    end)
end)

-- Nested describes
describe("nested describe blocks", function()
    describe("inner level one", function()
        it("runs inside nested block", function()
            expect.truthy(true)
        end)

        describe("inner level two", function()
            it("runs inside doubly-nested block", function()
                expect.equal(1 + 1, 2)
            end)
        end)
    end)
end)

-- Hook cleanup
describe("cleanbefores and cleanafter", function()
    local calls = {}

    local function hook(name)
        calls[name] = true
    end

    cyl.before(hook)

    it("hook fires before this test", function()
        expect.truthy(calls["hook fires before this test"])
    end)

    cyl.cleanbefores(hook)

    it("hook is removed after cleanbefores", function()
        expect.not_exist(calls["hook is removed after cleanbefores"])
    end)
end)

-- Parameterized tests
describe("theory and inline_data", function()
    it("runs each row independently with mixed and nil arguments", function()
        local original_it = cyl.it
        local cases = {}
        cyl.it = function(name, callback, enabled)
            cases[#cases + 1] = {name = name, callback = callback, enabled = enabled}
        end

        cyl.theory("preserves arguments", function(a, b, expected)
            expect.equal(a, expected)
            expect.equal(b, nil)
        end,
            cyl.inline_data("text", nil, "text"),
            cyl.inline_data(false, nil, false),
            cyl.inline_data({value = 1}, nil, {value = 1}))

        cyl.theory("accepts zero arguments", function()
            expect.truthy(true)
        end, cyl.inline_data())

        cyl.it = original_it
        expect.equal(#cases, 4)
        expect.matches(cases[1].name, "case 1")
        expect.matches(cases[1].name, '"text"')
        for _, case in ipairs(cases) do
            local ok, err = pcall(case.callback)
            expect.truthy(ok, tostring(err))
        end
    end)

    it("reports malformed attributes and argument mismatches clearly", function()
        local original_it = cyl.it
        local cases = {}
        cyl.it = function(name, callback)
            cases[#cases + 1] = {name = name, callback = callback}
        end

        cyl.theory("invalid row", function() end, {})
        cyl.theory("wrong arity", function(a, b)
            if b == nil then error("argument count mismatch: missing second argument") end
        end, cyl.inline_data(1))
        cyl.theory("empty rows", function() end)
        cyl.it = original_it

        expect.equal(#cases, 3)
        local ok, err = pcall(cases[1].callback)
        expect.falsy(ok)
        expect.matches(tostring(err), "invalid theory attribute")
        ok, err = pcall(cases[2].callback)
        expect.falsy(ok)
        expect.matches(tostring(err), "argument count mismatch")
        ok, err = pcall(cases[3].callback)
        expect.falsy(ok)
        expect.matches(tostring(err), "requires at least one")
    end)

    it("validates test definitions and hooks", function()
        expect.raises(function() cyl.theory("name", false) end, "callback must be a function")
        expect.raises(function() cyl.theory(false, function() end) end, "name must be a string")
        expect.raises(function() cyl.before(false) end, "callback must be a function")
        expect.raises(function() cyl.after(false) end, "callback must be a function")
    end)

    it("preserves and toggles the color setting", function()
        local original = cyl.color
        expect.raises(function() cyl.parseargs("not an argument array") end, "array-like table")
        cyl.parseargs({"--no-color"})
        expect.falsy(cyl.color)
        cyl.parseargs({"--color"})
        expect.truthy(cyl.color)
        cyl.color = original
    end)
end)

-- Assertion edge cases
describe("assertion edge cases", function()
    it("compares cyclic tables without recursing forever", function()
        local left, right = {}, {}
        left.self = left
        right.self = right
        expect.equal(left, right)
        right.value = true
        expect.not_equal(left, right)
    end)

    it("rejects NaN, invalid near deltas, and invalid lengths", function()
        local nan = 0 / 0
        expect.raises(function() expect.gt(nan, 1) end, "NaN")
        expect.raises(function() expect.near(1, 1, -1) end, "delta")
        expect.raises(function() expect.near(math.huge, math.huge) end, "finite")
        expect.raises(function() expect.length({}, -1) end, "non-negative integer")
        expect.raises(function() expect.length(false, 0) end, "table or string")
    end)
end)

-- Suite lifecycle hooks
describe("before_all and after_all", function()
    local outer_before, outer_after = 0, 0
    local inner_before, inner_after = 0, 0

    cyl.before_all(function() outer_before = outer_before + 1 end)
    cyl.after_all(function() outer_after = outer_after + 1 end)

    it("runs outer before_all once", function()
        expect.equal(outer_before, 1)
        expect.equal(outer_after, 0)
    end)

    describe("nested suite", function()
        cyl.before_all(function() inner_before = inner_before + 1 end)
        cyl.after_all(function() inner_after = inner_after + 1 end)

        it("runs nested hooks once", function()
            expect.equal(outer_before, 1)
            expect.equal(inner_before, 1)
            expect.equal(inner_after, 0)
        end)
    end)

    it("runs parent teardown after its tests", function()
        expect.equal(outer_before, 1)
        expect.equal(outer_after, 0)
    end)
end)

-- Version
describe("version", function()
    it("cyl.version is the current semver string", function()
        expect.type(cyl.version, "string")
        expect.equal(cyl.version, "1.4.0")
        expect.matches(cyl.version, "^%d+%.%d+%.%d+$")
    end)
end)

-- Time
describe("cyl.seconds", function()
    it("returns a number", function()
        expect.type(cyl.seconds(), "number")
    end)

    it("is monotonically non-decreasing", function()
        local t1 = cyl.seconds()
        local t2 = cyl.seconds()

        expect.truthy(t2 >= t1)
    end)
end)

-- Mocking (Moq-style)
describe("mocking", function()
    it("returns configured values for matching calls", function()
        local m = cyl.mock('calc')
        m:setup('add', 2, 3):returns(5)
        m:setup('greet', 'Ada'):returns('hi Ada')

        expect.equal(m.object.add(2, 3), 5)
        expect.equal(m.object.greet('Ada'), 'hi Ada')
        expect.not_exist(m.object.missing(1))
    end)

    it("matches method-style calls by stripping self", function()
        local m = cyl.mock('svc')
        m:setup('save', 'x'):returns(true)

        local ok = m.object:save('x')

        expect.truthy(ok)
        m:verify('save', 'x'):once()
    end)

    it("uses the last matching setup", function()
        local m = cyl.mock()
        m:setup('value'):returns(1)
        m:setup('value'):returns(2)

        expect.equal(m.object.value(), 2)
    end)

    it("supports throws and callback calls", function()
        local m = cyl.mock()
        m:setup('boom'):throws('nope')
        m:setup('compute', 4):calls(function(n) return n * n, n end)

        expect.raises(function() m.object.boom() end, 'nope')
        local a, b = m.object.compute(4)
        expect.equal(a, 16)
        expect.equal(b, 4)
    end)

    it("supports argument matchers", function()
        local m = cyl.mock()
        m:setup('f', cyl.is.any('number'), cyl.is.contains('lo')):returns('matched')
        m:setup('g', cyl.is.match(function(v) return v % 2 == 0 end, 'even')):returns(true)
        m:setup('h', cyl.is.not_(nil)):returns('not-nil')
        m:setup('nilarg', cyl.is.nil_value()):returns('nil')

        expect.equal(m.object.f(99, 'hello'), 'matched')
        expect.equal(m.object.g(10), true)
        expect.equal(m.object.h(false), 'not-nil')
        expect.equal(m.object.nilarg(nil), 'nil')
        expect.not_exist(m.object.f('x', 'hello'))
    end)

    it("verifies call counts and arguments", function()
        local m = cyl.mock()
        m.object.ping(1)
        m.object.ping(2)
        m.object.other()

        m:verify('ping'):called(2)
        m:verify('ping'):times(2)
        m:verify('ping', 1):once()
        m:verify('ping', 2):at_least(1)
        m:verify('ping', 2):at_most(1)
        m:verify('missing'):never()
        m:verify('other'):called()

        expect.raises(function() m:verify('ping', 1):never() end, 'expected')
        expect.raises(function() m:verify('ping'):called(3) end, 'got 2')
    end)

    it("inspects and resets calls", function()
        local m = cyl.mock()
        m:setup('x'):returns(1)
        m.object.x()
        m.object.y(7)

        local all = m:calls()
        local y = m:calls('y')
        expect.length(all, 2)
        expect.length(y, 1)
        expect.equal(y[1].name, 'y')
        expect.equal(y[1].args[1], 7)

        m:reset_calls()
        expect.length(m:calls(), 0)
        expect.equal(m.object.x(), 1) -- setup remains

        m:reset()
        expect.not_exist(m.object.x())
        expect.length(m:calls(), 1) -- call recorded after reset, but no setup
    end)

    it("verifies no other calls", function()
        local m = cyl.mock()
        m.object.a()
        expect.raises(function() m:verify_no_other_calls() end, 'expected no calls')
        expect.raises(function() m:verify_no_other_calls('a') end, 'expected no calls')
        m:verify_no_other_calls('b')
    end)

    it("validates mock API usage", function()
        local m = cyl.mock()
        expect.raises(function() m:setup(1) end, 'method name must be a string')
        expect.raises(function() m:verify(1) end, 'method name must be a string')
        expect.raises(function() m:calls(1) end, 'method name must be a string')
        expect.raises(function() cyl.is.any(1) end, 'type name must be a string')
        expect.raises(function() cyl.is.match('x') end, 'predicate must be a function')
        expect.raises(function() cyl.is.contains(1) end, 'text must be a string')
    end)
end)

-- Real-world patterns
describe("real-world patterns", function()
    it("arithmetic identities", function()
        expect.equal(1 + 1, 2)
        expect.equal(3 * 3, 9)
        expect.equal(10 - 5, 5)
        expect.near(10 / 3, 3.333, 0.001)
        expect.equal(math.floor(10 / 3), 3)
        expect.equal(10 % 3, 1)
    end)

    it("string building with table.concat", function()
        local parts = {}

        for i = 1, 5 do
            parts[i] = tostring(i)
        end

        expect.equal(table.concat(parts, "-"), "1-2-3-4-5")
    end)

    it("table as a record", function()
        local person = {
            name = "Alice",
            age = 25,
            active = true
        }

        expect.equal(person.name, "Alice")
        expect.equal(person.age, 25)
        expect.truthy(person.active)
        expect.not_exist(person.email)
    end)

    it("nil removal from tables", function()
        local t = {a = 1, b = 2, c = 3}
        t.b = nil

        expect.not_exist(t.b)

        local count = 0

        for _ in pairs(t) do
            count = count + 1
        end

        expect.equal(count, 2)
    end)

    it("multiple return values", function()
        local function minmax(a, b)
            if a < b then
                return a, b
            else
                return b, a
            end
        end

        local lo, hi = minmax(7, 3)

        expect.equal(lo, 3)
        expect.equal(hi, 7)
    end)

    it("closure captures upvalue", function()
        local function counter()
            local n = 0

            return function()
                n = n + 1
                return n
            end
        end

        local inc = counter()

        expect.equal(inc(), 1)
        expect.equal(inc(), 2)
        expect.equal(inc(), 3)
    end)

    it("pcall returns status and error", function()
        local ok, err = pcall(function()
            error("oops")
        end)

        expect.falsy(ok)
        expect.matches(tostring(err), "oops")
    end)
end)

cyl.report()
cyl.exit()