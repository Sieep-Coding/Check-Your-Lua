# Examples

Run these from the repository root so `require("checkyour")` resolves to `./checkyour.lua`:

```bash
lua examples/basic.lua
```

## By library aspect

- **Basic test structure** — [`basic.lua`](./basic.lua)  
  `describe` / `it` / `expect`, `parseargs()`, `report()`, `exit()`.

- **Lifecycle hooks** — [`hooks.lua`](./hooks.lua)  
  Per-test `before`/`after`, suite `before_all`/`after_all`, nested scope order, teardown behavior.

- **Parameterized tests** — [`parameterized.lua`](./parameterized.lua)  
  `cyl.theory` + `cyl.inline_data`, nil/complex arguments, independent case reporting.

- **Assertions** — [`assertions.lua`](./assertions.lua)  
  Equality/identity, truthiness, numeric comparisons, strings/tables, errors, class checks.

- **Mocking (Moq-style)** — [`mocking.lua`](./mocking.lua)  
  `cyl.mock()`, `setup`/`returns`/`throws`/`calls`, `cyl.is.*` matchers, `verify` counts, call inspection/reset.

- **Test selection/control flow** — [`control_flow.lua`](./control_flow.lua)  
  `it.skip(reason)`, legacy `it(name, fn, false)`, `it.only`, and `--filter`/`--list`.

- **Runner options** — [`runner_options.lua`](./runner_options.lua)  
  Programmatic config + CLI flags (`--list`, `--filter`, `--verbose`, `--json`, `--seed`, `--fail-fast`, etc.).

- **Custom assertions** — [`custom_assertions.lua`](./custom_assertions.lua)  
  Reusable assertions built on `expect.strict_eq()` and `expect.tohstring()`.

## Useful CLI combos

```bash
lua examples/runner_options.lua --list
lua examples/runner_options.lua --filter="math" --verbose
lua examples/runner_options.lua --seed=123
lua examples/runner_options.lua --json
lua examples/control_flow.lua --filter="runs"
```
