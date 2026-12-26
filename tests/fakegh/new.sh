#!/bin/sh
# new.sh DIR: an empty GitHub stand-in plus a clone at DIR/work
set -eu; mkdir -p "$1"; cd "$1"; git init -q --bare -b main repo.git
cat > repo.git/hooks/update <<'H'
#!/bin/sh
[ -z "${FAKE_SERVER:-}" ] || exit 0
[ -f "$(dirname "$GIT_DIR")/protected" ] || [ -f ../protected ] || exit 0
[ "$1" != refs/heads/main ] || { echo "GH013: Repository rule violations found for refs/heads/main. Changes must be made through a pull request." >&2; exit 1; }
H
chmod +x repo.git/hooks/update; git clone -q repo.git work 2>/dev/null
