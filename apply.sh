#!/bin/sh
# Copies the blueprint and its files into a project, or updates them there. Needs only git and awk.
#   sh <folder of this repository>/apply.sh          from the top folder of a project: the first setup, or an update
#   sh <folder of this repository>/apply.sh 2        the same, and adds the files of stage 2 (or 3, which brings the files for releases too, or release)
#   sh <folder of this repository>/apply.sh light    a smaller way of working (or yolo), or full to go back to all of it: part 3.10 of the blueprint
#   sh apply.sh here                                 in a repository made with "Use this template": turns it into a project. Add light or yolo for a small one
# Changes on both sides are merged, and where they clash the new file ends in ".new". A file counts as changed by the
# project when it differs from the copy inside docs/blueprint.md, so never edit that copy.
# Files named in docs/blueprint-skip (one path, folder or pattern a line) are left alone: for a project with its own tools.
set -eu
fail() { echo "STOPPED: $*" >&2; exit 1; }
src=$(cd "$(dirname "$0")" && pwd -P)
want=${1:-}
case $want in ''|1|2|3|release|here|full|light|yolo) ;; *) fail "usage: apply.sh [1|2|3|release|full|light|yolo|here [light|yolo]]" ;; esac
case "$want ${2:-}" in *' '|'here full'|'here light'|'here yolo') ;; *) fail "usage: only 'here' takes a second word: full, light or yolo" ;; esac
top=$(git rev-parse --show-toplevel 2> /dev/null) || fail "run this inside a git repository (git init -b main)"
cd "$top"
clean() { [ -z "$(git status --porcelain)" ] || fail "commit your work first, so that every change can be undone"; }

if [ "$want" = here ]; then
  clean; [ "$src" = "$(pwd -P)" ] || fail "'here' works only with the apply.sh of the repository made from the template: run 'sh apply.sh here' in its top folder"
  case $(git remote get-url origin 2> /dev/null | tr A-Z a-z | sed 's/\/$//; s/\.git$//') in
    *[:/]jannelaiho/agent-blueprint) fail "this is the blueprint itself, not a project made from it" ;;
  esac
  [ "$(git rev-parse --is-shallow-repository)" = false ] || fail "run 'git fetch --unshallow' first"
  git diff --quiet "$(git rev-list --max-parents=0 HEAD | tail -n 1)" HEAD ||
    fail "this repository has changed since it was made. Delete what belongs to the blueprint yourself, then run apply.sh from a clone of the blueprint"
  copy=$(mktemp -d); cp apply.sh agent-blueprint.md "$copy/"
  git rm -rq --ignore-unmatch README.md LICENSE CLAUDE.md AGENTS.md apply.sh agent-blueprint.md tests .github plugin .claude-plugin
  # What tests/own.sh leaves behind would keep the project's own tools/ out of git.
  [ ! -f tools/.from-blueprint ] || rm -r tools
  exclude=$(git rev-parse --git-path info/exclude)
  if grep -qsx '/tools/' "$exclude"; then grep -vx '/tools/' "$exclude" > "$copy/exclude" || true; cat "$copy/exclude" > "$exclude"; fi
  echo "removed  the blueprint's own files"
  APPLY_COPY=$copy exec sh "$copy/apply.sh" "${2:-1}"
fi
[ "$src" != "$(pwd -P)" ] || fail "run this from your project's folder, or 'sh apply.sh here' in a repository made from the template"

tmp=$(mktemp -d); trap 'rm -rf "$tmp" ${APPLY_COPY:+"$APPLY_COPY"}' EXIT
# The project's own mode, and the one it gets now.
had=full; [ ! -f tools/lib.sh ] || had=$(awk '/^mode=(light|yolo)( |$)/ { sub(/^mode=/, "", $1); m = $1 } END { print m ? m : "full" }' tools/lib.sh)
case $want in full|light|yolo) mode=$want ;; *) mode=$had ;; esac
unpack() { # blueprint, folder, mode: writes every file of that mode, and a list of "stage path"
  mkdir -p "$2"; : > "$2.list"
  # A light project gets the files for stage "light" in place of those of stage 1, and none that are marked "full".
  awk -v dir="$2" -v mode="$3" '
    /^<!-- file: / {
      f = $3; s = $5
      if (s == "light") { s = 1; if (mode == "full") f = "" } else if ($6 == "full" && mode != "full") f = ""
      next
    }
    f && /^```/ {
      if (on) { close(out); on = 0; f = ""; next }
      out = dir "/" f; d = out; sub("/[^/]*$", "", d); system("mkdir -p \"" d "\"")
      printf "" > out; if (!(f in seen)) print s, f > (dir ".list"); seen[f] = 1; on = 1; next
    }
    on { if (f == "tools/lib.sh") sub(/^mode=full /, "mode=" mode " "); print > out }' "$1"
}
skipped() { # is this path in docs/blueprint-skip?
  [ -f docs/blueprint-skip ] || return 1
  tr -d '\r' < docs/blueprint-skip | while read -r pattern _ || [ -n "$pattern" ]; do
    case $pattern in ''|'#'*) continue ;; esac
    pattern=${pattern#./}; pattern=${pattern%/}
    case $1 in $pattern|$pattern/*) echo yes; break ;; esac
  done | grep -q yes
}
version() { sed -n 's/^\*\*Version \([^ *]*\).*/\1/p' "$1" | head -n 1; }
unpack "$src/agent-blueprint.md" "$tmp/new" "$mode"
[ -s "$tmp/new.list" ] || fail "no files found in agent-blueprint.md"
while read -r stage f; do
  if skipped "$f"; then echo "skipped  $f (docs/blueprint-skip)"; else echo "$stage $f"; fi
done < "$tmp/new.list" > "$tmp/all"
if [ -f docs/blueprint-skip ]; then
  tr -d '\r' < docs/blueprint-skip | while read -r line _ || [ -n "$line" ]; do
    case $line in ''|'#'*) continue ;; esac
    line=${line#./}; line=${line%/}; hit=
    while read -r stage f; do case $f in $line|$line/*) hit=1 ;; esac; done < "$tmp/new.list"
    [ -n "$hit" ] || echo "CHECK    '$line' in docs/blueprint-skip matches no file of the blueprint"
  done
fi
grep '^skipped ' "$tmp/all" || true; grep -v '^skipped ' "$tmp/all" > "$tmp/new.list" || fail "docs/blueprint-skip leaves nothing to copy"
known=; to=$(version "$src/agent-blueprint.md"); mkdir -p "$tmp/old"; : > "$tmp/old.list"
if [ -f docs/blueprint.md ]; then
  ! head -n 1 docs/blueprint.md | grep -q "$(printf '\r')" || fail "docs/blueprint.md has Windows line endings: change them to LF first"
  [ "$(head -n 1 docs/blueprint.md)" = "# Agent blueprint" ] || fail "docs/blueprint.md is something else: give it another name first"
  from=$(version docs/blueprint.md)
  if ! grep -q '^<!-- file: ' docs/blueprint.md; then echo "The saved blueprint is from before version 2: follow part 3.3 of the new one, not 3.9"
  elif grep -qs '^fetch_pull() {' tools/lib.sh || skipped tools/lib.sh; then
    known=1; clean
    if cmp -s docs/blueprint.md "$src/agent-blueprint.md" && [ -z "$want" ]; then
      echo "Already at version $to. If its files were never copied, delete docs/blueprint.md, commit and run this again"; exit 0
    fi
    printf '%s %s\n' "$from" "$to" | awk '{ split($1, a, "."); split($2, b, "."); exit !(b[1] + 0 > a[1] + 0 || b[1] + 0 == a[1] + 0 && b[2] + 0 >= a[2] + 0) }' ||
      fail "this project has version $from, and this copy of the blueprint is older ($to): get the newest one from https://github.com/jannelaiho/agent-blueprint, or update the plugin"
    unpack docs/blueprint.md "$tmp/old" "$had"; echo "From version $from to $to"
  fi
fi
[ "$mode" = full ] && [ "$had" = full ] || echo "Way of working: $mode"
[ -n "$known" ] || echo "First setup with version $to in $top"
while read -r stage f; do
  [ ! -L "$f" ] || [ -e "$f" ] || fail "$f is a link to a file that does not exist: remove it or make that file"
done < "$tmp/new.list"

while read -r stage f; do
  new=$tmp/new/$f; old=$tmp/old/$f
  if [ ! -e "$f" ]; then
    if [ "$stage" = "${want:-0}" ] || [ "$want $stage" = "3 release" ] || { [ "$stage" = 1 ] && [ ! -f "$old" ]; } ||
      { [ "$stage" = release ] && [ -n "$known" ] && [ ! -f "$old" ] && grep -qs "release.sh \[commit\]" tools/release.sh; }; then # new, and the project has the others
      mkdir -p "$(dirname "$f")"; cp "$new" "$f"; echo "added    $f"
    elif [ "$stage" = 1 ]; then echo "not here $f (the project left it out)"
    elif [ -n "$known" ] && [ ! -f "$old" ]; then echo "new      $f, for stage $stage: not copied"; fi
  elif cmp -s "$f" "$new"; then :
  elif [ ! -f "$old" ]; then cp "$new" "$f.new"; echo "COMPARE  $f with $f.new"
  elif cmp -s "$old" "$new"; then :
  elif cmp -s "$f" "$old"; then cp "$new" "$f"; echo "updated  $f"
  elif git merge-file -p "$f" "$old" "$new" > "$tmp/merged" 2> /dev/null; then cat "$tmp/merged" > "$f"; echo "merged   $f (keeps the project's own changes)"
  else cp "$new" "$f.new"; echo "COMPARE  $f with $f.new (both changed the same lines)"; fi
done < "$tmp/new.list"
while read -r stage f; do
  [ -f "$tmp/new/$f" ] || [ ! -e "$f" ] || echo "dropped  $f is no longer part of the blueprint, or not of this way of working: keep it or delete it"
done < "$tmp/old.list"
mkdir -p docs; cp "$src/agent-blueprint.md" docs/blueprint.md; echo "saved    docs/blueprint.md"
while read -r stage f; do [ ! -f "$f.new" ] || echo "MERGE    $f.new into $f by hand, then delete it"; done < "$tmp/new.list"
echo "Look at the changes with 'git status' and 'git diff'. Nothing is committed."
