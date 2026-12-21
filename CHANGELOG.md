# Changelog

## 1.2.0 - 2026-12-21

- Add `cyl.inline_data(...)` and `cyl.theory(name, callback, ...)` for independent, parameterized test cases.
- Include each data row's case number and argument values in its test name; report malformed attributes and detectable argument-count mismatches as failed cases.
- Ensure teardown hooks execute after setup/test errors, report hook errors without aborting later tests, and print a final summary when stopping on the first failure.
- Clear nested suite names after leaving a `describe` block and restore suite state when a suite callback errors.
- Fix cyclic-table comparison, color flags, invalid test/filter handling, NaN numeric assertions, and invalid `expect.length` inputs.
- Keep existing `it(name, callback, enabled)` calls and assertion APIs compatible.

## 1.1.0

- Add numeric, type, pattern, containment, length, and error assertions.
- Define predictable parent-first setup and child-first teardown hook order.
