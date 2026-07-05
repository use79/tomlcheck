#!/usr/bin/env bash
# Shared helpers for bin/tomlcheck.

CONFIG_STRICT=""
CONFIG_IGNORE=()

trim_text() {
  local s=$1
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

load_config() {
  local file=$1
  local line
  local in_ignore=0
  if [[ ! -f $file ]]; then
    printf 'config not found: %s\n' "$file" >&2
    exit 2
  fi
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%%#*}
    line=$(trim_text "$line")
    [[ -z $line ]] && continue
    if [[ $line =~ ^strict:[[:space:]]*(true|false)$ ]]; then
      CONFIG_STRICT=${BASH_REMATCH[1]}
      in_ignore=0
    elif [[ $line =~ ^ignore:[[:space:]]*$ ]]; then
      in_ignore=1
    elif (( in_ignore == 1 )) && [[ $line =~ ^-[[:space:]]*(.+)$ ]]; then
      CONFIG_IGNORE+=("${BASH_REMATCH[1]}")
    else
      in_ignore=0
    fi
  done < "$file"
  if [[ $CONFIG_STRICT == true ]]; then
    STRICT=1
  elif [[ $CONFIG_STRICT == false ]]; then
    STRICT=0
  fi
}

should_ignore() {
  local path=$1
  local pattern
  ((${#CONFIG_IGNORE[@]})) || return 1
  for pattern in "${CONFIG_IGNORE[@]}"; do
    # shellcheck disable=SC2053
    [[ $path == $pattern ]] && return 0
  done
  return 1
}

check_file() {
  local file=$1
  local output
  local status
  output=$(awk -v strict="$STRICT" '
    function trim(s) {
      sub(/^[[:space:]]+/, "", s)
      sub(/[[:space:]]+$/, "", s)
      return s
    }
    function strip_comment(s,    i, c, q, out, dq, apos) {
      dq = sprintf("%c", 34)
      apos = sprintf("%c", 39)
      q = ""
      out = ""
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (q == "") {
          if (c == "#") break
          if (c == dq || c == apos) q = c
          out = out c
        } else {
          out = out c
          if (c == q) q = ""
        }
      }
      return out
    }
    function key_name(s,    p) {
      p = index(s, "=")
      if (p == 0) return ""
      return trim(substr(s, 1, p - 1))
    }
    function header_name(s) {
      if (substr(s, 1, 2) == "[[") {
        return trim(substr(s, 3, length(s) - 4))
      }
      return trim(substr(s, 2, length(s) - 2))
    }
    BEGIN { current = ""; errors = 0 }
    {
      line = strip_comment($0)
      line = trim(line)
      if (line == "") next
      if (substr(line, 1, 1) == "[") {
        if (substr(line, 1, 2) == "[[") {
          if (substr(line, length(line) - 1, 2) != "]]") {
            print FILENAME ":" FNR ": malformed array table header"
            errors++
            next
          }
          name = header_name(line)
          array_index[name]++
          current = name "[" array_index[name] "]"
          next
        }
        if (substr(line, length(line), 1) != "]") {
          print FILENAME ":" FNR ": malformed table header"
          errors++
          next
        }
        name = header_name(line)
        if (name in tables) {
          if (strict == 1) {
            print FILENAME ":" FNR ": duplicate table " name
            errors++
          }
        } else {
          tables[name] = 1
        }
        current = name
        next
      }
      if (index(line, "=") == 0) {
        print FILENAME ":" FNR ": expected key = value"
        errors++
        next
      }
      key = key_name(line)
      if (key == "") {
        print FILENAME ":" FNR ": empty key"
        errors++
        next
      }
      full = (current == "" ? key : current "." key)
      if (full in seen) {
        print FILENAME ":" FNR ": duplicate key " full
        errors++
      } else {
        seen[full] = FNR
      }
    }
    END { exit (errors > 0 ? 1 : 0) }
  ' "$file")
  status=$?
  if [[ -n $output ]]; then
    printf '%s\n' "$output" >&2
  fi
  if (( status == 0 )); then
    if (( QUIET == 0 )); then
      printf 'ok %s\n' "$file"
    fi
    return 0
  fi
  return 1
}
