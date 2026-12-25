#!/usr/bin/env bash
# PreToolUse hook: the Serena REPL runs any Python, which the Bash and secrets hooks do not see. This stops shell commands, direct file access and secret files in it. It guides the agent, it is not a sandbox.
# Exit 2 sends the message on stderr back to Claude.
set -u

code=$(jq -r '.tool_input.code // ""')

# Python ways to run a command or open a file. "open" needs a quote after it, so Dart or TypeScript code with its own open() can be edited.
escape='subprocess|importlib|__import__|pathlib|shutil|os\.(system|popen|exec|spawn|remove|unlink|environ)|(^|[^[:alnum:]_.])(import[[:space:]]+os|from[[:space:]]+os[[:space:].]|open\([[:space:]]*[rbf]?["'\''])'
if [[ "$code" =~ $escape ]]; then
  echo 'In the Serena REPL use only the facades of s (s.lsp, s.fs, s.edit, s.mem). Run commands with Bash and read other files with Read.' >&2
  exit 2
fi

secret='(^|[^[:alnum:]_])\.env($|[^[:alnum:]_.]|\.(local|development|production|staging|test))|\.pem|id_rsa|id_ed25519|secrets/'
if [[ "$code" =~ $secret ]]; then
  echo 'Blocked: secret file access. Ask user first.' >&2
  exit 2
fi

# The mode of s.edit.replace_content and s.edit.replace_in_files. The search of s.fs takes no mode, so it stays allowed.
if [[ "$code" =~ [\"\']regex[\"\'] ]]; then
  echo 'Regex mode is disabled in this repo. Use mode "literal" in s.edit.replace_content and s.edit.replace_in_files.' >&2
  exit 2
fi

exit 0
