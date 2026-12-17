#!/bin/bash
# Lints Ruby files with the linter their project uses. Prints the offenses and
# exits 1 if there are any.
#
# Usage: ruby-lint.sh <project directory> <file>...

# Load rvm if present so the cd below picks up the project's
# .ruby-version/.ruby-gemset even when the hook runs outside a login shell.
[ -s "$HOME/.rvm/scripts/rvm" ] && source "$HOME/.rvm/scripts/rvm"

cd "$1" || exit 0
shift

if [ -f .standard.yml ]; then
  linter=standardrb
  extra_args=""
elif [ -f .rubocop.yml ]; then
  linter=rubocop
  extra_args="--force-exclusion"
else
  exit 0
fi

# Returns 0 on clean, 2 on offenses ($output holds them), 1 on tool failure
# (bundler not set up, missing gems, etc.).
run_lint() {
  output=$("$@" $extra_args "${files[@]}" 2>&1)
  [ $? -eq 0 ] && return 0
  printf '%s\n' "$output" | grep -qE ':[0-9]+:[0-9]+:' && return 2
  return 1
}

files=("$@")
run_lint bundle exec "$linter"
result=$?

# The project bundle may be broken or not installed; fall back to a globally
# installed linter so offenses still surface.
if [ $result -eq 1 ] && command -v "$linter" >/dev/null 2>&1; then
  run_lint "$linter"
  result=$?
fi

if [ $result -eq 2 ]; then
  printf '%s\n' "$output"
  exit 1
fi

exit 0
