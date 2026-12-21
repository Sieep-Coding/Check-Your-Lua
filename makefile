# Test targets for Check Your Lua projects.
#
# Override any setting on the command line:
#   make test ARGS='--filter="user" --stop-on-fail'
#   make coverage TESTS="spec/*_spec.lua" LUA=lua5.4

LUA    ?= lua
LUACOV ?= luacov
TESTS  ?= tests.lua tests/controls.lua
ARGS   ?=

.PHONY: test coverage clean

# Run every test file, then fail if any of them failed
test:
	@status=0; for file in $(TESTS); do \
		$(LUA) "$$file" $(ARGS) || status=1; \
	done; exit $$status

# Same, with LuaCov; the report is printed even when tests fail
coverage:
	@rm -f luacov.stats.out luacov.report.out
	@status=0; for file in $(TESTS); do \
		$(LUA) -lluacov "$$file" $(ARGS) || status=1; \
	done; \
	$(LUACOV) || exit 1; \
	sed -n '/^Summary$$/,$$p' luacov.report.out; \
	exit $$status

clean:
	rm -f luacov.stats.out luacov.report.out