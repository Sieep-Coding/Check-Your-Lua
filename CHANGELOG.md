# Changelog

## 1.4.0 - 2026-12-26

- Add Moq-style mocking with `cyl.mock()`, including setup/returns/throws/calls, call verification, argument matchers (`cyl.is.*`), call inspection, and reset helpers.

## 1.3.0 - 2026-12-21

- Add once-per-suite `before_all()` and `after_all()` hooks with nested ordering and cleanup after setup failures.
- Add callable `it.skip()` / `it.only()` controls, skip reasons, and focus-aware filtering while preserving legacy `it(name, fn, enabled)` calls.
- Add `expect.same()`, `expect.empty()`, `expect.one_of()`, and inheritance-aware `expect.instance_of()` assertions; include expected/actual table snapshots for equality failures.
- Register then run tests at `report()` time to support focus, listing, and deterministic seeded ordering. Capture per-test duration and emit optional JSON reports.
- Add `--verbose`, `--list`, `--fail-fast`, `--seed=N`, and `--json` CLI/environment controls.
- Add runner control regression checks and include them in the default Make and shell test runners.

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
