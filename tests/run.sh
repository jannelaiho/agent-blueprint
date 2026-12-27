#!/bin/sh
# Checks the blueprint, its scripts and apply.sh on this machine, with a stand-in for GitHub (tests/fakegh).
set -eu
root=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d); t=$(cd "$t" && pwd -P); two=; three=; four=; five=
trap 'kill $two $three $four $five 2> /dev/null || true; rm -rf "$t"' EXIT
for c in git jq python3; do command -v $c > /dev/null || { echo "FAILED: install $c first" >&2; exit 1; }; done
python3 -c 'import yaml' 2> /dev/null || { echo "FAILED: install PyYAML for python3 first" >&2; exit 1; }
unset GH_TOKEN GITHUB_TOKEN 2> /dev/null || true
export GIT_CONFIG_GLOBAL="$t/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --global user.name Owner; git config --global user.email o@users.noreply.github.com
git config --global init.defaultBranch main
bad() { echo "FAILED: $*" >&2; exit 1; }
ok() { echo "ok  $*"; }
save() { git add -A; git commit -qm "$1"; }
refuses() { # expected words, command
  words=$1; shift; if "$@" > "$t/log" 2>&1; then bad "not refused: $*"; fi
  grep -q "$words" "$t/log" || { cat "$t/log"; bad "refused for another reason than '$words'"; }
}
repo() { mkdir -p "$t/$1"; cd "$t/$1"; git init -q; git commit -q --allow-empty -m start; }

# The command in part 8 and apply.sh give the same files, and each file is well formed.
mkdir -p "$t/awk/docs"; cd "$t/awk"; cp "$root/agent-blueprint.md" docs/blueprint.md
sed -n "/^awk -v stage=1/,/docs\/blueprint.md\$/p" docs/blueprint.md > "$t/part8.sh"
for s in 1 release 2 3; do sed "1s/stage=1/stage=$s/" "$t/part8.sh" | sh > /dev/null; done
repo apply; for s in 1 release 2 3; do sh "$root/apply.sh" $s > /dev/null; save "stage $s"; done
diff -r -x .git "$t/awk" "$t/apply" || bad "part 8 and apply.sh differ"
n=$(grep '^<!-- file: ' docs/blueprint.md | grep -vc ' stage: light '); [ "$(git ls-files | wc -l)" -eq $((n + 1)) ] || bad "expected $n files"
for f in $(git ls-files '*.sh') "$root/apply.sh" "$root/tests/fakegh/new.sh"; do sh -n "$f" || bad "$f"; done
for f in $(git ls-files '*.json') "$root/.github/protect-main.json" "$root/.claude-plugin/marketplace.json" "$root/plugin/.claude-plugin/plugin.json"; do jq . "$f" > /dev/null || bad "$f"; done
python3 -c 'import sys, yaml; [yaml.safe_load(open(f)) for f in sys.argv[1:]]' $(git ls-files '*.yml')
cp -R "$t/awk" "$t/one"; cd "$t/one"; [ "$(sed '1s/one=/one=CLAUDE.md/' "$t/part8.sh" | sh)" = CLAUDE.md.new ] && cmp -s CLAUDE.md CLAUDE.md.new || bad "one= gives another CLAUDE.md"; cd "$t/apply"
ok "$n files come out whole"

# The two prompts hold the same rules, and doctor.sh finds its phrases in the rules template.
rules() { sed -n "/^### $1 /,/^### $2 /p" docs/blueprint.md | sed -n '/^These rules apply/,/^$/p'; }
[ -n "$(rules 3.2 3.3)" ] && [ "$(rules 3.2 3.3)" = "$(rules 3.3 3.4)" ] || bad "the rules in 3.2 and 3.3 differ"
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true; grep -q '^## Rules and files' "$t/doctor" || bad "doctor.sh stopped early"
! grep 'MISSING in CLAUDE.md' "$t/doctor" || bad "doctor.sh looks for words that template 7.2 lacks"
never() { sed -n '/^## Never/,/^$/p' "$1" | grep -oE '^- (Never )?[A-Za-z]+ [^ ]+'; }
repo small; sh "$root/apply.sh" light > /dev/null; [ "$(never CLAUDE.md)" = "$(never "$t/apply/CLAUDE.md")" ] || bad "the two rules templates forbid different things"
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true; grep -q 'way of working: light' "$t/doctor" || bad "doctor.sh does not name the way of working"
! grep -E 'MISSING in CLAUDE.md|MISSING: (SECURITY|CONTRIBUTING|.github/pull)' "$t/doctor" || bad "doctor.sh asks a light project for what it leaves out"
cd "$t/apply"
ok "the prompts and the rules template agree"

# A new project begins with the wizard, and no text lets an agent choose public or private by itself.
part32=$(sed -n '/^### 3.2 /,/^### 3.3 /p' docs/blueprint.md)
for w in '| Way of working |' 'run the setup wizard' 'publish nothing on GitHub before I have confirmed' '- I choose whether a new repository is public or private.' '#### The setup wizard' '**Setup 1 of 2' 'Should the repository be public or private?' '**Setup 2 of 2'; do
  printf '%s\n' "$part32" | grep -qF -e "$w" || bad "part 3.2 lacks '$w'"
done
for f in README.md plugin/skills/blueprint/SKILL.md; do
  grep -q 'setup wizard, and create nothing on GitHub' "$root/$f" || bad "$f does not begin with the wizard"
done
! grep -niE 'public without asking|public by default|public unless' docs/blueprint.md "$root/README.md" "$root/plugin/README.md" || bad "a text still makes repositories public without asking"
ok "a new project begins with the setup wizard"

# Both prompts lead to the question about automatic releases, and the owner publishes until they choose otherwise.
part33=$(sed -n '/^### 3.3 /,/^### 3.4 /p' docs/blueprint.md)
part47=$(sed -n '/^### 4.7 /,/^### 4.8 /p' docs/blueprint.md)
for part in "$part32" "$part33"; do
  printf '%s\n' "$part" | sed -n '/^```text/,/^```$/p' | tr '\n' ' ' | tr -s ' ' | grep -qF 'ask me whether later ones should be automatic, as' || bad "a prompt does not ask about automatic releases"
done
for w in 'Should later releases be automatic?' '**You publish each one** (recommended)' 'No answer means that the owner publishes.' "The owner's choice is not enough to switch them on."; do
  printf '%s\n' "$part47" | grep -qF -e "$w" || bad "part 4.7 lacks '$w'"
done
ok "the owner is asked about automatic releases after the first one"

# The plugin carries this very blueprint, and leads to parts that exist.
p=$root/plugin/skills/blueprint
[ "$(jq -r '.plugins[0] | "\(.name) \(.source)"' "$root/.claude-plugin/marketplace.json")" = "$(jq -r .name "$root/plugin/.claude-plugin/plugin.json") ./plugin" ] || bad "marketplace.json does not match the plugin"
[ -s "$root/plugin/.claude-plugin/icon.png" ] || bad "the plugin has no icon"
for f in agent-blueprint.md apply.sh; do cmp -s "$root/$f" "$p/$f" || bad "the plugin has another $f: run cp agent-blueprint.md apply.sh plugin/skills/blueprint/"; done
v=$(sed -n 's/^\*\*Version \([^ ]*\).*/\1/p' docs/blueprint.md | head -n 1)
case $(jq -r .version "$root/plugin/.claude-plugin/plugin.json") in "$v".[0-9]*) ;; *) bad "plugin.json must have version $v.0" ;; esac
python3 -c 'import sys, yaml; d = yaml.safe_load(open(sys.argv[1]).read().split("---\n")[1]); assert d["name"] == "blueprint" and d["description"]' "$p/SKILL.md" || bad "the front matter of the skill"
leads() { # words of the skill, part, how the heading of that part begins
  grep -qF "$1 part $2." "$p/SKILL.md" && grep -q "^### $2 $3" docs/blueprint.md || bad "the skill does not lead to part $2, $3"
}
leads "nothing of its own in the folder:" 3.2 "Prompt for a new project"
leads "Any other project that has already started:" 3.3 "Prompt for a project that already started"
leads "is version 2 or later:" 3.9 "Update to the newest blueprint"
[ "$(ls "$root/plugin/skills")" = blueprint ] || bad "a skill is not tested"
! grep -qE 'git clone|https?://' "$p/SKILL.md" || bad "the skill fetches something"
for words in 'use this folder instead' 'run `sh apply.sh here` there instead' 'may not be the newest' "older than the project's: stop" 'the setup was never finished' 'the files were never copied: follow part 3.3'; do
  tr '\n' ' ' < "$p/SKILL.md" | tr -s ' ' | grep -qF "$words" || bad "the skill no longer says '$words'"
done
grep -q '^ */agent-blueprint:blueprint ' "$root/README.md" || bad "README.md does not name the command"
repo plugin; sh "$p/apply.sh" > /dev/null; [ -f tools/ship-pr.sh ] || bad "the plugin's apply.sh does not work"; cd "$t/apply"
ok "the plugin carries this blueprint and leads to the right parts"

# No prompt sends an agent through the scripts, and each part that a reading list names is there.
sed -n '/^\*\*Read for full/p; /^\*\*Read for light/p; /^parts 1, 2, 3/,/^copies its/p' docs/blueprint.md > "$t/lists"; [ "$(grep -c 'parts 1, 2' "$t/lists")" -eq 4 ] || bad "expected four reading lists"
for part in $(tr -cs '0-9.' '\n' < "$t/lists" | sed 's/\.$//' | grep '\.' | sort -u); do grep -q "^### $part " docs/blueprint.md || bad "a reading list names part $part, which is not there"; done
table=$(sed -n '/^| When you | Read |/,/^$/p' docs/blueprint.md; grep '^\*\*Read for full' docs/blueprint.md)
for part in 3.4 3.5 3.6 3.7 3.8 3.9 3.10 4.1 4.2 4.3 4.4 4.5 4.6 4.7 4.8 4.9 4.10 4.11 4.12 4.13 4.14 7.3 7.6 7.7 7.8 7.10; do
  printf '%s\n' "$table" | tr ' ,|' '\n' | sed 's/\.$//' | awk -v p="$part" 'function n(x, a) { split(x, a, "."); return a[1] * 100 + a[2] } /^[0-9]+\.[0-9]+$/ { if (to) { if (n(p) >= n(last) && n(p) <= n($0)) hit = 1; to = 0 } if ($0 == p) hit = 1; last = $0; next } $0 == "to" { to = 1; next } NF { to = 0 } END { exit !hit }' || bad "nothing leads an agent in the full way to part $part"
done
[ "$(grep -c 'Never read part 8 through' docs/blueprint.md)" -eq 2 ] && grep -q 'Never read part 8 through' "$p/SKILL.md" || bad "a prompt no longer says to leave out part 8"
! grep -nE 'read (it|the agent blueprint|.?agent-blueprint.md.?) in full|there in full' docs/blueprint.md "$p/SKILL.md" "$root/README.md" || bad "a prompt has the whole file read"
ok "the prompts leave the scripts unread"

# The reviewer has a brief that Claude Code can load, and both rules templates say to use it, at once and to the end.
python3 -c 'import sys, yaml; d = yaml.safe_load(open(sys.argv[1]).read().split("---\n")[1]); assert d["name"] == "reviewer" and d["description"] and d["model"] and d["effort"] and "Bash" in d["tools"] and "Edit" not in d["tools"]' .claude/agents/reviewer.md || bad "the front matter of the reviewer"
for w in '## Independent review' 'Verdict: no blocking findings' 'Commit: ' 'Settled: review ' "Owner's case: "; do grep -q "^$w" .claude/agents/reviewer.md || bad "the reviewer's form lacks '$w'"; done
for f in CLAUDE.md "$t/small/CLAUDE.md"; do
  for w in 'start the review at once, while CI runs' '`reviewer`' "continue it, don't start a new one"; do tr '\n' ' ' < "$f" | tr -s ' ' | grep -qF "$w" || bad "$f no longer says '$w'"; done
done
grep -qF 'A simple review may use a cheaper model' docs/blueprint.md && grep -q 'Not simple: ' .claude/agents/reviewer.md || bad "nothing keeps the cheaper model to simple reviews"
ok "the reviewer is set up, and stays the same one for the fixes"

# Codex gets the same reviewer, and the hook that guards files understands its patches.
[ "$(sed -n 's/^name = "\(.*\)"$/\1/p' .codex/agents/reviewer.toml)" = reviewer ] && grep -q '^description = .*fork_turns=\\"none\\"' .codex/agents/reviewer.toml &&
  grep -q 'read .claude/agents/reviewer.md' .codex/agents/reviewer.toml || bad "the reviewer for Codex"
python3 -c '
import sys
try: import tomllib
except ImportError: sys.exit() # Python before 3.11
d = tomllib.load(open(sys.argv[1], "rb")); assert set(d) == {"name", "description", "model_reasoning_effort", "developer_instructions"} and all(d.values())' .codex/agents/reviewer.toml || bad "the reviewer for Codex is not well formed"
for f in CLAUDE.md "$t/small/CLAUDE.md"; do grep -q 'fork_turns="none"' "$f" && grep -q 'Codex.*4\.15' "$f" || bad "$f does not say how to review in Codex, or doesn't lead to part 4.15"; done
[ "$(tr '\n' ' ' < docs/blueprint.md | tr -s ' ' | grep -o 'If you are Codex, read part 4.15 too, now.' | wc -l)" -eq 2 ] && grep -q '^### 4.15 Working in Codex' docs/blueprint.md || bad "a prompt does not lead to part 4.15"
patch() { jq -cn --arg p "$(printf "$1")" '{cwd: "/p", tool_name: "apply_patch", tool_input: {command: $p}}'; }
edit() { jq -cn --arg f "$1" --arg c "${2:-x}" '{tool_name: "Write", tool_input: {file_path: $f, content: $c}}'; }
mkdir -p src
guard() { # settings, 0 or 2, what is tried; the input comes on stdin
  got=0; (cd src && CLAUDE_PROJECT_DIR="$t/apply" sh -c "$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$t/apply/$1")") 2> "$t/log" || got=$?
  [ "$got" = "$2" ] && { [ "$2" = 0 ] || grep -q '^Blocked: ' "$t/log"; } || { cat "$t/log"; bad "the file guard gives $got and not $2: $3"; }
}
c=.claude/settings.json; x=.codex/hooks.json
for f in .env app/.env.local cert.pem package-lock.json; do
  edit "/p/$f" | guard $c 2 "Claude Code, $f"
  for w in Add Update Delete; do patch "*** Begin Patch\n*** $w File: $f\n+a\n*** End Patch" | guard $x 2 "Codex, $w $f"; done
  patch "*** Begin Patch\n*** Update File: a.txt\n*** Move to: $f\n@@\n-a\n+b\n*** End Patch" | guard $x 2 "Codex, a move to $f"
  patch "*** Begin Patch\n*** Update File: a.txt\n@@\n-a\n+b\n*** Add File: $f\n+a\n*** End Patch" | guard $x 2 "Codex, $f as the second file"
done
patch '*** Begin Patch\r\n  *** Add File:   .env  \r\n+a\r\n*** End Patch' | guard $x 2 "Codex, a patch with other white space"
patch '*** Begin Patch\n*** Add File: .env.example\n+a\n*** Update File: src/env.js\n@@\n-a\n+*** Add File: .env\n+b\\\\n*** Add File: .env\n*** End Patch' | guard $x 0 "Codex, files that are fine"
edit /p/.env.example | guard $c 0 "Claude Code, an example"; edit /p/a.md "$(patch '*** Begin Patch\n*** Add File: .env\n*** End Patch')" | guard $c 0 "Claude Code, a text about a patch"
cp .claude/hooks/protect-files.sh "$t/hook"; echo 'case x in y) ;; esac' >> .claude/hooks/protect-files.sh
edit /p/.env | guard $c 2 "Claude Code, with a project's own lines at the end"; cp "$t/hook" .claude/hooks/protect-files.sh
rmdir src
rm -f AGENTS.md; ln -s CLAUDE.md AGENTS.md; sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true; ! grep Codex "$t/doctor" || bad "doctor.sh finds fault with a linked AGENTS.md"
rm AGENTS.md; head -c 40000 /dev/zero | tr '\0' a > AGENTS.md; touch AGENTS.override.md; sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true
[ "$(grep -c '^- CHECK: AGENTS' "$t/doctor")" -eq 3 ] || { cat "$t/doctor"; bad "doctor.sh does not see that Codex would get other rules"; }
rm AGENTS.md AGENTS.override.md
ok "Codex gets the same reviewer, file guard and rules"

# The try-out of a web page, beside the others. It needs Node and Chrome, which the check on GitHub has.
mkdir "$t/five" "$t/five/apply"; cp -R tools "$t/five/apply/"
(
t="$t/five"
if ! command -v node > /dev/null || { cd "$t"; node "$t/apply/tools/try-page.mjs" "$t" 2>&1 | grep -q 'no Chrome'; }; then
  [ -z "${CI:-}" ] || bad "no Node or Chrome here to try try-page.mjs"; echo "NOT RUN: try-page.mjs, because Node or Chrome is missing here"
else
  mkdir "$t/site" "$t/broken"; cat > "$t/site/index.html" <<'PAGE'
<!doctype html><meta name="viewport" content="width=device-width"><title>Bill</title>
<label>Total <input id="total"></label> <button onclick="sum.textContent = (parseFloat(total.value.replace(',', '.')) / 2).toFixed(2).replace('.', ',')">Split the bill</button>
<p id="sum"></p><p id="wrong"></p><button disabled>Off</button> <a href="two.html">Next</a>
<script>total.oninput = () => { wrong.textContent = location.search && !/^[0-9]+(,[0-9][0-9])?$/.test(total.value) ? 'Not a number' : '' }</script>
PAGE
  echo '<!doctype html><meta name="viewport" content="width=device-width"><title>Two</title><p>Second page</p>' > "$t/site/two.html"
  echo '<!doctype html><title>x</title><div style="width:2000px">wide</div><img src="none.png"><script>nope()</script>' > "$t/broken/index.html"
  tries() { node "$t/apply/tools/try-page.mjs" "$@"; }
  printf '# the main flow\nnever Not a number\ntype "Total" = 87,50\nclick "Split the bill"\nsee 43,75\npicture split\nclick "Next"\nsee second page\ngone 43,75\n' > "$t/steps.txt"
  tries "$t/site" "$t/steps.txt" "$t/taken" > "$t/log" 2>&1 || { cat "$t/log"; bad "try-page.mjs fails on a good page"; }
  for f in phone-start phone-split phone-end computer-split; do [ -s "$t/taken/$f.png" ] || bad "try-page.mjs took no $f"; done
  printf 'open ?strict\nnever Not a number\ntype #total = 87,50\n' > "$t/steps.txt"; refuses 'shows after typing "87,"' tries "$t/site" "$t/steps.txt" "$t/taken"
  refuses 'nope is not defined' tries "$t/broken" '' "$t/taken"; for w in none.png 'wide on a screen of 390'; do grep -q "$w" "$t/log" || bad "try-page.mjs misses $w"; done
  printf 'click "Off"\n' > "$t/steps.txt"; refuses 'is switched off' tries "$t/site" "$t/steps.txt" "$t/taken"
  printf 'clack x\n' > "$t/steps.txt"; refuses 'is not a step' tries "$t/site" "$t/steps.txt"; refuses 'neither an address' tries "$t/apply"; refuses 'there is no file' tries "$t/site" "$t/none.txt"
  # A page as pages are: names that come twice, a dialog, a menu parked beside the screen, lists, dates, folders, another alphabet.
  mkdir "$t/full" "$t/full/docs"; cat > "$t/full/index.html" <<'PAGE'
<!doctype html><meta name="viewport" content="width=device-width"><title>Full</title><style>body { overflow-x: hidden } nav { position: absolute; left: 100%; width: 300px }</style>
<nav>Menu</nav><button onclick="said.textContent = 'wrong button'">Email</button> <label>Email <input id="mail"></label>
<div role="main">Split it here<br><br><br><br><button onclick="said.textContent = 'split done'">Split the bill</button></div>
<button onclick="ask.showModal()">Delete</button><dialog id="ask"><button onclick="ask.close(); said.textContent = 'deleted ' + mail.value">Delete</button></dialog>
<label>Size <select id="pick" onchange="said.textContent = 'size ' + pick.value"><option value="s">Small<option value="l">Large</select></label>
<label>Day <input type="date" onchange="said.textContent = 'day ' + this.value"></label> <label>Fixed <input readonly value="x"></label>
<a href="docs" target="_blank">Päivä</a> <p id="said"></p>
<script>onhashchange = () => { said.textContent = 'part ' + location.hash }</script>
PAGE
  printf '<!doctype html><meta name="viewport" content="width=device-width"><title>Docs</title><p>Hyvää päivää</p><script src="more.js"></script>' > "$t/full/docs/index.html"; echo '1' > "$t/full/docs/more.js"
  printf 'type "Email" = a@b.c\nnever wrong button\nclick "Split"\nsee split done\nclick "Delete"\nclick "Delete"\nsee deleted a@b.c\ntype "Size" = Large\nsee size l\ntype "Day" = 2026-12-31\nsee day 2026-12-31\nopen #/settings\nsee part #/settings\nclick "Päivä"\nsee Hyvää päivää\n' > "$t/steps.txt"
  tries "$t/full" "$t/steps.txt" "$t/taken" > "$t/log" 2>&1 || { cat "$t/log"; bad "try-page.mjs fails on a good page with more in it"; }
  printf 'type "Fixed" = y\n' > "$t/steps.txt"; refuses 'the text does not arrive' tries "$t/full" "$t/steps.txt" "$t/taken"
  printf 'click "Menu"\n' > "$t/steps.txt"; refuses '"Menu" is not on the page' tries "$t/full" "$t/steps.txt" "$t/taken"
  # A new window doesn't stop the page, a field may empty itself, and what a fieldset switches off is off.
  mkdir "$t/odd"; cat > "$t/odd/index.html" <<'PAGE'
<!doctype html><meta name="viewport" content="width=device-width"><title>Odd</title>
<button onclick="window.open('/?x'); said.textContent = 'still here'">Window</button> <button id="b" onclick="said.textContent = 'icon'"><svg id="icon" width="20" height="20" style="pointer-events: none"></svg></button>
<label>Tags <input oninput="if (value.endsWith(',')) { said.textContent = 'tag ' + value; value = '' }"></label> <label>Colour <input type="color" oninput="said.textContent = value"></label>
<fieldset disabled><button>Off</button></fieldset><p id="said"></p>
PAGE
  printf 'click "Window"\nsee still here\nclick "Window"\npicture after\nclick #icon\nsee icon\ntype "Tags" = red,\nsee tag red,\ntype "Colour" = #FF0000\nsee #ff0000\n' > "$t/steps.txt"
  for i in 1 2 3; do tries "$t/odd" "$t/steps.txt" "$t/taken" > "$t/log" 2>&1 || { cat "$t/log"; bad "try-page.mjs fails on a page that opens a window"; }; done
  printf 'click "Off"\n' > "$t/steps.txt"; refuses 'is switched off' tries "$t/odd" "$t/steps.txt" "$t/taken"
  # What goes wrong only after a while: a request that fails, and an error after the last step.
  mkdir "$t/late"; echo '<!doctype html><meta name="viewport" content="width=device-width"><title>Late</title><button onclick="setTimeout(() => lost(), 400)">Go</button><script>setTimeout(() => fetch("none.json"), 300)</script>' > "$t/late/index.html"
  printf 'click "Go"\n' > "$t/steps.txt"; refuses 'lost is not defined' tries "$t/late" "$t/steps.txt" "$t/taken"; grep -q none.json "$t/log" || bad "try-page.mjs misses a request that fails late"
  mkdir "$t/tmp"; (TMPDIR="$t/tmp"; export TMPDIR; tries "$t/site" '' "$t/taken" > /dev/null) || bad "try-page.mjs fails with a temporary folder of its own"; [ -z "$(ls -A "$t/tmp")" ] || { ls -A "$t/tmp"; bad "try-page.mjs leaves files behind"; }
  ok "try-page.mjs tries a page, and sees an error that only flashes while typing"
fi
) > "$t/five.out" 2>&1 & five=$!

# An update keeps the project's own changes.
repo update; sh "$root/apply.sh" > /dev/null
[ ! -e tools/release.sh ] && [ ! -e .github/workflows/deploy.yml ] || bad "the files for releases came unasked"
[ ! -e tools/go-back.sh ] && [ ! -e tools/protect-tags.json ] || bad "the files for releases came unasked"
sh tools/doctor.sh 2> /dev/null | grep -q 'MISSING: .github/workflows/deploy.yml' && bad "doctor.sh asks for a file that comes later"
save setup; sh "$root/apply.sh" release > /dev/null; [ -f tools/release.sh ] && [ -f .github/workflows/deploy.yml ] || bad "apply.sh release"
save release
mkdir "$t/next"; cp "$root/apply.sh" "$t/next/"
sed -e 's/^merge_as=squash .*/merge_as=squash # NEWER/' -e 's/^api=.*/api=NEWER/' -e 's/^# claim.sh <issue> <branch>:/# NEWER claim.sh/' \
  -e 's/^# release.sh/# NEWER release.sh/' \
  -e 's/install) todo install ;;/install) NEWER ;;/' -e 's/^\*\*Version [^ ]*/**Version 99/' "$root/agent-blueprint.md" > "$t/next/agent-blueprint.md"
printf '\n# our own line\n' >> tools/lib.sh
sed -i.bak 's/install) todo install ;;/install) npm ci ;;/' tools/project.sh; rm tools/project.sh.bak tools/test-pr.sh; save own
out=$(sh "$t/next/apply.sh")
grep -q 'our own line' tools/lib.sh && grep -q NEWER tools/lib.sh || bad "lib.sh was not merged"
grep -q NEWER tools/release.sh || bad "a file for releases that the project has was not updated"
grep -q NEWER tools/claim.sh || bad "an untouched file was not updated"
grep -q 'npm ci' tools/project.sh && ! grep -q NEWER tools/project.sh && [ -f tools/project.sh.new ] || bad "a clash must leave the project's file alone"
[ ! -e tools/test-pr.sh ] && echo "$out" | grep -q 'not here tools/test-pr.sh' || bad "a file the project left out came back"
[ ! -e .github/workflows/release.yml ] || bad "a stage 3 file came unasked"
sh tools/doctor.sh 2> /dev/null | grep -q 'UNFINISHED: merge tools/project.sh.new' || bad "doctor.sh does not see the unmerged file"
grep -q 'Version 99' docs/blueprint.md || bad "docs/blueprint.md is old"
refuses "commit your work first" sh "$t/next/apply.sh"
rm tools/project.sh.new; save updated; refuses "is older" sh "$root/apply.sh"
sh "$t/next/apply.sh" | grep -q 'Already at version 99' || bad "a second update should do nothing"
ok "an update merges, and leaves clashes to the project"

# A project that merges its own way takes in the pattern for documents without a clash.
mkdir "$t/before"; cp "$root/apply.sh" "$t/before/"
sed -e '/^docs=/d' -e '/^# Documents: they merge/d' -e '/^# so is Markdown elsewhere/d' -e 's/^\*\*Version [^ ]*/**Version 2.4/' "$root/agent-blueprint.md" > "$t/before/agent-blueprint.md"
repo ownway; sh "$t/before/apply.sh" > /dev/null; sed -i.bak 's/^merge_as=.*/merge_as=merge/' tools/lib.sh; rm tools/lib.sh.bak; save setup
sh "$root/apply.sh" > /dev/null; [ ! -e tools/lib.sh.new ] && grep -q '^merge_as=merge$' tools/lib.sh && grep -q '^docs=' tools/lib.sh || bad "merge_as=merge clashes with the update"
ok "a project with merge_as=merge updates without a clash"

# A project that never had the blueprint keeps its files.
repo older; echo mine > CLAUDE.md; save own; sh "$root/apply.sh" > /dev/null
[ "$(cat CLAUDE.md)" = mine ] && [ -f CLAUDE.md.new ] || bad "an existing CLAUDE.md was touched"
ok "an existing project keeps its own files"

# A project with its own tools names the files it doesn't want, now and in every update.
repo own; mkdir docs; printf '# ours do this\n./tools/\r\n.claude our own hooks\nno/such.file\n.github/workflows/c*.yml' > docs/blueprint-skip
refuses_none() { [ ! -e tools ] && [ ! -e .claude ] && [ ! -e .github/workflows/ci.yml ] || bad "a file on the skip list came"; }
out=$(sh "$root/apply.sh"); echo "$out" | grep -q 'skipped  tools/ship-pr.sh' || bad "apply.sh does not say what it skips"
[ "$(echo "$out" | grep '^CHECK ')" = "CHECK    'no/such.file' in docs/blueprint-skip matches no file of the blueprint" ] || bad "apply.sh must name the lines that match nothing, and only those"
refuses_none; [ -f CLAUDE.md ] && [ -f docs/project.md ] || bad "the other files are missing"
save setup; echo ours >> CLAUDE.md; save ours; sed -i.bak 's/^\(# <Project>.*\)/\1 NEWER/' "$t/next/agent-blueprint.md"
out=$(sh "$t/next/apply.sh" release); refuses_none; echo "$out" | grep -q '^From version' || bad "an update with a skip list is not seen as one"
grep -q NEWER CLAUDE.md && grep -q '^ours' CLAUDE.md || bad "an update with a skip list does not merge"
[ -f .github/workflows/deploy.yml ] || bad "a file that is not on the list is missing"
save updated; mkdir tools; cp "$t/apply/tools/lib.sh" "$t/apply/tools/doctor.sh" tools/
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true; ! grep 'MISSING: tools/' "$t/doctor" || bad "doctor.sh misses a file on the skip list"
grep -q 'MISSING: LICENSE' "$t/doctor" || bad "doctor.sh does not miss a file that is not on the list"
echo '*' > docs/blueprint-skip; save all; refuses "leaves nothing to copy" sh "$t/next/apply.sh"
echo tools/lib.sh > docs/blueprint-skip; rm -r tools; save back; sh "$t/next/apply.sh" 1 > /dev/null
[ -f tools/ship-pr.sh ] && [ ! -e tools/lib.sh ] || bad "a file taken off the skip list does not come back"
repo third; sh "$root/apply.sh" 3 > /dev/null
for f in tools/release.sh tools/go-back.sh .github/workflows/deploy.yml .github/workflows/release.yml; do [ -f "$f" ] || bad "stage 3 lacks $f"; done
ok "a project with its own tools gets only the files it wants"

# A light project gets fewer files, keeps its way of working in an update, and can switch.
repo light; sh "$root/apply.sh" light > /dev/null; save setup
left='tools/create-issue.sh tools/claim.sh tools/affected-tests.sh tools/affected-tests.map tools/test-pr.sh .github/pull_request_template.md'
none() { for f in $left; do [ ! -e "$f" ] || bad "a light project has $f"; done; }
none; grep -q '^mode=light ' tools/lib.sh && grep -q 'works in one of two light ways' CLAUDE.md || bad "apply.sh light"
[ "$(git ls-files | grep -c .)" -eq 20 ] || bad "a light project should have 19 files and the blueprint"
echo '- ours' >> CLAUDE.md; save ours; sh "$t/next/apply.sh" > /dev/null; none
grep -q '^mode=light ' tools/lib.sh && grep -q NEWER tools/lib.sh && grep -q '^- ours' CLAUDE.md && [ ! -e CLAUDE.md.new ] || bad "an update changed the way of working"
save updated; sh "$t/next/apply.sh" yolo > /dev/null; none; [ ! -e CLAUDE.md.new ] && grep -q '^mode=yolo ' tools/lib.sh || bad "from light to yolo"
save yolo; sh "$t/next/apply.sh" full > /dev/null; for f in $left; do [ -f "$f" ] || bad "a full project lacks $f"; done
grep -q '^mode=full ' tools/lib.sh && [ -f CLAUDE.md.new ] && grep -q '^- ours' CLAUDE.md || bad "from yolo to full"
rm CLAUDE.md.new; save full; sh "$t/next/apply.sh" light | grep -q 'dropped  tools/claim.sh' || bad "from full to light: the files that go are not named"
refuses "second word" sh "$root/apply.sh" light yolo; refuses "usage" sh "$root/apply.sh" small
# A project that has the files for releases from before review-release.sh gets that one too.
awk '/^<!-- file: tools\/review-release.sh/ { skip = 1 } /^<!-- file: tools\/go-back.sh/ { skip = 0 } !skip' "$root/agent-blueprint.md" > "$t/before-light.md"
mkdir "$t/norelease"; cp "$root/apply.sh" "$t/norelease/"; cp "$t/before-light.md" "$t/norelease/agent-blueprint.md"
repo hasrelease; sh "$t/norelease/apply.sh" > /dev/null; save setup; sh "$t/next/apply.sh" > /dev/null; [ ! -e tools/review-release.sh ] || bad "a file for releases came unasked"
git checkout -q .; git clean -fdq; echo 'echo ours' > tools/release.sh; save ours; sh "$t/next/apply.sh" > /dev/null; [ ! -e tools/review-release.sh ] || bad "a release.sh of the project's own counts as the blueprint's"
git checkout -q .; git clean -fdq; git rm -q tools/release.sh; git commit -qm back; sh "$t/norelease/apply.sh" release > /dev/null; save release; [ ! -e tools/review-release.sh ] || bad "the test is wrong"
sh "$t/next/apply.sh" > /dev/null; [ -f tools/review-release.sh ] || bad "release.sh names a script that the update left out"
ok "a light project gets fewer files, stays light and can switch"

# Saving the blueprint before the first run does no harm, and somebody else's file stays.
repo saved; mkdir docs; cp "$root/agent-blueprint.md" docs/blueprint.md; sh "$root/apply.sh" > /dev/null
[ -f tools/ship-pr.sh ] || bad "the scripts are missing"
repo other; mkdir docs; echo "# House plan" > docs/blueprint.md; refuses "something else" sh "$root/apply.sh"
repo linked; ln -s nowhere.md CLAUDE.md; refuses "does not exist" sh "$root/apply.sh"; [ ! -e tools ] || bad "it stopped halfway"
ok "a blueprint file that is already there is handled"

# A repository made from the template becomes a project.
mkdir "$t/template"; cd "$root"; git ls-files -co --exclude-standard | tar -cf - -T - | tar -xf - -C "$t/template"
cd "$t/template"; git init -q; save "Initial commit"
refuses "run this from your project" sh apply.sh
git remote add origin https://github.com/JanneLaiho/agent-blueprint/; refuses "the blueprint itself" sh apply.sh here
git remote set-url origin https://github.com/someone/shop.git
git clone -q --depth 1 "file://$t/template" "$t/shallow"; cd "$t/shallow"; refuses "unshallow" sh apply.sh here; cd "$t/template"
sh tests/own.sh nothing 2> /dev/null || true; [ -f tools/.from-blueprint ] || bad "own.sh wrote no scripts"
ln -s "$t/template" "$t/link"; cd "$t/link"; sh apply.sh here > /dev/null; cd "$t/template"
[ "$(git rev-list --count HEAD)" = 1 ] || bad "'here' made a commit"
[ ! -e apply.sh ] && [ ! -e tests ] && [ ! -e README.md ] && [ ! -e .github/workflows/check.yml ] && [ ! -L AGENTS.md ] && [ ! -e plugin ] && [ ! -e .claude-plugin ] || bad "the blueprint's own files are still there"
[ -z "$(git check-ignore tools/ship-pr.sh)" ] && [ ! -e tools/.from-blueprint ] || bad "traces of own.sh are left"
[ -f tools/ship-pr.sh ] && [ -f docs/blueprint.md ] && grep -q '^# <Project>' CLAUDE.md || bad "the project's files are missing"
sh "$root/tests/fakegh/new.sh" "$t/early"; git remote set-url origin "$t/early/repo.git"; git push -q origin HEAD:main
refuses "does not have the project's files yet" env FAKE_GH="$t/early" PATH="$root/tests/fakegh:$PATH" sh tools/setup-github.sh
ok "a copy of the template becomes a project"

# One change goes from issue to merge.
export FAKE_GH="$t/gh" WAIT=0 PATH="$root/tests/fakegh:$PATH"
sh "$root/tests/fakegh/new.sh" "$t/gh"; cd "$t/gh/work"
git commit -q --allow-empty -m start; sh "$root/apply.sh" > /dev/null
sed -i.bak 's/todo [a-z-]* ;;/true ;;/' tools/project.sh; rm tools/project.sh.bak
printf '%s\n' o@users.noreply.github.com 'no AI mention' > tools/allowed-authors
for n in one two; do printf 'start\na\nb\nc\nd\ne\nf\nend\n'; done > tools/twins.txt
save "chore: first version"; git push -q origin main
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true; grep -q "whether GitHub blocks pushes" "$t/doctor" || bad "doctor.sh does not mention secret blocking"
jq '.repo.security_and_analysis.secret_scanning_push_protection.status = "disabled"' "$t/gh/state.json" > "$t/state"; cp "$t/state" "$t/gh/state.json"
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true; grep -q "RISK: GitHub does not block pushes" "$t/doctor" || bad "doctor.sh does not see that secrets are not blocked"
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true
grep -q "MISSING: SECURITY.md" "$t/doctor" && grep -q "MISSING: CONTRIBUTING.md" "$t/doctor" || bad "doctor.sh does not miss the two notes"
mkdir -p .github; echo "By o@users.noreply.github.com" > .github/SECURITY.md; echo "Write to me@example.org" > CONTRIBUTING.md
git add -A; git -c user.email=else@users.noreply.github.com commit -qm "docs: notes"; git push -q origin main
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true
! grep -qE "MISSING: (SECURITY|CONTRIBUTING)" "$t/doctor" || bad "doctor.sh does not find the two notes"
grep -q "may be in CONTRIBUTING.md" "$t/doctor" && ! grep -q "may be in .github/SECURITY.md" "$t/doctor" || bad "doctor.sh takes a no-reply address for a real one"
grep -q "commits by else@users" "$t/doctor" || bad "doctor.sh does not see a wrong author on main"
sh tools/setup-github.sh > "$t/log" || { cat "$t/log"; bad setup-github.sh; }
jq -e '.repo.security_and_analysis | [.secret_scanning.status, .secret_scanning_push_protection.status] == ["enabled", "enabled"]' "$t/gh/state.json" > /dev/null || bad "secrets are not blocked"
sh tools/doctor.sh > "$t/doctor" 2> /dev/null || true; ! grep -q "blocks\{0,1\} pushes" "$t/doctor" || bad "doctor.sh does not see that secrets are blocked"
# The owner is asked to hide the address only if it shows, or if nothing tells.
address() { # what GitHub shows, private or not, expected answer
  jq --arg how "$1" --argjson private "$2" '.address = $how | .private = $private' "$t/gh/state.json" > "$t/state"; cp "$t/state" "$t/gh/state.json"
  code=0; sh tools/setup-github.sh address > "$t/log" 2>&1 || code=$?
  [ "$(wc -l < "$t/log")" -eq 1 ] && grep -q "^$3 " "$t/log" && ! grep -q '@' "$t/log" || { cat "$t/log"; bad "address $1, private $2: not $3"; }
  case $3 in ok|LATER) [ $code = 0 ] ;; *) [ $code = 1 ] ;; esac || bad "address $1: wrong exit code"
}
address shown false MISSING; address shown true MISSING; address none false ASK; address none true LATER; address rebased false ASK; address hidden true ok; address hidden false ok
git commit -q --allow-empty -m x; if git push -q origin HEAD:main 2> /dev/null; then bad "main took a direct push"; fi; git reset -q --hard origin/main
echo "What and why" > "$t/spec.md"; sh tools/create-issue.sh feature medium "Say hello" "$t/spec.md" > /dev/null
sh tools/claim.sh 1 feat/hello > /dev/null; git switch -qc feat/hello; echo hello > hello.txt; save "feat: say hello"
for line in '_Generated by [Claude Code](https://claude.ai/code)_' '[project thread](https://claude.ai/code/project/chan_1?thread=cmsg_1)' \
  'See https://claude.ai/chat/1' 'https://claude.ai/share/1' 'https://claude.ai/project/1' 'https://claude.ai/public/artifacts/1' \
  'https://claude.ai/artifact/1' '<!-- claude-projects-attribution: {"github_login":"owner"} -->'; do
  printf 'What and why\n%s\n' "$line" > "$t/credit.md"; refuses "credit an AI" sh tools/open-pr.sh 1 "feat: say hello" "$t/credit.md"
done
refuses "credit an AI.*from the issue" sh tools/create-issue.sh bug low "Credit" "$t/credit.md"
git commit -q --amend -m "feat: say hello" -m "See https://claude.ai/chat/1"
refuses "credit an AI.*from the commit messages" sh tools/open-pr.sh 1 "feat: say hello" "$t/spec.md"
git commit -q --amend -m "feat: say hello"
sh tools/open-pr.sh 1 "feat: say hello" "$t/spec.md" > /dev/null
# With a pull request open here, only its own trial merge counts, and a merge that GitHub is still making is not an answer.
trial() { # what the merge elsewhere shows, what the trial merge here shows, expected answer and its date
  jq --arg how "$1" --arg trial "$2" '.address = $how | .pulls["2"].trial = $trial' "$t/gh/state.json" > "$t/state"; cp "$t/state" "$t/gh/state.json"
  sh tools/setup-github.sh address > "$t/log" 2>&1 || true; grep -q "^$3 .*$4" "$t/log" || { cat "$t/log"; bad "merge elsewhere $1, trial merge $2: not $3"; }
}
trial shown hidden ok 2026-02-03; trial hidden shown MISSING 2026-02-03; trial shown 'later 3' ok 2026-02-03; trial shown 'later 99' WAIT 'pull request 2'; trial hidden 'later 99' WAIT 'pull request 2'
# Pictures go on a branch of their own, and nothing else changes.
mkdir "$t/shots"; echo one > "$t/shots/before.png"; echo two > "$t/shots/after.png"; echo x > "$t/shots/notes.txt"; echo x > "$t/shots/my shot.png"; at=$(git rev-parse HEAD)
sh tools/pictures.sh "$t/shots/before.png" "$t/shots/after.png" > "$t/log" 2> /dev/null; git fetch -q origin pictures; first=$(git rev-parse FETCH_HEAD)
[ "$(head -n 1 "$t/log")" = "![before](https://github.com/o/r/blob/$first/feat/hello/before.png?raw=true)" ] && [ "$(wc -l < "$t/log")" -eq 2 ] || { cat "$t/log"; bad "pictures.sh prints the wrong lines"; }
echo three > "$t/shots/after.png"; sh tools/pictures.sh "$t/shots/after.png" > /dev/null 2>&1; git fetch -q origin pictures
[ "$(git show FETCH_HEAD:feat/hello/after.png) $(git show FETCH_HEAD:feat/hello/before.png) $(git show "$first:feat/hello/after.png")" = "three one two" ] || bad "pictures.sh loses pictures"
second=$(git rev-parse FETCH_HEAD); sh tools/pictures.sh "$t/shots/after.png" > /dev/null 2>&1; [ "$(git ls-remote origin refs/heads/pictures | cut -f 1)" = "$second" ] || bad "the same picture made a new commit"
[ "$(git rev-list --count FETCH_HEAD)" = 2 ] && [ "$(git rev-parse HEAD)" = "$at" ] && [ -z "$(git status --porcelain)" ] || bad "pictures.sh touched the branch"
refuses "is not a png" sh tools/pictures.sh "$t/shots/notes.txt"; refuses "use only letters" sh tools/pictures.sh "$t/shots/my shot.png"
refuses "missing or empty" sh tools/pictures.sh "$t/shots/none.png"; refuses "two pictures" sh tools/pictures.sh "$t/shots/after.png" "$t/shots/../shots/after.png"
for gps in '\210\045\000\004\000\000\000\001' '\045\210\004\000\001\000\000\000' 'exif:GPSLatitude='; do
  printf "xxExif\\0\\0$gps" > "$t/shots/photo.jpg"; refuses "where it was taken" sh tools/pictures.sh "$t/shots/photo.jpg"
done
printf 'xxeXIfMM\0Screenshot' > "$t/shots/mac.png"; sh tools/pictures.sh "$t/shots/mac.png" > /dev/null || bad "a screenshot with harmless data is refused"
mkdir "$t/shots/old" "$t/shots/new"; for w in old new; do echo $w > "$t/shots/$w/start.png"; done
sh tools/pictures.sh "$t/shots/old/start.png" "$t/shots/new/start.png" > "$t/log"; grep -q '^!\[old-start\].*/old-start.png' "$t/log" && grep -q '^!\[new-start\].*/new-start.png' "$t/log" || { cat "$t/log"; bad "pictures with the same name in two folders"; }
echo four > "$t/shots/after.png"; refuses "not allowed" env GIT_AUTHOR_EMAIL=else@example.org sh tools/pictures.sh "$t/shots/after.png"
{ echo "Closes #1"; cat "$t/credit.md"; } > "$t/edited.md"
gh api -X PATCH 'repos/{owner}/{repo}/pulls/2' -F body=@"$t/edited.md" > /dev/null; refuses "credit an AI.*from the description" sh tools/ship-pr.sh 2
sh tools/open-pr.sh 1 "feat: say hello" "$t/spec.md" > /dev/null
refuses "needs an independent review" sh tools/ship-pr.sh 2
review() { # pull request, verdict, commit
  printf '## Independent review\nVerdict: %s\nCommit: %s\n' "$2" "$3" > "$t/review.md"; sh tools/review-pr.sh post "$1" "$t/review.md"
}
seen=$(sh tools/review-pr.sh show 2 | sed -n 's/^Commit: //p')
refuses "credit an AI.*from the review" review 2 "no blocking findings
See https://claude.ai/chat/1" "$seen"
git clone -q --depth 1 --branch feat/hello "file://$(git remote get-url origin | sed 's|^file://||')" "$t/thin-pr"
[ "$(cd "$t/thin-pr" && sh tools/review-pr.sh show 2 | sed -n 's/^Commit: //p')" = "$seen" ] || bad "review-pr.sh does not work in a shallow copy"
open_ones() { sh tools/review-pr.sh show 2 | sed -n 's/^  Review \([0-9]*\):$/\1/p' | tr '\n' ' '; }
settle() { for n in $(open_ones); do echo "Settled: review $n, the greeting, fixed in the description"; done; }
post() { gh api -X POST 'repos/{owner}/{repo}/pulls/2/reviews' -f event=COMMENT -F body=@"$1" > /dev/null; }
head2() { printf '## Independent review\nVerdict: %s\nCommit: %s\n' "$1" "$2"; }
# Two reviewers work side by side on one commit. The clean verdict is taken, and doesn't hide what the other one found.
head2 'no blocking findings' "$seen" > "$t/clean.md"; head2 'blocking findings' "$seen" > "$t/block.md"
sh tools/review-pr.sh post 2 "$t/clean.md" > /dev/null; sh tools/review-pr.sh post 2 "$t/block.md" > "$t/log"
grep -q 'Not settled yet: Review 102' "$t/log" || bad "review-pr.sh does not say which review is open"
refuses "fix the findings" sh tools/ship-pr.sh 2
sh tools/review-pr.sh post 2 "$t/clean.md" > "$t/log" || bad "a second reviewer can't post beside the first"
grep -q 'Not settled yet: Review 102' "$t/log" || bad "a clean verdict beside a rejection says nothing"
refuses "nobody settled" sh tools/ship-pr.sh 2
{ cat "$t/block.md"; echo "a second finding"; } > "$t/block2.md"; sh tools/review-pr.sh post 2 "$t/block2.md" > /dev/null
[ "$(open_ones)" = "102 104 " ] || bad "review-pr.sh does not show all open reviews"
sh tools/review-pr.sh show 2 > "$t/log"; ! grep 'a second finding' "$t/log" && [ "$(grep -c 'form your own view' "$t/log")" = 2 ] || bad "a second reviewer is shown what the first one found"
sh tools/review-pr.sh show 2 all > "$t/log"; grep -q 'a second finding' "$t/log" && [ "$(grep -c '^Commit: ' "$t/log")" = 1 ] || bad "review-pr.sh does not show all earlier findings"
for how in '' '<finding>, <how>' 'the greeting, fixed' 'review 102, <finding>, fixed' 'review 102, fixed' 'review 102, the greeting, fixed-width still open' 'review 102, the greeting, still open' \
  'review 102, the greeting, not fixed' 'review 102, the fixed greeting, still open' 'the greeting of review 102, fixed'; do
  { cat "$t/clean.md"; echo "Settled: $how"; echo "Settled: review 104, the rest, fixed"; } > "$t/copy.md"
  refuses "must look like" sh tools/review-pr.sh post 2 "$t/copy.md"
  post "$t/copy.md"; [ "$(open_ones)" = "102 104 " ] || bad "a review posted by hand with 'Settled: $how' settles something"
done
# Each one settles only the reviews it names.
{ cat "$t/clean.md"; echo "Settled: review 104, the rest, fixed"; } > "$t/copy.md"; sh tools/review-pr.sh post 2 "$t/copy.md" > "$t/log"
grep -q 'Not settled yet: Review 102 $' "$t/log" || { cat "$t/log"; bad "a verdict settles a review it does not name"; }
refuses "nobody settled.*Review 102" sh tools/ship-pr.sh 2
{ cat "$t/clean.md"; echo "Settled: review 10, the greeting, fixed"; } > "$t/copy.md"; post "$t/copy.md"; [ "$(open_ones)" = "102 " ] || bad "review 10 is taken for review 102"
{ cat "$t/clean.md"; settle; } > "$t/copy.md"; sh tools/review-pr.sh post 2 "$t/copy.md" > "$t/log"
! grep 'Not settled' "$t/log" && [ -z "$(open_ones)" ] || bad "a settled review stays open"
refuses "run test-pr.sh" sh tools/ship-pr.sh 2
# Findings on an earlier commit are not another reviewer's: a clean verdict without a line for them is refused.
sed "s/^Commit: .*/Commit: $(git rev-parse HEAD~1)/" "$t/block.md" > "$t/before.md"; post "$t/before.md"
refuses "Add a line for each" sh tools/review-pr.sh post 2 "$t/clean.md"
sh tools/review-pr.sh show 2 | grep -q "Commit: $(git rev-parse HEAD~1)" || bad "review-pr.sh does not show findings on an earlier commit"
post "$t/clean.md"; refuses "nobody settled" sh tools/ship-pr.sh 2
# Only the whole verdict line counts as clean.
sed 's/^Verdict: .*/& except a leak/' "$t/clean.md" > "$t/almost.md"; post "$t/almost.md"
[ "$(sh tools/review-pr.sh show 2 all | grep -c 'except a leak')" = 1 ] || bad "a verdict with an exception counts as clean"
{ cat "$t/clean.md"; settle; } > "$t/copy.md"; sh tools/review-pr.sh post 2 "$t/copy.md" > /dev/null
# When GitHub doesn't answer, nobody knows whether a finding is open.
for do in 'review-pr.sh show' ship-pr.sh; do refuses "could not read the earlier reviews" env FAKE_NO_REVIEWS=page sh tools/$do 2; ! grep -q MERGED: "$t/log" || bad "$do went on without the earlier reviews"; done
# Reviews written in the browser have CR LF line ends.
crlf() { awk '{ printf "%s\r\n", $0 }' "$1" > "$t/crlf.md"; post "$t/crlf.md"; }
crlf "$t/block.md"; { cat "$t/clean.md"; settle; } > "$t/copy.md"; crlf "$t/copy.md"
[ -z "$(open_ones)" ] || bad "a review with CR LF line ends settles nothing"
# A review that blocks and quotes a clean verdict, before or after its own, still blocks, also when it was posted by hand.
for v in 'blocking findings\nVerdict: no blocking findings' 'no blocking findings\nVerdict: blocking findings'; do
  printf "## Independent review\nCommit: %s\nVerdict: $v\n" "$seen" > "$t/quote.md"; refuses "indent it" sh tools/review-pr.sh post 2 "$t/quote.md"
  gh api -X POST 'repos/{owner}/{repo}/pulls/2/reviews' -f event=COMMENT -f commit_id="$seen" -F body=@"$t/quote.md" > /dev/null; refuses "fix the findings" sh tools/ship-pr.sh 2
done
refuses "fix the findings" sh tools/ship-pr.sh 2
[ "$(open_ones | wc -w)" -eq 2 ] || bad "a quoted verdict hides a blocking review"
{ cat "$t/clean.md"; settle; } > "$t/copy.md"; sh tools/review-pr.sh post 2 "$t/copy.md" > /dev/null
sh tools/test-pr.sh 2 > /dev/null
# GitHub gives 100 reviews at a time. What comes after the first hundred counts too: a rejection, and the verdict that settles it.
jq '.reviews["2"] += [range(0; 100) | "looks fine"]' "$t/gh/state.json" > "$t/state"; cp "$t/state" "$t/gh/state.json"
post "$t/block.md"; refuses "fix the findings" sh tools/ship-pr.sh 2
far=$(open_ones); [ "$(echo $far | wc -w)" -eq 1 ] && [ "${far% }" -gt 200 ] || bad "a rejection after the first hundred reviews goes unseen: '$far'"
sh tools/review-pr.sh show 2 all | grep -q "^  Commit: $seen" || bad "review-pr.sh does not show a finding after the first hundred reviews"
post "$t/clean.md"; refuses "nobody settled.*Review ${far% }" sh tools/ship-pr.sh 2
refuses "could not read the earlier reviews" env FAKE_NO_REVIEWS='select(.id' sh tools/ship-pr.sh 2
{ cat "$t/clean.md"; settle; } > "$t/copy.md"; sh tools/review-pr.sh post 2 "$t/copy.md" > "$t/log"; ! grep 'Not settled' "$t/log" || bad "a verdict after the first hundred reviews settles nothing"
sh tools/ship-pr.sh 2 > "$t/log" 2>&1 || { cat "$t/log"; bad ship-pr.sh; }
grep -q 'MAIN IS GREEN' "$t/log" || bad "no green main"
ok "a change goes from issue to merge, and only with a review"

# The next two parts run beside the others, each with its own folder and its own GitHub.
mkdir "$t/two" "$t/three"; cp -R "$t/gh" "$t/spec.md" "$t/two/"; cp "$t/spec.md" "$t/three/"
(
t="$t/two"; export FAKE_GH="$t/gh"; cd "$t/gh/work"; git remote set-url origin "$t/gh/repo.git"

# A claim counts also behind a hundred other comments.
fake() { jq "$1" "$t/gh/state.json" > "$t/state"; cp "$t/state" "$t/gh/state.json"; } # changes what GitHub holds
now() { jq -r "$1" "$t/gh/state.json"; }
sh tools/create-issue.sh bug low "Much talk" "$t/spec.md" > /dev/null; n=$(now .n)
fake ".issues[\"$n\"].comments = [range(100) | \"talk\"]"
sh tools/claim.sh "$n" fix/first > /dev/null || bad "a claim behind 100 comments does not count"
refuses "already claimed by fix/first" sh tools/claim.sh "$n" fix/second
sh tools/claim.sh "$n" fix/first release > /dev/null; sh tools/claim.sh "$n" fix/second > /dev/null || bad "a claim that was given back still counts"
ok "claims are found behind a hundred comments"

# A refused merge, and a check on main that was replaced.
ready() { # name: a reviewed and tested pull request, its number in $pr
  sh tools/create-issue.sh feature medium "$1" "$t/spec.md" > /dev/null; issue=$(now .n)
  git fetch -q origin; git switch -qc "feat/$1" origin/main; echo "$1" > "$1.txt"; save "feat: $1"
  sh tools/open-pr.sh "$issue" "feat: $1" "$t/spec.md" > /dev/null; pr=$(now .n)
  printf '## Independent review\nVerdict: no blocking findings\nCommit: %s\n' "$(sh tools/review-pr.sh show "$pr" | sed -n 's/^Commit: //p')" > "$t/review.md"
  sh tools/review-pr.sh post "$pr" "$t/review.md" > /dev/null; sh tools/test-pr.sh "$pr" > /dev/null
}
ships() { sh tools/ship-pr.sh "$pr" > "$t/log" 2>&1 && grep -q 'MAIN IS GREEN' "$t/log" || { cat "$t/log"; bad "$*"; }; }
ready refused; fake '.refuse = ["no", "no", "no", "ok"]'
refuses "refused the merge three times" sh tools/ship-pr.sh "$pr"
[ "$(now .refuse[0])" = ok ] && [ "$(now ".pulls[\"$pr\"].state")" = open ] || bad "it did not stop after three refusals"
fake '.refuse = ["no", "no+main", "no", "no"]'; ships "refusals before a newer main still count"
grep -q 'took in the newest main' "$t/log" || bad "it did not take in the newer main"
ready again; h=$(git rev-parse HEAD)
fake ".pulls[\"$pr\"].comments |= [range(100) | \"talk\"] + ."
fake ".older[\"$h\"] = [\"cancelled\"] | .slow[\"$h\"] = 2"; ships "a cancelled run hides the new one"
ready newest; h=$(git rev-parse HEAD); fake ".older[\"$h\"] = [\"failure\", \"success\", \"cancelled\"] | .slow[\"$h\"] = 0"; ships "an older failure still counts"
ready replaced; fake '.refuse = ["replaced"]'; ships "it did not follow the newer main"
grep -q 'following' "$t/log" || bad "the check on main was not replaced"
ready unstarted; fake '.refuse = ["unstarted"]'; ships "it waited for a check that never comes"
ready red; fake '.refuse = ["replaced by red"]'; refuses "A later merge is in it too" sh tools/ship-pr.sh "$pr"
fake '.issues |= map_values(if .title == "Urgent: CI failed" then .state = "closed" else . end)'; git fetch -q origin
cp tools/protect-main.json "$t/protect"; echo '{}' > tools/protect-main.json
refuses "names no required check" sh -c 'set -eu; . tools/lib.sh; state=$(state_of origin/main); echo "$state"'; cp "$t/protect" tools/protect-main.json
ready cancelled; fake '.refuse = ["cancelled"]'; refuses "Start the CI workflow on main again" sh tools/ship-pr.sh "$pr"
ok "a refused merge stops, and a replaced check is followed to the newest main"

# Releases, from the first draft to going back a version.
land() { git switch -q main; git fetch -q origin; git reset -q --hard origin/main; echo "$2" > "$1"; save "$2"; FAKE_SERVER=1 git push -q origin main; gh api 'repos/{owner}/{repo}' > /dev/null; }
runs() { now "[.wruns[] | select(.path == \"$1\")] | $2"; }
versions() { now '[.releases[] | select(.draft | not).tag_name] | join(" ")'; }
land start.txt "feat: start"
sh "$root/apply.sh" release > /dev/null; save "chore: files for releases"; FAKE_SERVER=1 git push -q origin main
sh tools/release.sh --draft > /dev/null; sh tools/release.sh --draft > "$t/log"
grep -q "^release id: $(now '.releases[0].id')\$" "$t/log" || bad "release.sh does not name the draft"
[ "$(now '[.releases[] | "\(.tag_name) \(.draft)"] | join(",")')" = "v0.1.0 true" ] || bad "expected one draft of v0.1.0"
[ "$(runs deploy.yml length)" = 0 ] || bad "a draft went live"
gh api -X PATCH "repos/{owner}/{repo}/releases/$(now '.releases[0].id')" -F draft=false > /dev/null
[ "$(runs deploy.yml 'last.display_title')" = "Deploy v0.1.0" ] || bad "the published draft was not deployed"
mkdir -p docs; land docs/note.md "docs: a note"
sh tools/release.sh | grep -q '^nothing for users since v0.1.0' || bad "documents alone made a release"
land one.txt "feat: one"; land two.txt "feat: two"
git clone -q --depth 1 "file://$t/gh/repo.git" "$t/thin-release"
(cd "$t/thin-release" && sh tools/release.sh) > "$t/log" 2>&1 || { cat "$t/log"; bad "release.sh in a shallow copy"; }
[ "$(versions)" = "v0.1.0 v0.1.1" ] || { cat "$t/log"; bad "a shallow copy did not release v0.1.1"; }
[ "$(now '.releases[-1].body')" = "$(printf -- '- docs: a note\n- feat: one\n- feat: two')" ] || bad "the notes of v0.1.1 are not what was merged"
[ "$(runs deploy.yml 'last | "\(.display_title) \(.conclusion)"')" = "Deploy v0.1.1 success" ] || bad "v0.1.1 was not deployed"
sh tools/release.sh | grep -q '^nothing for users since v0.1.1' || bad "the same commit was released twice"
fake '.releases += [{tag_name: "v0.1.9", draft: false, id: 9}, {tag_name: "v0.1.10", draft: false, id: 10}]'
git tag v0.1.9 v0.1.1; git tag v0.1.10 v0.1.1; git push -q origin v0.1.9 v0.1.10; land three.txt "feat: three"
sh tools/release.sh --draft > /dev/null; [ "$(now '.releases[-1].tag_name')" = v0.1.11 ] || bad "v0.1.11 comes after v0.1.10"
NEXT=v0.2.0 sh tools/release.sh > /dev/null; [ "$(runs deploy.yml 'last.display_title')" = "Deploy v0.2.0" ] || bad "NEXT does not choose the number"
land red.txt "feat: red"; h=$(git rev-parse HEAD); fake ".older[\"$h\"] = [\"success\"] | .runs[\"main:$h\"] = \"failure\""; refuses "has not passed" sh tools/release.sh
ok "a release takes the next number, and only for users and with green checks"

refuses "no published version v9.9.9" sh tools/go-back.sh v9.9.9
refuses "usage: go-back.sh" sh tools/go-back.sh
refuses "Without that file" sh tools/go-back.sh resume
sh tools/go-back.sh v0.1.0 > "$t/log"; grep -q 'no automatic releases to pause' "$t/log" || bad "go-back.sh without automatic releases"
git switch -q main; sh "$root/apply.sh" 3 > /dev/null; save "chore: automatic releases"; FAKE_SERVER=1 git push -q origin main
land four.txt "feat: four"; [ "$(runs deploy.yml 'last.display_title')" = "Deploy v0.2.1" ] || bad "a merge was not released by itself"
fake '.wruns += [{id: 900, path: "release.yml", status: "in_progress", left: 2}, {id: 901, path: "deploy.yml", status: "in_progress", left: 3}]'
sh tools/go-back.sh v0.1.1 > /dev/null
[ "$(now '[.wruns[] | select(.id == 900 or .id == 901).status] | join(" ")')" = "completed completed" ] || bad "go-back.sh did not wait for running releases"
[ "$(runs deploy.yml 'last | "\(.display_title) \(.conclusion)"')" = "Deploy v0.1.1 success" ] || bad "the older version was not deployed"
runs deploy.yml 'last.log' | grep -q 'project.sh deploy production' || bad "nothing was deployed"
if runs deploy.yml 'last.log' | grep -q 'project.sh migrate'; then bad "going back changed the data"; fi
[ "$(now '.disabled | join(" ")')" = release.yml ] || bad "automatic releases were not paused"
before=$(versions); land fix.txt "fix: the fault"; [ "$(versions)" = "$before" ] || bad "a release went out during the pause"
sh tools/go-back.sh resume > /dev/null
[ "$(now '.disabled | length')" = 0 ] && [ "$(runs deploy.yml 'last.display_title')" = "Deploy v0.2.2" ] || bad "resume did not release the fix"
n=$(runs deploy.yml length); fake '.wruns += [{id: 902, path: "deploy.yml", status: "in_progress", left: 999}]'
refuses "deploy.yml is still running" sh tools/go-back.sh v0.1.1; [ "$(runs deploy.yml length)" = $((n + 1)) ] || bad "it deployed beside a running deployment"
ok "going back pauses releases, waits, and leaves the data alone"
) > "$t/two.out" 2>&1 & two=$!
(
t="$t/three"

# The blueprint's repository uses its own scripts.
sh "$root/tests/fakegh/new.sh" "$t/own"; cd "$t/own/work"; export FAKE_GH="$t/own"
mkdir -p tests .github/workflows; cp "$root/agent-blueprint.md" "$root/apply.sh" .; cp "$root/tests/own.sh" tests/; cp "$root/.github/protect-main.json" .github/
printf 'name: CI\non: push\njobs:\n  check:\n    steps:\n      - run: "true"\n' > .github/workflows/ci.yml
save "docs: start"; git push -q origin main; own() { sh tests/own.sh "$@"; }
own create-issue bug low "A typo" "$t/spec.md" > /dev/null; own claim 1 fix/typo > /dev/null
git switch -qc fix/typo; echo more >> agent-blueprint.md; save "fix: a typo"; own open-pr 1 "fix: a typo" "$t/spec.md" > /dev/null
refuses "needs an independent review" own ship-pr 2
printf '## Independent review\nVerdict: no blocking findings\nCommit: %s\n' "$(own review-pr show 2 | sed -n 's/^Commit: //p')" > "$t/review.md"
own review-pr post 2 "$t/review.md" > /dev/null; own test-pr 2 > /dev/null; own ship-pr 2 > "$t/log" 2>&1 || { cat "$t/log"; bad "own.sh ship-pr"; }
grep -q 'MAIN IS GREEN' "$t/log" && [ -z "$(git status --porcelain)" ] || bad "the scripts were left in the repository"
rm tools/.from-blueprint; refuses "not written by own.sh" own review-pr show 2; [ -f tools/lib.sh ] || bad "own.sh deleted somebody's folder"
ok "the blueprint's repository reviews and merges with its own scripts"
) > "$t/three.out" 2>&1 & three=$!

# Only Markdown under docs/ or in the top folder merges without a review. Other files under docs/ are code.
pr=2
for f in docs/site.js prompts/system.md docs/guide.md NOTES.md docs/käyttö.md CLAUDE.md docs/project.md mixed.md AGENTS.override.md .codex/hooks.json .agents/skills/x/SKILL.md tools/ä.sh 'tools/a"b.sh'; do
  pr=$((pr + 1)); git fetch -q origin; git switch -qc "add-$pr" origin/main
  mkdir -p "$(dirname "$f")"; echo text > "$f"; [ "$f" != mixed.md ] || echo code > mixed.js; save "docs: add $f"
  sh tools/open-pr.sh 1 "docs: add $f" "$t/spec.md" > /dev/null
  case $f in
    CLAUDE.md|AGENTS.override.md|docs/project.md|mixed.md) refuses "needs an independent review" sh tools/ship-pr.sh $pr ;;
    tools/*|.codex/*|.agents/*) refuses "the owner decides" sh tools/ship-pr.sh $pr ;;
    docs/guide.md) # A rejection stops a document too, though it needs no review.
      printf '## Independent review\nVerdict: blocking findings\nCommit: %s\n' "$(git rev-parse HEAD)" > "$t/review.md"; sh tools/review-pr.sh post $pr "$t/review.md" > /dev/null
      refuses "nobody settled.*Review 101" sh tools/ship-pr.sh $pr
      printf '## Independent review\nVerdict: no blocking findings\nCommit: %s\nSettled: review 101, the wording, fixed\n' "$(git rev-parse HEAD)" > "$t/review.md"; sh tools/review-pr.sh post $pr "$t/review.md" > /dev/null
      sh tools/ship-pr.sh $pr > "$t/log" 2>&1 || { cat "$t/log"; bad "a document whose rejection is settled does not merge"; } ;;
    docs/*.md|NOTES.md) sh tools/ship-pr.sh $pr > "$t/log" 2>&1 || { cat "$t/log"; bad "$f is a document and needs no review"; } ;;
    *) refuses "needs an independent review" sh tools/ship-pr.sh $pr ;;
  esac
  case $f in docs/site.js|prompts/*|mixed.md) slow=smoke ;; *) slow= ;; esac
  case $f in tools/*|.codex/*|.agents/*) ;; *) [ "$(sh tools/affected-tests.sh)" = "$slow" ] || bad "$f should get the slow tests '$slow'" ;; esac
done
latin=$(printf 'tools/k\344ytt\366.sh') # a name in an older encoding, which some systems can't store
git switch -qc latin origin/main; if (echo text > "$latin") 2> /dev/null; then
  pr=$((pr + 1)); save "chore: a tool"; sh tools/open-pr.sh 1 "chore: a tool" "$t/spec.md" > /dev/null
  refuses "the owner decides" env LC_ALL=C.UTF-8 sh tools/ship-pr.sh $pr
fi
refuses "could not compare" sh -c 'set -eu; . tools/lib.sh; files=$(changed no-such-commit HEAD); echo went on'
cp tools/lib.sh "$t/lib.sh"; sed '/^docs=/d' "$t/lib.sh" > tools/lib.sh; refuses "older than this script" sh tools/affected-tests.sh; cp "$t/lib.sh" tools/lib.sh
ok "only documents merge without a review"

# Documents alone make no release. A prompt does, also when it moves into docs/.
(
export FAKE_GH="$t/gh-release"; sh "$root/tests/fakegh/new.sh" "$FAKE_GH"; cd "$FAKE_GH/work"; sh "$root/apply.sh" release > /dev/null
sed -i.bak 's/todo [a-z-]* ;;/true ;;/' tools/project.sh; rm tools/project.sh.bak
land() { save "$1"; git push -q origin main; }
mkdir prompts; echo "a long enough prompt" > prompts/system.md; land "feat: a prompt"; sh tools/release.sh > /dev/null
mkdir -p docs; echo text > docs/käyttö.md; echo text > NOTES.md; land "docs: notes"
sh tools/release.sh > "$t/log"; grep -q "nothing for users since v0.1.0" "$t/log" || bad "documents alone made a release"
git mv prompts/system.md docs/system.md; land "feat: drop the prompt"
cp tools/lib.sh "$t/lib.sh"; for w in '/^docs=/d' '/^state_of() {/,/^}/d'; do sed "$w" "$t/lib.sh" > tools/lib.sh; refuses "older than this script" sh tools/release.sh; done; cp "$t/lib.sh" tools/lib.sh
sh tools/release.sh > "$t/log"; grep -q "published v0.1.1" "$t/log" || { cat "$t/log"; bad "a prompt that moved into docs/ made no release"; }
)
ok "documents alone make no release"

# A review, a test record and the owner's yes survive a newer main, but not code that moved to a similar place.
sh tools/create-issue.sh feature medium "Change a twin" "$t/spec.md" > "$t/log"; issue=$(grep -oE '[0-9]+$' "$t/log" | tail -n 1)
git fetch -q origin; git switch -qc feat/twin origin/main; cp tools/twins.txt "$t/twins"
twin() { awk -v n="$1" '{ print } $0 == "c" && ++i == n { print "new" }' "$t/twins" > tools/twins.txt; save "feat: change twin $1"; git push -q origin HEAD; }
twin 1; seen=$(git rev-parse HEAD)
pr=$(sh tools/open-pr.sh "$issue" "feat: change a twin" "$t/spec.md" | grep -oE '[0-9]+$' | tail -n 1)
review "$pr" 'no blocking findings' "$seen" > /dev/null; sh tools/test-pr.sh "$pr" > /dev/null
refuses "the owner decides" sh tools/ship-pr.sh "$pr"
twin 2; moved=$(git rev-parse HEAD)
refuses "the owner decides" sh tools/ship-pr.sh "$pr" --owner-ok "$seen"
refuses "needs an independent review" sh tools/ship-pr.sh "$pr" --owner-ok "$moved"
refuses "review what is new" review "$pr" 'no blocking findings' "$seen"
review "$pr" 'no blocking findings' "$moved" > /dev/null
refuses "run test-pr.sh" sh tools/ship-pr.sh "$pr" --owner-ok "$moved"
twin 1; review "$pr" 'no blocking findings' "$seen" > /dev/null
git switch -q --detach origin/main; echo newer > newer.txt; save "feat: something else"; FAKE_SERVER=1 git push -q origin HEAD:main; git switch -q feat/twin
sh tools/ship-pr.sh "$pr" --owner-ok "$seen" > "$t/log" 2>&1 || { cat "$t/log"; bad "a newer main must keep the review, the test record and the yes"; }
grep -q 'took in the newest main' "$t/log" || bad "the newer main was not taken in"
ok "records survive a newer main, but not moved code"

# What the comparison says about odd commits, in a copy that has only main.
git clone -q "file://$t/gh/repo.git" "$t/fresh"; cd "$t/fresh"; . "$t/gh/work/tools/lib.sh"
! git cat-file -e "$seen" 2> /dev/null || bad "this copy should not have the reviewed commit yet"
covers "$seen" "$(git rev-parse HEAD)" || bad "a commit that is only on GitHub was not fetched"
for c in '' HEAD "$(printf '%040d' 0)"; do ! covers "$c" "$(git rev-parse HEAD)" || bad "'$c' is not a reviewed commit"; done
git switch -qc mine; echo mine > both.txt; save mine; mine=$(git rev-parse HEAD)
git switch -q --detach origin/main; echo theirs > both.txt; save theirs; git update-ref refs/remotes/origin/main HEAD
! covers "$mine" "$(git rev-parse HEAD)" || bad "a conflict needs a new review"
ok "odd commits and conflicts do not count as reviewed"

# The same with a login that can't set a commit status and that adds a footer to every description.
pass() { # pull request: post a clean review and the test record
  seen=$(sh tools/review-pr.sh show "$1" | sed -n 's/^Commit: //p'); review "$1" 'no blocking findings' "$seen" > /dev/null; sh tools/test-pr.sh "$1" > /dev/null
}
branch() { git fetch -q origin; git switch -qc "$1" origin/main; } # name
change() { sh tools/open-pr.sh 1 "$1" "$t/spec.md" | sed 's/.*\///'; } # title: prints the number
export FAKE_GH="$t/gh2" FAKE_NO_STATUS=1 FAKE_FOOTER=1
sh "$root/tests/fakegh/new.sh" "$t/gh2"; cd "$t/gh2/work"
git commit -q --allow-empty -m start; sh "$root/apply.sh" > /dev/null
sed -i.bak 's/todo [a-z-]* ;;/true ;;/' tools/project.sh; rm tools/project.sh.bak
printf 'o@users.noreply.github.com\nno AI mention\n' > tools/allowed-authors
save "chore: first version"; git push -q origin main
refuses "could not set the 'gate' status" sh tools/setup-github.sh
mv tools/ship-pr.sh "$t/ship"; refuses "which sets it, is not here" sh tools/setup-github.sh; mv "$t/ship" tools/ship-pr.sh
! grep -q '"Protect main"' "$t/gh2/state.json" || bad "rules were made that nothing can pass"
sed -i.bak -e '/"context": "gate"/d' -e 's/\("integration_id": 15368 }\),/\1/' tools/protect-main.json; rm tools/protect-main.json.bak
jq . tools/protect-main.json > /dev/null; save "chore: no gate status"; git push -q origin main
cp "$t/gh2/state.json" "$t/state"; jq '.private = true' "$t/state" > "$t/gh2/state.json"
FAKE_READS_RULES_ONLY=1 sh tools/setup-github.sh > "$t/log" || { cat "$t/log"; bad "a private repository on a free plan can't be set up"; }
for w in 'NOT HERE ruleset Protect main' 'NOT HERE main: pull_request' 'NOT HERE private reports' 'no setting of the owner'; do grep -q "$w" "$t/log" || bad "setup-github.sh does not say '$w' in a private repository"; done
! grep -q 'MISSING' "$t/log" || bad "setup-github.sh sends the owner after what the plan lacks"
cp "$t/state" "$t/gh2/state.json"
if FAKE_READS_RULES_ONLY=1 sh tools/setup-github.sh > "$t/log"; then bad "a login that can't make the rules counts as done"; fi
grep -q 'MISSING  ruleset Protect main' "$t/log" && grep -q '/settings/rules' "$t/log" || bad "setup-github.sh does not send the owner to the rules of a public repository"
sh tools/setup-github.sh > "$t/log" || { cat "$t/log"; bad "setup-github.sh without gate"; }
mv tools/ship-pr.sh "$t/ship"; sh tools/setup-github.sh > "$t/log" || bad "a project with its own merge tool can't be set up"; mv "$t/ship" tools/ship-pr.sh
! grep 'ruleset $' "$t/log" || bad "setup-github.sh reads the tag rules before they are there"
sh "$root/apply.sh" release > /dev/null; sh tools/setup-github.sh > "$t/log" || { cat "$t/log"; bad "setup-github.sh with the files for releases"; }
[ "$(jq '[.rulesets[]|select(.target == "tag")]|length' "$FAKE_GH/state.json")" = 1 ] || bad "the version tags are not protected"
git checkout -q .; git clean -fdq
sh tools/create-issue.sh feature medium "Say hello" "$t/spec.md" > /dev/null
export FAKE_SESSION='
---
_Generated by [Claude Code](https://claude.ai/code/session_1)_'
branch feat/one; echo 1 > one; save "feat: one"; n=$(change "feat: one"); pass "$n"; unset FAKE_SESSION
sh tools/ship-pr.sh "$n" > "$t/log" 2>&1 || { cat "$t/log"; bad "ship-pr.sh with a footer and without gate"; }
branch feat/credit; echo 2 > two; save "feat: two"; n=$(change "feat: two"); pass "$n"
gh api -X PATCH "repos/{owner}/{repo}/pulls/$n" -f body="Closes #1. Generated with Claude Code" > /dev/null
refuses "credit an AI" sh tools/ship-pr.sh "$n"
gh api -X PATCH "repos/{owner}/{repo}/pulls/$n" -f body="Closes #1
_Generated by [Claude Code](https://claude.ai/code)_" > /dev/null
refuses "credit an AI" sh tools/ship-pr.sh "$n"
unset FAKE_FOOTER
gh api -X PATCH "repos/{owner}/{repo}/pulls/$n" -f body="Closes #1
Generated with Claude Code" > /dev/null
refuses "credit an AI" sh tools/ship-pr.sh "$n"; export FAKE_FOOTER=1
ok "a login without all rights can merge, and only the added footer passes"

# The owner decides about changes to the tools, until they leave that to the review.
branch chore/setting; sed -i.bak 's/^tool_changes=owner/tool_changes=review/' tools/lib.sh; rm tools/lib.sh.bak
save "chore: leave tools to the review"; n=$(change "chore: leave tools to the review"); pass "$n"
refuses "the owner decides" sh tools/ship-pr.sh "$n"
sh tools/ship-pr.sh "$n" --owner-ok "$seen" > "$t/log" 2>&1 || { cat "$t/log"; bad "ship-pr.sh --owner-ok"; }
branch chore/tool; echo '# more' >> tools/claim.sh; save "chore: tool"; n=$(change "chore: tool")
refuses "needs an independent review" sh tools/ship-pr.sh "$n"; pass "$n"
sh tools/ship-pr.sh "$n" > "$t/log" 2>&1 || { cat "$t/log"; bad "the review should be enough for tools"; }
branch chore/wide; sed -i.bak "s/^docs=.*/docs='.'/" tools/lib.sh; rm tools/lib.sh.bak; save "chore: wide"; n=$(change "chore: wide")
refuses "needs an independent review" sh tools/ship-pr.sh "$n"; git checkout -q --detach origin/main
branch docs/agents; mkdir -p .github; echo rules > .github/copilot-instructions.md; save "docs: agents"; n=$(change "docs: agents")
refuses "needs an independent review" sh tools/ship-pr.sh "$n"
branch feat/outside; echo out > out; save "feat: outside"; n=$(change "feat: outside"); pass "$n"
jq --arg n "$n" '.pulls[$n].repo = "stranger/r"' "$FAKE_GH/state.json" > "$t/state"; cp "$t/state" "$FAKE_GH/state.json"
git push -q origin "HEAD:refs/pull/$n/head"; refuses "the owner decides" sh tools/ship-pr.sh "$n"
branch chore/old-lib; sed -i.bak '/^has_gate()/d' tools/lib.sh; rm tools/lib.sh.bak
refuses "older than this script" sh tools/ship-pr.sh "$n"; refuses "older than this script" sh tools/setup-github.sh; git checkout -q tools/lib.sh
sed -i.bak '/^verdict_of()/d' tools/lib.sh; rm tools/lib.sh.bak
refuses "older than this script" sh tools/ship-pr.sh "$n"; refuses "older than this script" sh tools/review-pr.sh show "$n"; git checkout -q tools/lib.sh
# Without one clear pattern on main nothing counts as a document, whatever the branch says.
branch docs/plain; echo text > PLAIN.md; save "docs: plain"; n=$(change "docs: plain")
git show origin/main:tools/lib.sh > "$t/lib.sh"
for how in '/^docs=/d' "s/^docs=.*/docs='^'\"P\"'LAIN'/" "s/^docs=.*/docs='.'; docs=x/" "s/^\(docs=.*\)/\1@docs=x/"; do
  git switch -q --detach origin/main; sed "$how" "$t/lib.sh" | tr '@' '\n' > "$t/lib.new"; cp "$t/lib.new" tools/lib.sh
  save "chore: another pattern"; FAKE_SERVER=1 git push -q origin HEAD:main; git switch -q docs/plain
  refuses "needs an independent review" sh tools/ship-pr.sh "$n"
done
unset FAKE_NO_STATUS FAKE_FOOTER
ok "the owner can leave changes to tools to the review, but no change can do that for itself"

# This part runs beside the others too. Light merges without an issue or slow tests, but not without a review. In yolo the review comes before the release.
mkdir "$t/four"; cp "$t/spec.md" "$t/four/"
(
t="$t/four"; export FAKE_GH="$t/gh"; sh "$root/tests/fakegh/new.sh" "$FAKE_GH"; cd "$FAKE_GH/work"
now() { jq -r "$1" "$FAKE_GH/state.json"; }
fake() { jq "$1" "$FAKE_GH/state.json" > "$t/state"; cp "$t/state" "$FAKE_GH/state.json"; }
sh "$root/apply.sh" light > /dev/null; sh "$root/apply.sh" release > /dev/null 2>&1 || { save half; sh "$root/apply.sh" release > /dev/null; }
sed -i.bak 's/todo [a-z-]* ;;/true ;;/' tools/project.sh; rm tools/project.sh.bak
printf '%s\n' o@users.noreply.github.com 'no AI mention' > tools/allowed-authors; save "chore: first version"; git push -q origin main
sh tools/setup-github.sh > "$t/log" || { cat "$t/log"; bad "a light project can't be set up"; }
new() { # file, title: a pull request without an issue, its number in $n
  branch "add-$(basename "$1")"; mkdir -p "$(dirname "$1")"; echo "$2" >> "$1"; save "$2"; n=$(sh tools/open-pr.sh - "$2" "$t/spec.md" | sed 's/.*\///'); }
ship() { sh tools/ship-pr.sh "$@" > "$t/log" 2>&1 && grep -q 'MAIN IS GREEN' "$t/log" || { cat "$t/log"; bad "ship-pr.sh $*"; }; }
clean() { review "$n" 'no blocking findings' "$(sh tools/review-pr.sh show "$n" | sed -n 's/^Commit: //p')" > /dev/null; }
new one.txt "feat: one"; [ "$(now ".pulls[\"$n\"].body")" = "What and why" ] || bad "a pull request without an issue names one"
refuses "needs an independent review" sh tools/ship-pr.sh "$n"; clean; ship "$n"
[ "$(now '.issues | length')" = 0 ] || bad "a light project made an issue"
# A branch can't switch by itself.
new two.txt "feat: two"; sed -i.bak 's/^mode=light/mode=yolo/' tools/lib.sh; rm tools/lib.sh.bak; save "chore: yolo"; git push -q origin HEAD
refuses "the owner decides" sh tools/ship-pr.sh "$n"; h=$(git rev-parse HEAD); refuses "needs an independent review" sh tools/ship-pr.sh "$n" --owner-ok "$h"
clean; ship "$n" --owner-ok "$h"
new three.txt "feat: three"; ship "$n"
new CLAUDE.md "docs: a rule"; refuses "needs an independent review" sh tools/ship-pr.sh "$n"
new tools/more.sh "chore: a tool"; refuses "needs an independent review" sh tools/ship-pr.sh "$n" --owner-ok "$(git rev-parse HEAD)"
new four.txt "feat: four"; review "$n" 'blocking findings' "$(git rev-parse HEAD)" > /dev/null; refuses "nobody settled" sh tools/ship-pr.sh "$n"
new five.txt "feat: five"; fake ".pulls[\"$n\"].repo = \"stranger/r\""; git push -q origin "HEAD:refs/pull/$n/head"
refuses "needs an independent review" sh tools/ship-pr.sh "$n" --owner-ok "$(git rev-parse HEAD)"
branch release; rev() { # verdict, commit, more
  printf '## Independent review\nVerdict: %s\nCommit: %s\n%s\n' "$1" "$2" "${3:-}" > "$t/review.md"; sh tools/review-release.sh post "$t/review.md"; }
at() { sh tools/review-release.sh show | sed -n 's/^Commit: //p'; }
refuses "without a review since the start" sh tools/release.sh --draft
found() { sh tools/review-release.sh show | grep -q '^  Review 701:' || bad "findings before a release are lost $1"; }
rev 'blocking findings' "$(at)" > /dev/null; refuses "has blocking findings" sh tools/release.sh --draft
n=$(now '.issues | keys[0]'); fake ".issues[\"$n\"].state = \"closed\""; found "with the issue closed"
fake '.issues["99"] = {title: "Review of everything since the start", body: "", labels: [], state: "open", comments: [], by: "NONE"}'
found "behind an outsider's issue"
fake 'del(.issues["99"])'
# Two reviewers at the same time may each make an issue. Both then use the older one, so that no findings get lost.
fake ".issues[\"98\"] = (.issues[\"$n\"] | .comments = [])"; [ "$(. tools/lib.sh; release_issue '')" = "$n" ] || bad "the newer of two release issues hides the older"; fake 'del(.issues["98"])'
issue=$(now '.issues | keys[0]')
fake ".issues[\"$issue\"].comments += [\"## Independent review\nVerdict: no blocking findings\nCommit: $(at)\"]"; refuses "nobody settled" sh tools/release.sh
old=$(at); new six.txt "fix: six"; ship "$n"; refuses "is not of" sh tools/release.sh
refuses "review what is new" rev 'no blocking findings' "$old"
rev 'no blocking findings' "$(at)" "$(sh tools/review-release.sh show | sed -n 's/^  Review \([0-9]*\):$/Settled: review \1, the greeting, fixed/p')" > /dev/null
sh tools/release.sh > "$t/log" || { cat "$t/log"; bad "a reviewed yolo version was not released"; }
new seven.txt "feat: seven"; ship "$n"; git fetch -q origin; git switch -q --detach origin/main
refuses "without a review since v0.1.0" sh tools/release.sh
# What went in without a review needs one also after switching back.
sed -i.bak 's/^mode=yolo/mode=light/' tools/lib.sh; rm tools/lib.sh.bak; save "chore: light"; FAKE_SERVER=1 git push -q origin HEAD:main
refuses "without a review since v0.1.0" sh tools/release.sh
rev 'no blocking findings' "$(at)" > /dev/null; [ "$(now '[.issues[] | select(.state == "open")] | length')" = 1 ] || bad "the reviews of an earlier release stay open"
sh tools/release.sh > "$t/log" || { cat "$t/log"; bad "a reviewed version was not released"; }
# Leaving the tools to the review doesn't cover a switch, and a project can go back to the full way without an issue.
sed -i.bak 's/^tool_changes=owner/tool_changes=review/' tools/lib.sh; rm tools/lib.sh.bak; save "chore: leave tools"; FAKE_SERVER=1 git push -q origin HEAD:main
new tools/other.sh "chore: another tool"; clean; ship "$n"
for m in yolo full; do
  branch "go-$m"; sed -i.bak "s/^mode=[a-z]*/mode=$m/" tools/lib.sh; rm tools/lib.sh.bak; save "chore: $m"; n=$(sh tools/open-pr.sh - "chore: $m" "$t/spec.md" | sed 's/.*\///'); clean
  refuses "the owner decides" sh tools/ship-pr.sh "$n"
done
branch chore/note; echo '# a note' >> tools/lib.sh; save "chore: a note"; note=$(sh tools/open-pr.sh - "chore: a note" "$t/spec.md" | sed 's/.*\///')
git switch -q go-full; ship "$n" --owner-ok "$(git rev-parse HEAD)"; git switch -q chore/note; n=$note; gh api -X PATCH "repos/{owner}/{repo}/pulls/$n" -f body="Closes #1" > /dev/null; refuses "needs an independent review" sh tools/ship-pr.sh "$n"; new nine.txt "feat: nine" > "$t/log" 2>&1 || true
refuses "name the issue" sh tools/open-pr.sh - "feat: nine" "$t/spec.md"
git switch -q --detach origin/main; sed -i.bak 's/^mode=full/mode=light/' tools/lib.sh; rm tools/lib.sh.bak; save "chore: light"; FAKE_SERVER=1 git push -q origin HEAD:main
# With merge commits, a branch from before yolo can't hide that main was in it.
(
cd "$t"; git init -q side; cd side; mkdir tools; echo mode=light > tools/lib.sh; save one; git switch -qc old; echo 1 > x; save x; git switch -q main
echo mode=yolo > tools/lib.sh; save two; echo code > y; save y; git switch -q old; git merge -q -s ours --no-edit main; git switch -q main; git merge -q --no-ff --no-edit old
. "$FAKE_GH/work/tools/lib.sh"; unreviewed '' HEAD || bad "a merge commit hides code without a review"
)
new eight.txt "feat: eight"; refuses "needs an independent review" sh tools/ship-pr.sh "$n"; clean; ship "$n"
sh tools/release.sh > "$t/log" || { cat "$t/log"; bad "light needs no second review before a release"; }
ok "light needs a review for each change, and yolo one before each release"
) > "$t/four.out" 2>&1 & four=$!

# A shallow copy stops instead of guessing, and works once it has the history.
repo deep; echo 1 > a; save "feat: a"; git switch -qc feat/x; echo x > x; save "feat: x"; git switch -q main; echo 2 > b; save "feat: b"
git switch -qc newer feat/x; git merge -q --no-edit main; git switch -q main
git update-ref refs/remotes/origin/main main; mkdir tools; cp "$t/apply/tools/lib.sh" tools/; seen=$(git rev-parse feat/x); head=$(git rev-parse newer)
git clone -q --depth 1 "file://$t/deep" "$t/thin"; cd "$t/thin"; git fetch -q --depth 1 origin +refs/heads/newer:refs/ship/1
mkdir tools; cp "$t/apply/tools/lib.sh" "$t/apply/tools/affected-tests.sh" "$t/apply/tools/affected-tests.map" tools/
refuses "share no history" sh -c ". tools/lib.sh; covers $seen $head"
refuses "share no history" sh tools/affected-tests.sh refs/ship/1
(. tools/lib.sh; whole; covers "$seen" "$head") || bad "a copy that got its history does not recognise a reviewed change"
[ "$(sh tools/affected-tests.sh refs/ship/1)" = smoke ] || bad "the slow tests of a change are not found"
ok "a shallow copy stops, and compares rightly once it has its history"

wait $two || { cat "$t/two.out"; exit 1; }; cat "$t/two.out"
wait $three || { cat "$t/three.out"; exit 1; }; cat "$t/three.out"
wait $four || { cat "$t/four.out"; exit 1; }; cat "$t/four.out"
wait $five || { cat "$t/five.out"; exit 1; }; cat "$t/five.out"
