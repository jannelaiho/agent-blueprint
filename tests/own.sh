#!/bin/sh
# Runs one of the blueprint's own scripts on the blueprint's repository:
#   sh tests/own.sh review-pr show 12
# It writes the scripts of the checked out agent-blueprint.md to tools/, which git ignores in this copy only.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P); cd "$root"
[ $# -gt 0 ] || { echo "usage: own.sh <script> [its arguments], such as: own.sh ship-pr 12" >&2; exit 2; }
[ -z "$(git ls-files tools)" ] || { echo "STOPPED: tools/ is part of this repository" >&2; exit 1; }
[ ! -e tools ] || [ -f tools/.from-blueprint ] || { echo "STOPPED: tools/ is not written by own.sh: move it away first" >&2; exit 1; }
exclude=$(git rev-parse --git-path info/exclude); mkdir -p "$(dirname "$exclude")"
grep -qsx '/tools/' "$exclude" || echo '/tools/' >> "$exclude"
fresh=$(mktemp -d); trap 'rm -rf "$fresh"' EXIT
git init -q "$fresh"; (cd "$fresh" && sh "$root/apply.sh" > /dev/null)
rm -rf tools; cp -R "$fresh/tools" tools
cp .github/protect-main.json tools/protect-main.json
echo '* none' > tools/affected-tests.map # the check runs every test
printf '#!/bin/sh\n[ "${1:-}" = check ] && exec sh tests/run.sh\nexit 2\n' > tools/project.sh
{ git log --format=%ae origin/main | sort -u; echo 'no AI mention'; } > tools/allowed-authors
touch tools/.from-blueprint
name=$1; shift
sh "tools/${name%.sh}.sh" "$@"
