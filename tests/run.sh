#!/usr/bin/env bash
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CHECK="$ROOT/bin/tomlcheck"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

failures=0

pass() { printf 'ok - %s\n' "$1"; }
fail() { printf 'not ok - %s\n' "$1"; failures=$((failures + 1)); }

run_expect() {
  local expected=$1
  local name=$2
  shift 2
  local status
  "$@" >"$TMP/stdout" 2>"$TMP/stderr"
  status=$?
  if (( status == expected )); then
    pass "$name"
  else
    fail "$name"
    printf '  expected exit %s, got %s\n' "$expected" "$status"
    sed 's/^/  /' "$TMP/stderr"
  fi
}

cat >"$TMP/valid.toml" <<'EOF'
title = "service"
[service]
name = "api"
port = 8080
[[routes]]
path = "/health"
[[routes]]
path = "/metrics"
EOF

cat >"$TMP/duplicate.toml" <<'EOF'
title = "service"
[service]
name = "api"
name = "worker"
EOF

cat >"$TMP/table.toml" <<'EOF'
[service]
name = "api"
[service]
port = 8080
EOF

cat >"$TMP/broken.toml" <<'EOF'
title = "service"
not a pair
EOF

run_expect 0 "valid file passes" "$CHECK" "$TMP/valid.toml"
if grep -q '^ok ' "$TMP/stdout"; then pass "ok line printed"; else fail "ok line printed"; fi
run_expect 1 "duplicate key fails" "$CHECK" "$TMP/duplicate.toml"
if grep -q 'duplicate key service.name' "$TMP/stderr"; then pass "duplicate key reported"; else fail "duplicate key reported"; fi
run_expect 0 "duplicate table is tolerated" "$CHECK" "$TMP/table.toml"
run_expect 1 "strict duplicate table fails" "$CHECK" --strict "$TMP/table.toml"
run_expect 1 "malformed line fails" "$CHECK" "$TMP/broken.toml"
if grep -q 'expected key = value' "$TMP/stderr"; then pass "malformed line reported"; else fail "malformed line reported"; fi
run_expect 0 "quiet valid file passes" "$CHECK" --quiet "$TMP/valid.toml"
if [[ -s "$TMP/stdout" ]]; then fail "quiet suppresses ok line"; else pass "quiet suppresses ok line"; fi
cat >"$TMP/ignore.yml" <<EOF
ignore:
  - $TMP/duplicate.toml
EOF
run_expect 0 "ignored path is skipped" "$CHECK" --config "$TMP/ignore.yml" "$TMP/duplicate.toml"

if (( failures > 0 )); then
  printf '%d test(s) failed\n' "$failures"
  exit 1
fi
printf 'all tests passed\n'
