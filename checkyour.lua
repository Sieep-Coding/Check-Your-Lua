--[[
CHECK YOUR LUA - Minimal Lua Testing Framework
Nick Stambaugh - nickstambaugh@proton.me
https://github.com/sieep-coding/Check-Your-Lua
https://nickstambaugh.com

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


local VERSION = "1.2.0"

local ESC = string.char(27)
local color_codes = {
  reset   = ESC .. '[0m',
  bright  = ESC .. '[1m',
  red     = ESC .. '[31m',
  green   = ESC .. '[32m',
  yellow  = ESC .. '[33m',
  blue    = ESC .. '[34m',
  magenta = ESC .. '[35m',
  cyan    = ESC .. '[36m',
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


local last_succeeded  = false
local level           = 0
local successes       = 0
local total_successes = 0
local failures        = 0
local total_failures  = 0
local skipped         = 0
local total_skipped   = 0
local start           = 0
local befores         = {}
local afters          = {}
local names           = {}
local cyl_start       = os.clock()


local color_enabled = getboolenv('CYL_COLOR', true)
local cyl = {
  version        = VERSION,
  color          = color_enabled,
  quiet          = getboolenv('CYL_QUIET', false),
  show_traceback = getboolenv('CYL_SHOW_TRACEBACK', true),
  show_error     = getboolenv('CYL_SHOW_ERROR', true),
  stop_on_fail   = getboolenv('CYL_STOP_ON_FAIL', false),
  utf8term       = getboolenv('CYL_UTF8TERM', is_utf8term()),
  filter         = os.getenv('CYL_FILTER') or '',
  seconds        = os.clock,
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
    local name, value
    if type(opt) ~= 'string' then
      -- Ignore malformed entries in custom argument tables.
    elseif opt:find('^%-%-filter=') then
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
        if t == 'boolean' or t == 'string' then
          cyl[name] = value
        end
      end
    end
  end
end

local function error_handler(err)
  return debug.traceback(tostring(err), 2)
end

local function print_test_name(name)
  local io_write = io.write
  for _, descname in ipairs(names) do
    io_write(colors.magenta, descname, colors.reset, ' | ')
  end
  io_write(colors.bright, name, colors.reset)
end

local function print_error_line(err)
  local info = debug.getinfo(3) or {}
  local io_write = io.write
  io_write(' (', colors.blue, info.short_src or '?', colors.reset,
    ':', colors.bright, info.currentline or '?', colors.reset)
  if err and cyl.show_traceback and info.short_src and info.currentline then
    local fnsrc = info.short_src .. ':' .. info.currentline
    for cap1, cap2 in err:gmatch('\t[^\n:]+:(%d+): in function <([^>]+)>\n') do
      if cap2 == fnsrc then
        io_write('/', colors.bright, cap1, colors.reset)
        break
      end
    end
  end
  io_write(')')
end


---Group related tests under a named block.
---@param name string
---@param func function
function cyl.describe(name, func)
  if type(name) ~= 'string' then error('describe: name must be a string', 2) end
  if type(func) ~= 'function' then error('describe: callback must be a function', 2) end

  if level == 0 then
    failures  = 0
    successes = 0
    skipped   = 0
    start     = cyl.seconds()
  end

  level = level + 1
  names[level] = name
  local ok, err = xpcall(func, error_handler)
  afters[level]  = nil
  befores[level] = nil
  names[level]   = nil
  level          = level - 1

  if level == 0 and not cyl.quiet and (successes > 0 or failures > 0) then
    local iw = io.write
    iw(failures == 0 and colors.green or colors.red, '[====] ',
      colors.magenta, name, colors.reset, ' | ',
      colors.green, successes, colors.reset, ' passed / ')
    if skipped > 0 then iw(colors.yellow, skipped, colors.reset, ' skipped / ') end
    if failures > 0 then iw(colors.red, failures, colors.reset, ' failed / ') end
    iw(colors.bright, string.format('%.6f', cyl.seconds() - start), colors.reset, 's\n')
  end
  if not ok then error(err, 0) end
end

---Define a single test case inside a describe block.
---@param name    string
---@param func    function
---@param enabled boolean|nil  pass `false` to skip
function cyl.it(name, func, enabled)
  if type(name) ~= 'string' then error('it: name must be a string', 2) end
  if type(func) ~= 'function' then error('it: callback must be a function', 2) end

  local filter_error
  if cyl.filter and cyl.filter ~= '' then
    local fullname = table.concat(names, ' | ') .. ' | ' .. name
    local ok, matched = pcall(string.match, fullname, cyl.filter)
    if not ok then
      filter_error = 'invalid CYL_FILTER pattern: ' .. tostring(matched)
    elseif not matched then
      return
    end
  end

  local iw = io.write
  if enabled == false and not filter_error then
    if not cyl.quiet then
      iw(colors.yellow, '[SKIP] ', colors.reset)
      print_test_name(name)
      iw('\n')
    else
      local dot = (cyl.utf8term and colors.yellow ~= '') and QUIET_DOT or ' o '
      iw(colors.yellow, dot, colors.reset)
    end
    skipped       = skipped + 1
    total_skipped = total_skipped + 1
    return
  end

  local errors = {}
  local function run_hook(fn)
    local ok, err = xpcall(function() fn(name) end, error_handler)
    if not ok then errors[#errors + 1] = tostring(err) end
    return ok
  end

  if filter_error then
    errors[#errors + 1] = filter_error
  else
    local setup_ok = true
    for i = 0, level do
      for _, fn in ipairs(befores[i] or {}) do
        if not run_hook(fn) then setup_ok = false; break end
      end
      if not setup_ok then break end
    end

    if setup_ok then
      local ok, err
      if cyl.show_traceback then
        ok, err = xpcall(func, error_handler)
      else
        ok, err = pcall(func)
      end
      if not ok then errors[#errors + 1] = tostring(err) end
    end
  end

  -- Teardown runs even if setup or the test failed. Run every teardown so one
  -- broken cleanup hook cannot prevent the remaining hooks from releasing state.
  for i = level, 0, -1 do
    for _, fn in ipairs(afters[i] or {}) do run_hook(fn) end
  end

  local success = #errors == 0
  local err = not success and table.concat(errors, '\n--- additional failure ---\n') or nil
  if success then
    successes       = successes + 1
    total_successes = total_successes + 1
  else
    failures       = failures + 1
    total_failures = total_failures + 1
  end

  if not cyl.quiet then
    iw(success and colors.green or colors.red,
      success and '[PASS] ' or '[FAIL] ', colors.reset)
    print_test_name(name)
    if not success then print_error_line(err) end
    iw('\n')
  else
    if success then
      local dot = (cyl.utf8term and colors.green ~= '') and QUIET_DOT or ' o '
      iw(colors.green, dot, colors.reset)
    else
      iw(last_succeeded and '\n' or '', colors.red, '[FAIL] ', colors.reset)
      print_test_name(name)
      print_error_line(err)
      iw('\n')
    end
  end

  if err and cyl.show_error then
    if colors.blue ~= '' then
      local ef, el, em, rest = err:match('^([^:\n]+):(%d+): ([^\n]+)(.*)')
      if ef and el and em and rest then
        iw(colors.blue, ef, colors.reset, ':', colors.bright, el, colors.reset, ': ')
        iw(em:match('^%w([^:]*)$') and (colors.red .. em .. colors.reset) or em)
        err = rest
      end
    end
    iw(err, '\n\n')
  end
  io.flush()

  last_succeeded = success
  if not success and cyl.stop_on_fail then
    if cyl.quiet then iw('\n') end
    io.flush()
    cyl.report()
    cyl.exit()
  end
end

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

---Register a function to run before each `it` in the current `describe`.
---@param func function
function cyl.before(func)
  if type(func) ~= 'function' then error('before: callback must be a function', 2) end
  if not befores[level] then befores[level] = {} end
  table.insert(befores[level], func)
end

---Register a function to run after each `it` in the current `describe`.
---@param func function
function cyl.after(func)
  if type(func) ~= 'function' then error('after: callback must be a function', 2) end
  if not afters[level] then afters[level] = {} end
  table.insert(afters[level], func)
end

function cyl.cleanbefores(func)
  local lb = befores[level]
  if not lb then return end
  for i, fn in ipairs(lb) do
    if fn == func then
      table.remove(lb, i); return
    end
  end
end

function cyl.cleanafter(func)
  local la = afters[level]
  if not la then return end
  for i, fn in ipairs(la) do
    if fn == func then
      table.remove(la, i); return
    end
  end
end

---Print a final summary line.
function cyl.report()
  local now     = cyl.seconds()
  local elapsed = now - (cyl_start or now)
  io.write(
    colors.green, total_successes, colors.reset, ' passed / ',
    colors.yellow, total_skipped, colors.reset, ' skipped / ',
    colors.red, total_failures, colors.reset, ' failed / ',
    colors.bright, string.format('%.6f', elapsed), colors.reset, 's\n'
  )
  io.flush()
end

---Exit the process with code 0 (all pass) or 1 (any failure).
function cyl.exit()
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
  if not ok then error(err, 2) end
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
