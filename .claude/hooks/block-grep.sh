#!/usr/bin/env bash
# PreToolUse hook: blocks the Grep tool, and in Bash the grep-family and sed commands and reading code files and memories with cat and similar.
# Exit 2 sends the message on stderr back to Claude.
set -u

input=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$input")

message='grep and sed are disabled in this repo. Use serena_repl: s.fs.search_for_pattern (text), s.lsp.find_symbol (names), s.lsp.find_referencing_symbols (usages), s.fs.find_file (file names), s.fs.read_file (whole file), s.edit.replace_content (edit).'

if [ "$tool" = "Grep" ]; then
  echo "$message" >&2
  exit 2
fi

[ "$tool" = "Bash" ] || exit 0

command=$(jq -r '.tool_input.command // ""' <<<"$input")

# Command position: line start, after a pipe or separator, a subshell, or a wrapper such as xargs, sudo, env, rtk, exec.
position='(^|[|;&(`'$'\n'']|\$\(|(^|[[:space:]])(xargs|sudo|env|rtk|bypass|exec|-exec|-execdir|time|command|nice)[[:space:]]+|git[[:space:]]+)[[:space:]]*'
pattern="$position"'(grep|egrep|fgrep|rg|ag|ack|sed)([[:space:]]|$)'

if [[ "$command" =~ $pattern ]]; then
  echo "$message" >&2
  exit 2
fi

# A file reader with a code file among its own arguments. Other files, and output piped into head or tail, stay allowed.
pattern="$position"'(cat|bat|head|tail|less|more|nl|awk)[[:space:]][^|;&'$'\n'']*\.(dart|ts|js|mjs)([^[:alnum:].]|$)'

if [[ "$command" =~ $pattern ]]; then
  echo 'Reading code files with cat, head, tail or awk is disabled in this repo. Use serena_repl: s.lsp.get_symbols_overview first, then s.lsp.find_symbol with include_body. Use s.fs.read_file only when the full file is needed.' >&2
  exit 2
fi

pattern="$position"'(cat|bat|head|tail|less|more|nl|awk)[[:space:]][^|;&'$'\n'']*\.serena/memories/'

if [[ "$command" =~ $pattern ]]; then
  echo 'Reading memories with cat and similar is disabled in this repo. Use serena_repl: s.mem.read_memory.' >&2
  exit 2
fi

exit 0
