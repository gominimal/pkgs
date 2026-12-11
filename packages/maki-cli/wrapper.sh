#!/bin/bash
set -u

real=/usr/libexec/maki/maki
primer=/usr/share/maki/minimal/primer.md

# True when the primer should be appended. Options that take a value are
# skipped together with that value, as clap does, so the first remaining
# non-flag argument is the subcommand or the initial prompt. Subcommands other
# than acp reject --append-system-prompt.
wants_primer() {
  [ -r "$primer" ] || return 1
  [ -x /usr/bin/min ] || return 1
  [ -z "${MINIMAL_MAKI_NO_PLUGIN+x}" ] || return 1

  local arg skip=0 positional=0 reject=0
  for arg in "$@"; do
    if [ "$skip" = 1 ]; then
      skip=0
      continue
    fi
    case $arg in
      --) break ;;
      --append-system-prompt | --append-system-prompt=*) return 1 ;;
      -m | --model | -r | -s | --resume | --session | --image | --output-format | \
        --input-format | --session-id | --max-turns | --max-budget-usd | \
        --system-prompt | --permission-mode | --allowed-tools | --allowedTools | \
        --disallowed-tools | --disallowedTools | --background-timeout | \
        --permission-prompt-tool | --fallback-model | --settings | \
        --setting-sources | --add-dir | --mcp-config | --tools | --betas | \
        --max-thinking-tokens | --effort | --json-schema | --thinking | \
        --thinking-display)
        skip=1
        ;;
      -*) ;;
      *)
        if [ "$positional" = 0 ]; then
          positional=1
          case $arg in
            auth | models | session | index | mcp | update | rollback | prompt | \
              migrate | trust | help)
              reject=1
              ;;
          esac
        fi
        ;;
    esac
  done
  [ "$reject" = 0 ]
}

if wants_primer "$@"; then
  exec "$real" --append-system-prompt "$(< "$primer")" "$@"
fi
exec "$real" "$@"
