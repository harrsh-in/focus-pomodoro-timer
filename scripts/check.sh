#!/usr/bin/env bash
# One command for the whole gate: format the code, then verify with no fixing. Verifying steps all run so one pass lists every failure.
set -u

cd "$(dirname "$0")/.." || exit

failed_steps=()

run_step() {
  local title="$1"
  shift
  printf '\n\033[1m==> %s\033[0m\n' "$title"
  if ! "$@"; then
    failed_steps+=("$title")
  fi
}

# Every line of the app must run in a test.
check_coverage() {
  awk -F: '
    /^SF:/ { file = $2 }
    /^DA:/ {
      split($2, line, ",")
      found++
      if (line[2] > 0) hit++
      else print "Not tested: " file ":" line[1]
    }
    END {
      printf "Line coverage: %d of %d\n", hit, found
      exit found == 0 || hit != found
    }' coverage/lcov.info
}

# An old report must not pass for a test run that failed.
rm -f coverage/lcov.info

run_step "Dart format" dart format .
run_step "Flutter analyze" flutter analyze
run_step "Flutter test" flutter test --coverage
run_step "Flutter coverage" check_coverage

if [ "${#failed_steps[@]}" -gt 0 ]; then
  printf '\n\033[1;31mFailed steps:\033[0m\n'
  printf '  - %s\n' "${failed_steps[@]}"
  exit 1
fi

printf '\n\033[1;32mEvery step passed.\033[0m\n'
