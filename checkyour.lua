--[[
CHECK YOUR LUA - Minimal Lua Testing Framework
Nick Stambaugh - nickstambaugh@proton.me
https://github.com/sieep-coding/Check-Your-Lua
https://nickstambaugh.com
https://luarocks.org/modules/sieep-coding/checkyour

MIT License - See bottom for details.

INSTALL via LuaRocks:
  luarocks install checkyour

USAGE:
  local cyl = require('checkyour')
  local describe, it, expect = cyl.describe, cyl.it, cyl.expect

  describe("my module", function()
    it("does the thing", function()
      expect.equal(1 + 1, 2)
    end)
  end)

  cyl.report()
  cyl.exit()
]]


local VERSION = "1.4.0"

local ESC = string.char(27)
local color_codes = {
  reset = ESC .. '[0m',
  bright = ESC .. '[1m',
  red = ESC .. '[31m',
  green = ESC .. '[32m',
  yellow = ESC .. '[33m',
  blue = ESC .. '[34m',
  magenta = ESC .. '[35m',
  cyan = ESC .. '[36m',
}

-- UTF-8 bullet
local QUIET_DOT = string.char(226, 151, 143)


local function is_utf8term()
  local lang = os.getenv('LC_ALL') or os.getenv('LC_CTYPE') or os.getenv('LANG') or ''
  return lang:lower():match('utf%-?8$') ~= nil
end

local function is_windows()
  local os_name = os.getenv('OS') or ''
  return os_name:lower():match('windows') ~= nil or
      (package.config and package.config:sub(1, 1) == '\\')
end

local function exit_with_code(code)
  if is_windows() then
    os.exit(code, true)
  else
    os.exit(code)
  end
end


local function getboolenv(name, default)
  local v = os.getenv(name)
  if v == 'true' then return true end
  if v == 'false' then return false end
  return default
end


local total_successes = 0
local total_failures = 0
local total_skipped = 0
local suite_stack = {}
local focused_count = 0
local run_finished = false
local abort_run = false
local results = {}

local seed_state -- nil or integer for deterministic shuffling of tests


local color_enabled = getboolenv('CYL_COLOR', true)
local cyl = {
  version = VERSION,
  color = color_enabled,
  quiet = getboolenv('CYL_QUIET', false),
  show_traceback = getboolenv('CYL_SHOW_TRACEBACK', true),
  show_error = getboolenv('CYL_SHOW_ERROR', true),
  stop_on_fail = getboolenv('CYL_STOP_ON_FAIL', false),
  fail_fast = getboolenv('CYL_FAIL_FAST', false),
  verbose = getboolenv('CYL_VERBOSE', false),
  list = getboolenv('CYL_LIST', false),
  json = getboolenv('CYL_JSON', false),
  seed = tonumber(os.getenv('CYL_SEED')),
  utf8term = getboolenv('CYL_UTF8TERM', is_utf8term()),
  filter = os.getenv('CYL_FILTER') or '',
  seconds = os.clock,
}

-- Keep the output palette separate from the public color setting. `cyl.color`
-- remains compatible with its original palette-table value while accepting
-- booleans for environment, CLI, and direct configuration.
local colors = setmetatable({}, {
  __index = function(_, key)
    if cyl.color ~= false then return color_codes[key] or '' end
    return ''
  end
})
if color_enabled then cyl.color = colors end


---Parse command-line arguments from `arg` (or a custom table).
---Supports: --flag, --no-flag, --filter=pattern
---@param arg_table table|nil defaults to _G.arg
function cyl.parseargs(arg_table)
  arg_table = arg_table or _G.arg or {}
  if type(arg_table) ~= 'table' then
    error('parseargs: expected an array-like table', 2)
  end
  for _, opt in ipairs(arg_table) do
    if type(opt) == 'string' then
      local seed_text = opt:match('^%-%-seed=(.*)$')
      if seed_text then
        local seed = tonumber(seed_text)
        if not seed or seed ~= seed or seed == math.huge or seed == -math.huge or
            seed ~= math.floor(seed) then
          error('parseargs: --seed must be an integer', 2)
        end
        cyl.seed = seed
      else
        local name, value
        if opt:find('^%-%-filter=') then
          name  = 'filter'
          value = opt:match('^%-%-filter%=(.*)$')
        elseif opt:find('^%-%-no%-[a-z0-9-]+$') then
          name  = opt:match('^%-%-no%-([a-z0-9-]+)$'):gsub('-', '_')
          value = false
        elseif opt:find('^%-%-[a-z0-9-]+$') then
          name  = opt:match('^%-%-([a-z0-9-]+)$'):gsub('-', '_')
          value = true
        end
        if value ~= nil and cyl[name] ~= nil then
          if name == 'color' then
            cyl.color = value
          else
            local t = type(cyl[name])
            if t == 'boolean' or t == 'string' then cyl[name] = value end
          end
        end
      end
    end
  end
end

local function error_handler(err)
  return debug.traceback(tostring(err), 2)
end

local function new_suite(name, parent)
  return {
    name = name,
    parent = parent,
    children = {},
    before_each = {},
    after_each = {},
    before_all = {},
    after_all = {},
  }
end

local root_suite = new_suite(nil, nil)
suite_stack[1] = root_suite

---Register a named group and its child tests.
---@param name string
---@param func function
function cyl.describe(name, func)
  if type(name) ~= 'string' then error('describe: name must be a string', 2) end
  if type(func) ~= 'function' then error('describe: callback must be a function', 2) end
  if run_finished then error('describe: cannot register tests after report()', 2) end

  local parent = suite_stack[#suite_stack]
  local suite = new_suite(name, parent)
  parent.children[#parent.children + 1] = suite
  suite_stack[#suite_stack + 1] = suite
  local ok, err = xpcall(func, error_handler)
  suite_stack[#suite_stack] = nil
  if not ok then error(err, 0) end
end

local function copy_array(source)
  local copy = {}
  for i, value in ipairs(source) do copy[i] = value end
  return copy
end

local function hook_groups(field)
  local groups = {}
  for _, suite in ipairs(suite_stack) do
    groups[#groups + 1] = copy_array(suite[field])
  end
  return groups
end

local function register_test(name, func, options)
  if type(name) ~= 'string' then error('it: name must be a string', 3) end
  if type(func) ~= 'function' then error('it: callback must be a function', 3) end
  if run_finished then error('it: cannot register tests after report()', 3) end

  options = options or {}
  local suite = suite_stack[#suite_stack]
  local test = {
    name = name,
    func = func,
    only = options.only or false,
    skip = options.skip or false,
    reason = options.reason,
    suites = {},
    before_groups = hook_groups('before_each'),
    after_groups = hook_groups('after_each'),
  }
  for i = 2, #suite_stack do test.suites[#test.suites + 1] = suite_stack[i] end
  suite.children[#suite.children + 1] = test
  if test.only then focused_count = focused_count + 1 end
  return test
end

local it_api = {}
setmetatable(it_api, {
  __call = function(_, name, func, enabled)
    return register_test(name, func, {
      skip = enabled == false,
      reason = enabled == false and 'disabled with it(name, fn, false)' or nil
    })
  end
})
it_api.skip = function(name, func, reason)
  if reason ~= nil and type(reason) ~= 'string' then
    error('it.skip: reason must be a string', 2)
  end
  return register_test(name, func, { skip = true, reason = reason or 'skipped with it.skip' })
end
it_api.only = function(name, func)
  return register_test(name, func, { only = true })
end
cyl.it = it_api

local inline_rows = setmetatable({}, { __mode = 'k' })

---Create one row of arguments for `cyl.theory`.
---Values (including nils) are preserved exactly as passed.
---@return table
function cyl.inline_data(...)
  local count = select('#', ...)
  local values = { n = count, ... }
  local attribute = {}
  inline_rows[attribute] = values
  return attribute
end

local function format_argument(value, seen)
  if type(value) == 'string' then return string.format('%q', value) end
  if type(value) ~= 'table' then
    local ok, text = pcall(tostring, value)
    return ok and text or ('<' .. type(value) .. ' with failing __tostring>')
  end
  if seen[value] then return '<cycle>' end
  seen[value] = true
  local parts = {}
  for key, item in next, value do
    parts[#parts + 1] = '[' .. format_argument(key, seen) .. ']=' ..
        format_argument(item, seen)
  end
  seen[value] = nil
  return '{' .. table.concat(parts, ', ') .. '}'
end

local function argument_list(values)
  local args = {}
  for i = 1, values.n do
    args[i] = format_argument(values[i], {})
  end
  return '(' .. table.concat(args, ', ') .. ')'
end

---Run a function once for each `inline_data` attribute, reporting each row
---as an independent test. Invalid attributes become individually reported
---failures so other rows continue to execute.
---@param name string
---@param func function
---@param ... table attributes returned by inline_data
function cyl.theory(name, func, ...)
  if type(name) ~= 'string' then error('theory: name must be a string', 2) end
  if type(func) ~= 'function' then error('theory: callback must be a function', 2) end

  local count = select('#', ...)
  if count == 0 then
    cyl.it(name .. ' [no inline data]', function()
      error('theory requires at least one inline_data attribute', 0)
    end)
    return
  end

  local unpack_values = table.unpack or unpack
  for index = 1, count do
    local attribute = select(index, ...)
    local values = type(attribute) == 'table' and inline_rows[attribute] or nil
    if not values then
      local message = string.format('invalid theory attribute #%d: expected cyl.inline_data(...)', index)
      cyl.it(name .. ' [invalid attribute ' .. index .. ']', function() error(message, 0) end)
    else
      local label = string.format('%s [case %d: %s]', name, index, argument_list(values))
      local info = debug.getinfo and debug.getinfo(func, 'u')
      local arity_error
      if info and type(info.nparams) == 'number' then
        local mismatch = (info.isvararg and values.n < info.nparams) or
            (not info.isvararg and values.n ~= info.nparams)
        if mismatch then
          local expected = info.isvararg and ('at least ' .. info.nparams) or tostring(info.nparams)
          arity_error = string.format(
            'argument count mismatch for case %d: expected %s argument(s), got %d; arguments: %s',
            index, expected, values.n, argument_list(values))
        end
      end
      cyl.it(label, function()
        if arity_error then error(arity_error, 0) end
        return func(unpack_values(values, 1, values.n))
      end)
    end
  end
end

local function register_hook(field, func, label)
  if type(func) ~= 'function' then error(label .. ': callback must be a function', 3) end
  local suite = suite_stack[#suite_stack]
  suite[field][#suite[field] + 1] = func
end

---Register a function to run before each test in the current describe scope.
function cyl.before(func) register_hook('before_each', func, 'before') end

---Register a function to run after each test in the current describe scope.
function cyl.after(func) register_hook('after_each', func, 'after') end

---Register a function to run once before tests in the current describe block.
function cyl.before_all(func) register_hook('before_all', func, 'before_all') end

---Register a function to run once after tests in the current describe block.
function cyl.after_all(func) register_hook('after_all', func, 'after_all') end

local function remove_hook(field, func)
  local hooks = suite_stack[#suite_stack][field]
  for i, hook in ipairs(hooks) do
    if hook == func then
      table.remove(hooks, i); return
    end
  end
end

function cyl.cleanbefores(func) remove_hook('before_each', func) end

function cyl.cleanafter(func) remove_hook('after_each', func) end

local function suite_path(suite)
  local path = {}
  while suite and suite ~= root_suite do
    table.insert(path, 1, suite.name)
    suite = suite.parent
  end
  return path
end

local function test_full_name(test)
  local path = {}
  for _, suite in ipairs(test.suites) do path[#path + 1] = suite.name end
  path[#path + 1] = test.name
  return table.concat(path, ' | ')
end

local function json_quote(value)
  return '"' .. tostring(value):gsub('[%z\1-\31\\"]', function(char)
    if char == '"' then return '\\"' end
    if char == '\\' then return '\\\\' end
    if char == '\b' then return '\\b' end
    if char == '\f' then return '\\f' end
    if char == '\n' then return '\\n' end
    if char == '\r' then return '\\r' end
    if char == '\t' then return '\\t' end
    return string.format('\\u%04x', char:byte())
  end) .. '"'
end

local function json_report(listed, elapsed)
  local encoded = {}
  for _, item in ipairs(results) do
    local fields = {
      '"name":' .. json_quote(item.name),
      '"status":' .. json_quote(item.status),
      '"duration":' .. string.format('%.6f', item.duration or 0),
    }
    if item.reason then fields[#fields + 1] = '"reason":' .. json_quote(item.reason) end
    if item.error then fields[#fields + 1] = '"error":' .. json_quote(item.error) end
    encoded[#encoded + 1] = '{' .. table.concat(fields, ',') .. '}'
  end
  local summary = string.format(
    '"passed":%d,"skipped":%d,"failed":%d,"duration":%.6f',
    total_successes, total_skipped, total_failures, elapsed)
  local extra = '"version":' .. json_quote(VERSION) ..
      ',"seed":' .. (cyl.seed ~= nil and tostring(cyl.seed) or 'null') ..
      ',"listed":' .. (listed and 'true' or 'false') ..
      ',"summary":{' .. summary .. '},"tests":[' .. table.concat(encoded, ',') .. ']'
  io.write('{' .. extra .. '}\n')
  io.flush()
end

local function output_result(item)
  if cyl.json or cyl.list then return end
  local label = item.status == 'passed' and '[PASS] ' or
      item.status == 'failed' and '[FAIL] ' or '[SKIP] '
  if cyl.quiet and not cyl.verbose and item.status == 'passed' then
    local dot = (cyl.utf8term and colors.green ~= '') and QUIET_DOT or ' o '
    io.write(colors.green, dot, colors.reset)
    return
  end

  io.write(item.status == 'passed' and colors.green or
    item.status == 'failed' and colors.red or colors.yellow,
    label, colors.reset, item.name,
    colors.dim or '', ' (', string.format('%.6fs', item.duration or 0), ')', colors.reset, '\n')
  if item.reason then io.write('  reason: ', item.reason, '\n') end
  if item.error and cyl.show_error then
    io.write(item.error, '\n\n')
  end
end

local function record_result(name, status, duration, reason, err)
  local item = {
    name = name,
    status = status,
    duration = duration or 0,
    reason = reason,
    error = err
  }
  results[#results + 1] = item
  if status == 'passed' then
    total_successes = total_successes + 1
  elseif status == 'failed' then
    total_failures = total_failures + 1
    if cyl.fail_fast or cyl.stop_on_fail then abort_run = true end
  else
    total_skipped = total_skipped + 1
  end
  output_result(item)
  return item
end

local function run_hooks(hooks, name)
  local errors = {}
  for _, hook in ipairs(hooks) do
    local ok, err = xpcall(function() hook(name) end, error_handler)
    if not ok then errors[#errors + 1] = tostring(err) end
  end
  return errors
end

local function run_test(test, skip_reason)
  local fullname = test_full_name(test)
  if skip_reason then
    record_result(fullname, 'skipped', 0, skip_reason)
    return
  end

  local started = cyl.seconds()
  local errors, setup_ok = {}, true
  for _, group in ipairs(test.before_groups) do
    for _, hook in ipairs(group) do
      local hook_errors = run_hooks({ hook }, test.name)
      if #hook_errors > 0 then
        for _, err in ipairs(hook_errors) do errors[#errors + 1] = err end
        setup_ok = false
        break
      end
    end
    if not setup_ok then break end
  end

  if setup_ok then
    local ok, err
    if cyl.show_traceback then
      ok, err = xpcall(test.func, error_handler)
    else
      ok, err = pcall(test.func)
    end
    if not ok then errors[#errors + 1] = tostring(err) end
  end

  for i = #test.after_groups, 1, -1 do
    local group_errors = run_hooks(test.after_groups[i], test.name)
    for _, err in ipairs(group_errors) do errors[#errors + 1] = err end
  end
  local duration = cyl.seconds() - started
  if #errors == 0 then
    record_result(fullname, 'passed', duration)
  else
    record_result(fullname, 'failed', duration, nil,
      table.concat(errors, '\n--- additional failure ---\n'))
  end
end

local function copy_children(suite)
  local children = copy_array(suite.children)
  if seed_state then
    for i = #children, 2, -1 do
      seed_state = (seed_state * 48271) % 2147483647
      local j = (seed_state % i) + 1
      children[i], children[j] = children[j], children[i]
    end
  end
  return children
end

local function has_runnable(suite, selection)
  for _, child in ipairs(suite.children) do
    if child.func then
      if selection[child] == 'run' then return true end
    elseif has_runnable(child, selection) then
      return true
    end
  end
  return false
end

local function record_descendant_skips(suite, selection, reason)
  for _, child in ipairs(suite.children) do
    if child.func then
      local status = selection[child]
      if status == 'run' then
        record_result(test_full_name(child), 'skipped', 0, reason)
      elseif status == 'skip' then
        record_result(test_full_name(child), 'skipped', 0, child.reason)
      end
    else
      record_descendant_skips(child, selection, reason)
    end
  end
end

local function run_suite(suite, selection)
  if not has_runnable(suite, selection) then
    record_descendant_skips(suite, selection, 'suite has no selected tests')
    return
  end

  local started = cyl.seconds()
  local passed_before, failed_before, skipped_before =
      total_successes, total_failures, total_skipped
  local setup_errors = run_hooks(suite.before_all, suite.name)
  if #setup_errors > 0 then
    record_result(table.concat(suite_path(suite), ' | ') .. ' [before_all]',
      'failed', cyl.seconds() - started, nil,
      table.concat(setup_errors, '\n--- additional failure ---\n'))
    record_descendant_skips(suite, selection, 'before_all hook failed')
  else
    local children = copy_children(suite)
    for index, child in ipairs(children) do
      if abort_run then
        for remaining = index, #children do
          local pending = children[remaining]
          if pending.func then
            if selection[pending] == 'run' then
              record_result(test_full_name(pending), 'skipped', 0, 'not run after fail-fast failure')
            elseif selection[pending] == 'skip' then
              record_result(test_full_name(pending), 'skipped', 0, pending.reason)
            end
          else
            record_descendant_skips(pending, selection, 'not run after fail-fast failure')
          end
        end
        break
      elseif child.func then
        local status = selection[child]
        if status == 'run' then
          run_test(child)
        elseif status == 'skip' then
          run_test(child, child.reason)
        end
      elseif has_runnable(child, selection) then
        run_suite(child, selection)
      else
        record_descendant_skips(child, selection, 'suite has no selected tests')
      end
    end
  end

  local teardown_errors = run_hooks(suite.after_all, suite.name)
  if #teardown_errors > 0 then
    record_result(table.concat(suite_path(suite), ' | ') .. ' [after_all]',
      'failed', cyl.seconds() - started, nil,
      table.concat(teardown_errors, '\n--- additional failure ---\n'))
  end

  if suite.parent == root_suite and not cyl.quiet and not cyl.json and not cyl.list then
    io.write(colors.magenta, '[====] ', suite.name, colors.reset, ' | ',
      colors.green, total_successes - passed_before, colors.reset, ' passed / ',
      colors.yellow, total_skipped - skipped_before, colors.reset, ' skipped / ',
      colors.red, total_failures - failed_before, colors.reset, ' failed / ',
      string.format('%.6fs', cyl.seconds() - started), '\n')
  end
end

local function collect_selection()
  local selection, ordered, filter_error = {}, {}, nil
  local function visit(suite)
    for _, child in ipairs(suite.children) do
      if child.func then
        local fullname = test_full_name(child)
        local matches = true
        if cyl.filter and cyl.filter ~= '' then
          local ok, result = pcall(string.match, fullname, cyl.filter)
          if not ok then
            filter_error = tostring(result); return
          end
          matches = result ~= nil
        end
        if matches then
          ordered[#ordered + 1] = child
          if child.skip then
            selection[child] = 'skip'
          elseif focused_count > 0 and not child.only then
            selection[child] = 'skip'
          else
            selection[child] = 'run'
          end
        end
      else
        visit(child)
        if filter_error then return end
      end
    end
  end
  visit(root_suite)
  return selection, ordered, filter_error
end

local function list_tests(selection, elapsed)
  local listed_count = 0
  local function visit(suite)
    for _, child in ipairs(copy_children(suite)) do
      if child.func then
        local status = selection[child]
        if status then
          local reason
          if child.skip then
            reason = child.reason
          elseif focused_count > 0 and not child.only then
            reason = 'not focused because another test uses it.only()'
          end
          results[#results + 1] = {
            name = test_full_name(child),
            status = 'listed',
            duration = 0,
            reason = reason
          }
          listed_count = listed_count + 1
        end
      else
        visit(child)
      end
    end
  end
  visit(root_suite)
  if cyl.json then
    json_report(true, elapsed)
  else
    for _, item in ipairs(results) do
      if item.status == 'listed' then
        io.write('[LIST] ', item.name)
        if item.reason then io.write(' [', item.reason, ']') end
        io.write('\n')
      elseif item.status == 'failed' then
        io.write('[FAIL] ', item.name, ': ', item.error or item.reason or 'failed', '\n')
      end
    end
    io.write(string.format('%d test(s) listed\n', listed_count))
  end
end

---Run registered tests and print a summary (or list/JSON output).
function cyl.report()
  if run_finished then return end
  run_finished = true
  local started = cyl.seconds()
  if cyl.seed ~= nil then
    if type(cyl.seed) ~= 'number' or cyl.seed ~= cyl.seed or
        cyl.seed == math.huge or cyl.seed == -math.huge or
        cyl.seed ~= math.floor(cyl.seed) then
      record_result('[seed]', 'failed', 0, nil, 'seed must be an integer')
    else
      seed_state = cyl.seed % 2147483647
      if seed_state <= 0 then seed_state = seed_state + 2147483646 end
    end
  end

  local selection, ordered, filter_error = collect_selection()
  if filter_error then
    record_result('[filter]', 'failed', 0, nil, 'invalid filter pattern: ' .. filter_error)
    selection, ordered = {}, {}
  end

  if cyl.list then
    list_tests(selection, cyl.seconds() - started)
    return
  end

  for _, test in ipairs(ordered) do
    if selection[test] == 'skip' and not test.skip and focused_count > 0 then
      test.reason = 'not focused because another test uses it.only()'
    end
  end
  run_suite(root_suite, selection)
  local elapsed = cyl.seconds() - started
  if cyl.json then
    json_report(false, elapsed)
  else
    io.write(colors.green, total_successes, colors.reset, ' passed / ',
      colors.yellow, total_skipped, colors.reset, ' skipped / ',
      colors.red, total_failures, colors.reset, ' failed / ',
      string.format('%.6fs', elapsed), '\n')
    io.flush()
  end
end

---Exit the process with code 0 (all pass) or 1 (any failure).
function cyl.exit()
  if not run_finished then cyl.report() end
  collectgarbage()
  exit_with_code(total_failures == 0 and 0 or 1)
end

local expect = {}
cyl.expect = expect


---Return a human-readable string for any value.
---@param v any
---@return string
function expect.tohstring(v)
  local ok, s = pcall(tostring, v)
  if not ok then s = '<value with failing __tostring>' end
  if s:find('[^ -~\n\t]') then
    return '"' .. s:gsub('.', function(c)
      return string.format('\\x%02X', c:byte())
    end) .. '"'
  end
  return s
end

local function rawtostring(v)
  local ok, s = pcall(tostring, v)
  return ok and s or ('<' .. type(v) .. '>')
end

local function key_suffix(k)
  if type(k) == 'string' then
    if k:find('^[a-zA-Z_][a-zA-Z0-9_]*$') then return '.' .. k end
    if k:find('[^ -~\n\t]') then
      return '["' .. k:gsub('.', function(c)
        return string.format('\\x%02X', c:byte())
      end) .. '"]'
    end
    return '["' .. k .. '"]'
  end
  return string.format('[%s]', rawtostring(k))
end


---Deep structural equality check (recursive over tables).
---@param t1 any
---@param t2 any
---@param name string|nil path prefix for error messages
---@return boolean, string|nil
local function strict_equal(t1, t2, name, seen)
  if rawequal(t1, t2) then return true end
  local t1t, t2t = type(t1), type(t2)
  if t1t ~= t2t then
    return false, string.format(
      "type mismatch for %s\n  expected: %s\n  got:      %s", name, t2t, t1t)
  end
  if t1t == 'table' then
    if getmetatable(t1) ~= getmetatable(t2) then
      return false, string.format("metatable mismatch for %s", name)
    end
    seen[t1] = seen[t1] or {}
    if seen[t1][t2] then return true end
    seen[t1][t2] = true
    for k, v1 in pairs(t1) do
      local ok, err = strict_equal(v1, t2[k], name .. key_suffix(k), seen)
      if not ok then return false, err end
    end
    for k, v2 in pairs(t2) do
      local ok, err = strict_equal(v2, t1[k], name .. key_suffix(k), seen)
      if not ok then return false, err end
    end
    return true
  end
  return false, string.format(
    "not equal for %s\n  expected: %s\n  got:      %s",
    name, expect.tohstring(t2), expect.tohstring(t1))
end

function expect.strict_eq(t1, t2, name)
  return strict_equal(t1, t2, name or 'value', {})
end

---Optionally, you can use the alias `expect.fail`
---instead of `expect.raises` to assert that a function raises an error.
---@param func function
---@param expected string|nil
function expect.fail(func, expected)
  expect.raises(func, expected)
end

---Assert that calling `func` raises an error.
---Optionally assert the error message contains `expected`.
---@param func function
---@param expected string|nil
function expect.raises(func, expected)
  local ok, err = pcall(func)
  if ok then
    error('expected function to raise an error, but it succeeded', 2)
  elseif expected then
    local msg = tostring(err)
    if msg ~= expected and not msg:find(expected, 1, true) then
      error(string.format(
        'expected error containing:\n  %s\ngot:\n  %s', expected, msg), 2)
    end
  end
end

---Assert that calling `func` does NOT raise an error.
---@param func function
function expect.not_fail(func)
  local ok, err = pcall(func)
  if not ok then
    error('expected function to succeed, got error:\n' ..
      expect.tohstring(err), 2)
  end
end

local function validate_numbers(assertion, a, b)
  if type(a) ~= 'number' or type(b) ~= 'number' then
    error(assertion .. ': both arguments must be numbers', 3)
  end
  if a ~= a or b ~= b then
    error(assertion .. ': NaN is not a comparable value', 3)
  end
end

---Greater than or equal assertion.
---@param a number
---@param b number
function expect.gte(a, b)
  validate_numbers('expect.gte', a, b)
  if a < b then
    error(string.format('expected %s >= %s', expect.tohstring(a), expect.tohstring(b)), 2)
  end
  if a >= b then return end
end

---Strict greater than assertion.
---@param a number
---@param b number
function expect.gt(a, b)
  validate_numbers('expect.gt', a, b)
  if a <= b then
    error(string.format('expected %s > %s', expect.tohstring(a), expect.tohstring(b)), 2)
  end
  if a > b then return end
end

---Less than or equal assertion.
---@param a number
---@param b number
function expect.lte(a, b)
  validate_numbers('expect.lte', a, b)
  if a > b then
    error(string.format('expected %s <= %s', expect.tohstring(a), expect.tohstring(b)), 2)
  end
  if a <= b then return end
end

---Strict less than assertion.
---@param a number
---@param b number
function expect.lt(a, b)
  validate_numbers('expect.lt', a, b)
  if a >= b then
    error(string.format('expected %s < %s', expect.tohstring(a), expect.tohstring(b)), 2)
  end
  if a < b then return end
end

---Assert that `v` is not nil.
---@param v any
function expect.exist(v)
  if v == nil then
    error('expected a non-nil value, got nil', 2)
  end
end

---Assert that `v` is nil.
---@param v any
function expect.not_exist(v)
  if v ~= nil then
    error('expected nil, got:\n  ' .. expect.tohstring(v), 2)
  end
end

---Assert that `v` is truthy (not nil and not false).
---@param v any
function expect.truthy(v)
  if not v then
    error('expected a truthy value, got:\n  ' .. expect.tohstring(v), 2)
  end
end

---Assert that `v` is falsy (nil or false).
---@param v any
function expect.falsy(v)
  if v then
    error('expected a falsy value, got:\n  ' .. expect.tohstring(v), 2)
  end
end

---Assert deep equality between two values.
---@param v1 any
---@param v2 any
function expect.equal(v1, v2)
  local ok, err = expect.strict_eq(v1, v2)
  if not ok then
    if type(v1) == 'table' and type(v2) == 'table' then
      err = err .. '\n  expected table: ' .. format_argument(v2, {}) ..
          '\n  actual table:   ' .. format_argument(v1, {})
    end
    error(err, 2)
  end
end

---Assert reference/raw equality (rather than structural table equality).
function expect.same(actual, expected)
  if not rawequal(actual, expected) then
    error(string.format('expected the same reference\n  expected: %s\n  got:      %s',
      expect.tohstring(expected), expect.tohstring(actual)), 2)
  end
end

---Assert that a string has length zero or that a table has no keys.
function expect.empty(value)
  local kind = type(value)
  if kind == 'string' then
    if #value ~= 0 then error('expected an empty string, got length ' .. #value, 2) end
  elseif kind == 'table' then
    if next(value) ~= nil then
      error('expected an empty table, got: ' .. format_argument(value, {}), 2)
    end
  else
    error('expect.empty: value must be a table or string', 2)
  end
end

---Assert that a value equals one of the values in a sequence.
function expect.one_of(actual, choices)
  if type(choices) ~= 'table' then
    error('expect.one_of: choices must be a sequence table', 2)
  end
  for _, choice in ipairs(choices) do
    if expect.strict_eq(actual, choice) then return end
  end
  error('expected value to be one of: ' .. format_argument(choices, {}), 2)
end

local function class_inherits(candidate, expected, seen)
  if rawequal(candidate, expected) then return true end
  if type(candidate) ~= 'table' or seen[candidate] then return false end
  seen[candidate] = true
  local metatable = getmetatable(candidate)
  if type(metatable) == 'table' then
    local parent = rawget(metatable, '__index')
    if type(parent) == 'table' and class_inherits(parent, expected, seen) then return true end
  end
  local parent = rawget(candidate, '__parent') or rawget(candidate, '__base')
  if type(parent) == 'table' and class_inherits(parent, expected, seen) then return true end
  local index = rawget(candidate, '__index')
  if type(index) == 'table' and index ~= candidate and
      class_inherits(index, expected, seen) then
    return true
  end
  return false
end

---Assert that a table/userdata has the given metatable class or a subclass.
function expect.instance_of(value, class)
  if type(class) ~= 'table' then error('expect.instance_of: class must be a table', 2) end
  local metatable = getmetatable(value)
  if type(metatable) == 'table' and class_inherits(metatable, class, {}) then return end
  local class_name = rawget(class, '__name') or rawtostring(class)
  error('expected instance of ' .. tostring(class_name) .. ', got ' .. type(value), 2)
end

---Assert that two values are NOT deeply equal.
---@param v1 any
---@param v2 any
function expect.not_equal(v1, v2)
  if expect.strict_eq(v1, v2) then
    error('expected values to differ, but both are:\n  ' ..
      expect.tohstring(v1), 2)
  end
end

---Assert that `v` is of the given Lua type string.
---@param v    any
---@param expected_type string  e.g. "number", "string", "table", "boolean"
function expect.type(v, expected_type)
  if type(expected_type) ~= 'string' then
    error('expect.type: expected type name must be a string', 2)
  end
  local got = type(v)
  if got ~= expected_type then
    error(string.format(
      'expected type %q, got %q\n  value: %s',
      expected_type, got, expect.tohstring(v)), 2)
  end
end

---Assert that string `s` matches the Lua pattern `pattern`.
---@param s       string
---@param pattern string  Lua pattern (not a plain substring)
function expect.matches(s, pattern)
  if type(s) ~= 'string' then
    error('expect.matches: first argument must be a string, got ' .. type(s), 2)
  end
  if not s:find(pattern) then
    error(string.format(
      'expected string to match pattern:\n  pattern: %s\n  got:     %s',
      pattern, expect.tohstring(s)), 2)
  end
end

---Assert that string `s` does NOT match the Lua pattern `pattern`.
---@param s       string
---@param pattern string
function expect.not_matches(s, pattern)
  if type(s) ~= 'string' then
    error('expect.not_matches: first argument must be a string, got ' .. type(s), 2)
  end
  if s:find(pattern) then
    error(string.format(
      'expected string NOT to match pattern:\n  pattern: %s\n  got:     %s',
      pattern, expect.tohstring(s)), 2)
  end
end

---Assert that two numbers are within `delta` of each other.
---Useful for floating-point comparisons.
---@param a     number
---@param b     number
---@param delta number  allowed absolute difference (default 1e-9)
function expect.near(a, b, delta)
  delta = delta or 1e-9
  validate_numbers('expect.near', a, b)
  if type(delta) ~= 'number' or delta ~= delta or delta < 0 or
      delta == math.huge then
    error('expect.near: delta must be a finite non-negative number', 2)
  end
  if a == math.huge or a == -math.huge or b == math.huge or b == -math.huge then
    error('expect.near: values must be finite numbers', 2)
  end
  local difference = math.abs(a - b)
  if difference > delta then
    error(string.format(
      'expected %s ≈ %s (within %s)\n  difference: %s',
      a, b, delta, difference), 2)
  end
end

---Assert that table `t` contains value `v` (linear search by equality).
---Also works for substrings: if `t` is a string, checks plain substring.
---@param t any  table or string
---@param v any
function expect.contains(t, v)
  if type(t) == 'string' then
    if not t:find(tostring(v), 1, true) then
      error(string.format(
        'expected string to contain:\n  %s\ngot:\n  %s',
        expect.tohstring(v), expect.tohstring(t)), 2)
    end
    return
  end
  if type(t) ~= 'table' then
    error('expect.contains: first argument must be a table or string', 2)
  end
  for _, item in ipairs(t) do
    if rawequal(item, v) then return end
  end
  error(string.format(
    'expected table to contain:\n  %s', expect.tohstring(v)), 2)
end

---Assert that table `t` does NOT contain value `v`.
---@param t table
---@param v any
function expect.not_contains(t, v)
  if type(t) ~= 'table' then
    error('expect.not_contains: first argument must be a table', 2)
  end
  for _, item in ipairs(t) do
    if rawequal(item, v) then
      error(string.format(
        'expected table NOT to contain:\n  %s', expect.tohstring(v)), 2)
    end
  end
end

---Assert that `#v == n`.
---@param v any  table or string
---@param n number
function expect.length(v, n)
  if type(v) ~= 'string' and type(v) ~= 'table' then
    error('expect.length: first argument must be a table or string', 2)
  end
  if type(n) ~= 'number' or n ~= n or n == math.huge or n == -math.huge or
      n < 0 or n ~= math.floor(n) then
    error('expect.length: expected length must be a non-negative integer', 2)
  end
  local actual = #v
  if actual ~= n then
    error(string.format(
      'expected length %d, got %d', n, actual), 2)
  end
end

--Assert that a table contains a key-value pair with the given key and value.
--Does not require complete structural equality; uses `expect.strict_eq` for the value.
--TODO: Add to 1.5 release.
---@param t table
---@param key any
---@param value any
function expect.subset(t, key, value)
  if type(t) ~= 'table' then
    error('expect.subset: first argument must be a table', 2)
  end

  local actual_value = t[key]
  if actual_value == nil then
    error(string.format(
      'expected table to contain key %s, but it does not exist',
      expect.tohstring(key)), 2)
  end
  if not expect.strict_eq(actual_value, value) then
    error(string.format(
      'expected table[%s] to equal %s, got %s',
      expect.tohstring(key), expect.tohstring(value), expect.tohstring(actual_value)), 2)
  end
end

--Assert that a table does NOT contain a key-value pair with the given key and value.
--Does not require complete structural equality; uses `expect.strict_eq` for the value.
--TODO: Add to 1.5 release.
---@param t table
---@param key any
---@param value any
function expect.not_subset(t, key, value)
  if type(t) ~= 'table' then
    error('expect.not_subset: first argument must be a table', 2)
  end

  local actual_value = t[key]
  if actual_value == nil then return end
  if expect.strict_eq(actual_value, value) then
    error(string.format(
      'expected table[%s] to NOT equal %s, but it does',
      expect.tohstring(key), expect.tohstring(value)), 2)
  end
end

-- ---------------------------------------------------------------------------
-- Mocking (Moq-style)
-- ---------------------------------------------------------------------------

local function pack_args(...)
  return { n = select('#', ...), ... }
end

local function unpack_args(t)
  local u = table.unpack or unpack
  return u(t, 1, t.n)
end

local function normalize_mock_args(mock_obj, args)
  -- Strip self when called as obj:method(...)
  if args.n >= 1 and args[1] == mock_obj then
    local out = { n = args.n - 1 }
    for i = 2, args.n do out[i - 1] = args[i] end
    return out
  end
  return args
end

local function is_matcher(v)
  return type(v) == 'table' and type(v.__cyl_match) == 'function'
end

local function match_arg(expected, actual)
  if is_matcher(expected) then
    return expected:__cyl_match(actual)
  end
  local ok = expect.strict_eq(actual, expected)
  return ok
end

local function args_match(expected_args, actual_args)
  if expected_args == nil then return true end -- any args
  if expected_args.n ~= actual_args.n then return false end
  for i = 1, expected_args.n do
    if not match_arg(expected_args[i], actual_args[i]) then return false end
  end
  return true
end

local function format_call_args(args)
  local parts = {}
  for i = 1, args.n do parts[i] = format_argument(args[i], {}) end
  return '(' .. table.concat(parts, ', ') .. ')'
end

local is_api = {}
cyl.is = is_api

---Match any value, optionally requiring a Lua type.
---@param type_name string|nil
---@return table
function is_api.any(type_name)
  if type_name ~= nil and type(type_name) ~= 'string' then
    error('cyl.is.any: type name must be a string or nil', 2)
  end
  return {
    __cyl_matcher = true,
    __name = type_name and ('any(' .. type_name .. ')') or 'any',
    __cyl_match = function(_, actual)
      if type_name == nil then return true end
      return type(actual) == type_name
    end,
  }
end

---Match values for which predicate(value) returns truthy.
---@param predicate function
---@param label string|nil
---@return table
function is_api.match(predicate, label)
  if type(predicate) ~= 'function' then
    error('cyl.is.match: predicate must be a function', 2)
  end
  return {
    __cyl_matcher = true,
    __name = label or 'match(predicate)',
    __cyl_match = function(_, actual)
      local ok, result = pcall(predicate, actual)
      return ok and result and true or false
    end,
  }
end

---Match a value by deep structural equality (same as expect.equal).
---@param expected any
---@return table
function is_api.value(expected)
  return {
    __cyl_matcher = true,
    __name = 'value(' .. format_argument(expected, {}) .. ')',
    __cyl_match = function(_, actual)
      return (expect.strict_eq(actual, expected))
    end,
  }
end

---Match a string containing the given plain substring.
---@param text string
---@return table
function is_api.contains(text)
  if type(text) ~= 'string' then
    error('cyl.is.contains: text must be a string', 2)
  end
  return {
    __cyl_matcher = true,
    __name = 'contains(' .. string.format('%q', text) .. ')',
    __cyl_match = function(_, actual)
      return type(actual) == 'string' and actual:find(text, 1, true) ~= nil
    end,
  }
end

---Match nil.
---@return table
function is_api.nil_value()
  return {
    __cyl_matcher = true,
    __name = 'nil',
    __cyl_match = function(_, actual) return actual == nil end,
  }
end

---Negate a matcher or deep-equal value.
---@param expected any
---@return table
function is_api.not_(expected)
  return {
    __cyl_matcher = true,
    __name = 'not(' .. (is_matcher(expected) and (expected.__name or 'matcher') or format_argument(expected, {})) .. ')',
    __cyl_match = function(_, actual)
      return not match_arg(expected, actual)
    end,
  }
end

local function make_setup_builder(mock_state, name, initial_args)
  local entry = {
    name = name,
    args = initial_args, -- nil means any args
    returns = nil,       -- packed return values
    throws = nil,
    calls_fn = nil,
    has_return = false,
  }
  mock_state.setups[#mock_state.setups + 1] = entry
  local builder = {}
  function builder:with(...)
    entry.args = pack_args(...)
    return self
  end

  function builder:returns(...)
    entry.returns = pack_args(...)
    entry.has_return = true
    entry.throws = nil
    entry.calls_fn = nil
    return self
  end

  function builder:throws(message)
    entry.throws = message or 'mock error'
    entry.has_return = false
    entry.calls_fn = nil
    return self
  end

  ---Call a function when the setup matches. Its return values are returned.
  function builder:calls(fn)
    if type(fn) ~= 'function' then error('setup:calls: fn must be a function', 2) end
    entry.calls_fn = fn
    entry.has_return = false
    entry.throws = nil
    return self
  end

  ---Alias for returns with no values (explicit nil/empty return).
  function builder:returns_nil()
    return self:returns(nil)
  end

  return builder
end

local function find_setup(mock_state, name, args)
  for i = #mock_state.setups, 1, -1 do
    local s = mock_state.setups[i]
    if s.name == name and args_match(s.args, args) then
      return s
    end
  end
  return nil
end

local function count_calls(mock_state, name, expected_args)
  local count = 0
  for _, call in ipairs(mock_state.calls) do
    if call.name == name and args_match(expected_args, call.args) then
      count = count + 1
    end
  end
  return count
end

local function make_verify_builder(mock_state, name, initial_args)
  local state = { name = name, args = initial_args }
  local builder = {}
  local function get_count()
    return count_calls(mock_state, state.name, state.args)
  end
  local function arg_desc()
    if state.args == nil then return 'any arguments' end
    return 'arguments ' .. format_call_args(state.args)
  end
  local function fail(msg)
    error(msg, 3)
  end
  function builder:with(...)
    state.args = pack_args(...)
    return self
  end

  function builder:called(n)
    local actual = get_count()
    if n == nil then
      if actual < 1 then
        fail(string.format('expected %s to be called with %s, but it was never called',
          tostring(state.name), arg_desc()))
      end
      return self
    end
    if type(n) ~= 'number' or n < 0 or n ~= math.floor(n) then
      error('verify:called: n must be a non-negative integer', 2)
    end
    if actual ~= n then
      fail(string.format('expected %s to be called %d time(s) with %s, got %d',
        tostring(state.name), n, arg_desc(), actual))
    end
    return self
  end

  function builder:times(n) return self:called(n) end

  function builder:once() return self:called(1) end

  function builder:never() return self:called(0) end

  function builder:at_least(n)
    if type(n) ~= 'number' or n < 0 or n ~= math.floor(n) then
      error('verify:at_least: n must be a non-negative integer', 2)
    end
    local actual = get_count()
    if actual < n then
      fail(string.format('expected %s to be called at least %d time(s) with %s, got %d',
        tostring(state.name), n, arg_desc(), actual))
    end
    return self
  end

  function builder:at_most(n)
    if type(n) ~= 'number' or n < 0 or n ~= math.floor(n) then
      error('verify:at_most: n must be a non-negative integer', 2)
    end
    local actual = get_count()
    if actual > n then
      fail(string.format('expected %s to be called at most %d time(s) with %s, got %d',
        tostring(state.name), n, arg_desc(), actual))
    end
    return self
  end

  return builder
end

---Create a Moq-style mock controller.
---The mock's `object` is a proxy table whose method/function calls are recorded.
---Method calls made as `obj:name(...)` have the self argument stripped automatically.
---@param name string|nil optional label used in messages
---@return table
function cyl.mock(name)
  local state = {
    name = name or 'mock',
    calls = {},
    setups = {},
  }

  local proxy = {}
  local controller = {
    object = proxy,
    _state = state,
  }

  local function record_and_dispatch(method_name, raw_args)
    local args = normalize_mock_args(proxy, raw_args)
    state.calls[#state.calls + 1] = {
      name = method_name,
      args = args,
      raw_args = raw_args,
    }
    local setup = find_setup(state, method_name, args)
    if not setup then return nil end
    if setup.throws ~= nil then
      error(tostring(setup.throws), 0)
    end
    if setup.calls_fn then
      return setup.calls_fn(unpack_args(args))
    end
    if setup.has_return then
      return unpack_args(setup.returns)
    end
    return nil
  end

  setmetatable(proxy, {
    __index = function(_, key)
      -- Return a callable that records calls for this key.
      local fn = function(...)
        return record_and_dispatch(key, pack_args(...))
      end
      -- Cache the function for identity stability (useful for callbacks).
      rawset(proxy, key, fn)
      return fn
    end,
    __tostring = function()
      return '<mock:' .. tostring(state.name) .. '>'
    end,
  })

  ---Setup an expectation for a named call.
  ---If extra arguments are passed, they are treated as expected arguments.
  ---Use :with(...) for explicit argument matching, including zero-arg matching.
  function controller:setup(method_name, ...)
    if type(method_name) ~= 'string' then
      error('mock:setup: method name must be a string', 2)
    end
    local n = select('#', ...)
    local initial_args = nil
    if n > 0 then initial_args = pack_args(...) end
    return make_setup_builder(state, method_name, initial_args)
  end

  ---Verify calls made to a named method.
  ---If extra arguments are passed, they are treated as expected arguments.
  ---Without argument constraints, verification matches calls with any arguments.
  function controller:verify(method_name, ...)
    if type(method_name) ~= 'string' then
      error('mock:verify: method name must be a string', 2)
    end
    local n = select('#', ...)
    local initial_args = nil
    if n > 0 then initial_args = pack_args(...) end
    return make_verify_builder(state, method_name, initial_args)
  end

  ---Return recorded calls. Optionally filter by method name.
  function controller:calls(method_name)
    if method_name == nil then return copy_array(state.calls) end
    if type(method_name) ~= 'string' then
      error('mock:calls: method name must be a string or nil', 2)
    end
    local out = {}
    for _, call in ipairs(state.calls) do
      if call.name == method_name then out[#out + 1] = call end
    end
    return out
  end

  ---Clear recorded calls (keeps setups).
  function controller:reset_calls()
    state.calls = {}
    return self
  end

  ---Clear setups and recorded calls.
  function controller:reset()
    state.calls = {}
    state.setups = {}
    return self
  end

  ---Assert that no calls were made, or no calls were made to the given method.
  function controller:verify_no_other_calls(method_name)
    if method_name ~= nil then
      if type(method_name) ~= 'string' then
        error('mock:verify_no_other_calls: method name must be a string or nil', 2)
      end
      local n = #self:calls(method_name)
      if n ~= 0 then
        error(string.format('expected no calls to %s, got %d', method_name, n), 2)
      end
      return self
    end
    if #state.calls ~= 0 then
      local names = {}
      for _, c in ipairs(state.calls) do names[#names + 1] = c.name .. format_call_args(c.args) end
      error('expected no calls, got: ' .. table.concat(names, ', '), 2)
    end
    return self
  end

  return controller
end

return cyl

--[[
Copyright (c) 2026 nickstambaugh.com

Permission is hereby granted, free of charge,
to any person obtaining a copy of this software and
associated documentation files (the "Software"),
to deal in the Software without restriction,
including without limitation the rights to use,
copy, modify, merge, publish, distribute, sublicense,
and/or sell copies of the Software, and to permit persons
to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies
or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS",
WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED,
INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
HOLDERS BE LIABLE FOR ANY CLAIM,
DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF
CONTRACT, TORT OR OTHERWISE,
ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE
OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
]]