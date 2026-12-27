-- Isolated regression checks for runner modes that affect the whole registry.
local function new_framework()
  package.loaded.checkyour = nil
  local cyl = require('checkyour')
  cyl.color = false
  return cyl
end

local function capture_report(cyl)
  local chunks = {}
  local original_write = io.write
  io.write = function(...)
    for i = 1, select('#', ...) do chunks[#chunks + 1] = tostring(select(i, ...)) end
    return true
  end
  local ok, err = pcall(cyl.report)
  io.write = original_write
  assert(ok, err)
  return table.concat(chunks)
end

-- Focused tests override ordinary tests, while explicit skips retain reasons.
do
  local cyl = new_framework()
  local regular, focused, skipped = false, false, false
  cyl.describe('focus suite', function()
    cyl.before_all(function() end)
    cyl.it('ordinary test', function() regular = true end)
    cyl.it.only('focused test', function() focused = true end)
    cyl.it.skip('pending test', function() skipped = true end, 'waiting for the API')
  end)
  local output = capture_report(cyl)
  assert(focused and not regular and not skipped)
  assert(output:find('ordinary test', 1, true))
  assert(output:find('not focused', 1, true))
  assert(output:find('waiting for the API', 1, true))
  assert(output:find('1 passed / 2 skipped / 0 failed', 1, true))
end

-- Filtering still applies to focused tests and does not execute other tests.
do
  local cyl = new_framework()
  cyl.filter = 'selected'
  local selected, other = false, false
  cyl.describe('filtered focus', function()
    cyl.it.only('selected case', function() selected = true end)
    cyl.it('other case', function() other = true end)
  end)
  local output = capture_report(cyl)
  assert(selected and not other)
  assert(output:find('selected case', 1, true))
  assert(not output:find('other case', 1, true))
end

-- before_all/after_all nest correctly and are resilient to setup failures.
do
  local cyl = new_framework()
  local events = {}
  cyl.describe('outer', function()
    cyl.before_all(function() events[#events + 1] = 'outer before' end)
    cyl.after_all(function() events[#events + 1] = 'outer after' end)
    cyl.it('first', function() events[#events + 1] = 'outer test' end)
    cyl.describe('inner', function()
      cyl.before_all(function() events[#events + 1] = 'inner before' end)
      cyl.after_all(function() events[#events + 1] = 'inner after' end)
      cyl.it('nested', function() events[#events + 1] = 'inner test' end)
    end)
  end)
  capture_report(cyl)
  assert(table.concat(events, '|') ==
    'outer before|outer test|inner before|inner test|inner after|outer after')
end

do
  local cyl = new_framework()
  local teardown, test_ran = false, false
  cyl.describe('broken suite setup', function()
    cyl.before_all(function() error('suite setup boom') end)
    cyl.after_all(function() teardown = true end)
    cyl.it('blocked test', function() test_ran = true end)
  end)
  local output = capture_report(cyl)
  assert(teardown and not test_ran)
  assert(output:find('before_all hook failed', 1, true))
  assert(output:find('suite setup boom', 1, true))
end

do
  local cyl = new_framework()
  cyl.describe('broken suite teardown', function()
    cyl.after_all(function() error('suite teardown boom') end)
    cyl.it('runs before teardown', function() end)
  end)
  local output = capture_report(cyl)
  assert(output:find('[after_all]', 1, true))
  assert(output:find('suite teardown boom', 1, true))
  assert(output:find('1 passed / 0 skipped / 1 failed', 1, true))
end

-- New CLI flags parse their values and seed validation is explicit.
do
  local cyl = new_framework()
  cyl.parseargs({'--verbose', '--list', '--fail-fast', '--seed=9182', '--json', '--no-color'})
  assert(cyl.verbose and cyl.list and cyl.fail_fast and cyl.json and not cyl.color)
  assert(cyl.seed == 9182)
  assert(not pcall(cyl.parseargs, {'--seed=1.5'}))
end

-- Invalid filters are reported without running any tests.
do
  local cyl = new_framework()
  cyl.filter = '['
  local called = false
  cyl.describe('bad filter', function()
    cyl.it('must not execute', function() called = true end)
  end)
  local output = capture_report(cyl)
  assert(not called)
  assert(output:find('invalid filter pattern', 1, true))
  assert(output:find('0 passed / 0 skipped / 1 failed', 1, true))
end

-- List mode discovers tests without running setup or test callbacks.
do
  local cyl = new_framework()
  cyl.list = true
  local called = false
  cyl.describe('listed suite', function()
    cyl.before_all(function() called = true end)
    cyl.it('visible test', function() called = true end)
  end)
  local output = capture_report(cyl)
  assert(not called)
  assert(output:find('[LIST] listed suite | visible test', 1, true))
  assert(output:find('1 test(s) listed', 1, true))
end

-- Verbose mode overrides quiet dots and keeps case durations visible.
do
  local cyl = new_framework()
  cyl.quiet, cyl.verbose = true, true
  cyl.describe('verbose suite', function()
    cyl.it('timed test', function() end)
  end)
  local output = capture_report(cyl)
  assert(output:find('[PASS] verbose suite | timed test', 1, true))
  assert(output:find('s)', 1, true))
end

-- Seeded ordering is deterministic and does not alter math.random's global state.
do
  local function order_for(seed)
    local cyl = new_framework()
    cyl.seed = seed
    local order = {}
    cyl.describe('seeded suite', function()
      for i = 1, 12 do
        cyl.it('case ' .. i, function() order[#order + 1] = i end)
      end
    end)
    capture_report(cyl)
    return table.concat(order, ',')
  end
  math.randomseed(713)
  local expected_random = math.random()
  math.randomseed(713)
  assert(order_for(4312) == order_for(4312))
  assert(order_for(4312) ~= order_for(4313))
  assert(math.random() == expected_random)
end

-- JSON output is a single machine-readable report with per-test durations.
do
  local cyl = new_framework()
  cyl.json = true
  cyl.describe('json suite', function()
    cyl.it.skip('not run', function() end, 'json skip reason')
    cyl.it('a "quoted" test', function() end)
  end)
  local output = capture_report(cyl)
  assert(output:match('^%{"version":"1%.4%.0"'))
  assert(output:find('"status":"passed"', 1, true))
  assert(output:find('"status":"skipped"', 1, true))
  assert(output:find('"duration":', 1, true))
  assert(output:find('json skip reason', 1, true))
  assert(output:find('a \\"quoted\\" test', 1, true))
end

-- Fail-fast still executes all applicable teardown hooks and marks pending tests.
do
  local cyl = new_framework()
  cyl.fail_fast = true
  local after_all, second = false, false
  cyl.describe('fail-fast suite', function()
    cyl.after_all(function() after_all = true end)
    cyl.it('first failure', function() error('intentional') end)
    cyl.it('pending second', function() second = true end)
  end)
  local output = capture_report(cyl)
  assert(after_all and not second)
  assert(output:find('not run after fail-fast failure', 1, true))
  assert(output:find('0 passed / 1 skipped / 1 failed', 1, true))
end

io.write('runner controls regression checks passed\n')