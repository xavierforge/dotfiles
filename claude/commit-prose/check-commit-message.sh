#!/usr/bin/env bash
# Claude Code PostToolUse hook for Bash: after a `git commit`, read the message
# of the commit just made and tell the agent when its body was broken at a
# column width (the global rule is one line per paragraph or list item).
# Exit 2 hands stderr back to the agent; every other path exits 0 in silence.
command -v jq >/dev/null 2>&1 || exit 0
input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
case "$cmd" in *"git commit"*|*"git "*" commit"*) ;; *) exit 0 ;; esac
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

# Only a commit made by this very call: one that failed leaves an older HEAD.
now="$(date +%s)"
made="$(git log -1 --format=%ct 2>/dev/null)" || exit 0
[ -n "$made" ] && [ $((now - made)) -le 120 ] || exit 0

# A line was wrapped when it is not the end of its paragraph, sits near a usual
# wrap width, does not end a sentence, and the next line simply carries on
# (not a list item, not indented, not a trailer). Reads message bodies on
# stdin, each preceded by a line holding only \001. mode=lines prints up to
# three wrapped lines; mode=count prints "<bodies> <wrapped bodies>".
wrapped() {
  awk -v mode="$1" '
    function starts_unit(s) {
      return s ~ /^[ \t]/ || s ~ /^([-*+]|[0-9]+[.)]) / || s ~ /^[A-Za-z-]+: / || s ~ /^(```|>|#)/
    }
    function flush(   i, a, b, n, hit, any) {
      hit = 0; any = 0
      for (i = 1; i <= cnt; i++) if (line[i] != "") any = 1
      for (i = 1; i < cnt; i++) {
        a = line[i]; b = line[i + 1]
        if (a == "" || b == "" || starts_unit(b)) continue
        if (a ~ /^(```|>|#)/ || a ~ /^[ \t]/) continue
        n = length(a)
        if (n >= 50 && n <= 80 && a !~ /[.:!?;)]$/) {
          hit = 1
          if (mode == "lines" && shown < 3) { print "  " a; shown++ }
        }
      }
      if (any) { bodies++; if (hit) wraps++ }
      cnt = 0
    }
    $0 == "\001" { flush(); next }
    { line[++cnt] = $0 }
    END { flush(); if (mode == "count") print bodies + 0, wraps + 0 }'
}

bad="$(git log -1 --format='%x01%n%b' | wrapped lines)"
[ -n "$bad" ] || exit 0

# Wrapping at 72 columns is the older git convention and many projects keep it.
# `git config hooks.commitProse skip` silences this check for a repository and
# `check` forces it. With neither, the repository's own history decides: when
# most recent commits with a body are wrapped, that is the project's style.
case "$(git config --get hooks.commitProse 2>/dev/null)" in
  skip) exit 0 ;;
  check) ;;
  *)
    if git rev-parse -q --verify HEAD~1 >/dev/null 2>&1; then
      read -r bodies wraps <<<"$(git log -50 --no-merges --format='%x01%n%b' HEAD~1 | wrapped count)"
      [ "${bodies:-0}" -ge 5 ] && [ $((wraps * 2)) -gt "$bodies" ] && exit 0
    fi ;;
esac

{
  echo "The message body of the commit just made ($(git log -1 --format=%h)) is hard-wrapped: these lines break in the middle of a sentence."
  echo "$bad"
  echo "This repository's history writes each paragraph and each list item as one line. If this commit is not pushed, fix it now with git commit --amend; if it is pushed, leave it and write the next ones that way."
} >&2
exit 2
