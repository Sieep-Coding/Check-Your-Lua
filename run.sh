#!/bin/sh
# Test runner for Check Your Lua projects.
#
# Settings (environment variables):
#   LUA     Lua interpreter            (default: lua)
#   LUACOV  LuaCov report generator    (default: luacov)
#   TESTS   test files or globs        (default: tests.lua tests/controls.lua)
#
# Examples:
#   ./run.sh test
#   ./run.sh test --filter="user" --stop-on-fail
#   TESTS="spec/*_spec.lua" LUA=lua5.4 ./run.sh coverage

set -eu

LUA="${LUA:-lua}"
LUACOV="${LUACOV:-luacov}"
TESTS="${TESTS:-tests.lua tests/controls.lua}"

usage() {
    echo "Usage: $0 {test|coverage|clean|help} [test flags...]"
}

# run_each "<interpreter options>" [test flags...]
# Runs every test file, then fails if any of them failed.
run_each() {
    options=$1
    shift
    status=0
    for file in $TESTS; do
        $LUA $options "$file" "$@" || status=1
    done
    return "$status"
}

run_tests() {
    echo "Running tests..."
    run_each "" "$@"
}

run_coverage() {
    echo "Running coverage..."
    rm -f luacov.stats.out luacov.report.out

    result=0
    run_each "-lluacov" "$@" || result=1

    $LUACOV
    sed -n "/^Summary\$/,\$p" luacov.report.out
    return "$result"
}

clean() {
    echo "Cleaning up..."
    rm -f luacov.stats.out luacov.report.out
}

command="${1:-}"
[ $# -gt 0 ] && shift

case "$command" in
    test)     run_tests "$@" ;;
    coverage) run_coverage "$@" ;;
    clean)    clean ;;
    help)     usage ;;
    *)        usage; exit 1 ;;
esac