# Agent blueprint: rules for agents

**Is `origin` another repository than `jannelaiho/agent-blueprint`?** Then this is a new project made from the template,
and the rules below are not for you. Follow part 3.2 of `agent-blueprint.md`. Its step 3 is `sh apply.sh here`, which
replaces this file.

**Do you want to propose a change to the blueprint, but are not one of this repository's authors?** Then the rules below are
not for you either, in a fork or in a clone: follow [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md).

One Markdown file that tells agents how to run a project, with the scripts inside it. This repository is the only
place where it is edited. Projects hold copies as `docs/blueprint.md` and update them with `apply.sh`.

- **Public.** Nothing from the projects it came from: no names, products, private notes, addresses or session links.
  Write learnings so that they fit any project. Check commits, issues and pull requests too.
- **Commits:** `type: what changed`. Use the author of the existing commits. No mention of AI, no co-author lines.
- **Never push to `main`.** One branch and one pull request per change. An agent that didn't write the change reviews
  it. Then squash merge when the `check` job is green.
- **Use the blueprint's own scripts here,** from the top folder: `sh tests/own.sh open-pr 12 "fix: ..." /tmp/fix/body.md`, then
  `review-pr show 13`, `review-pr post 13 /tmp/review/review.md`, `test-pr 13` and `ship-pr 13` in the same way. It writes them to
  `tools/`, which git ignores in your copy. `ship-pr` asks for a review of every change here, also
  of documents, because `main` holds no `tools/lib.sh`.
- **Every change to `agent-blueprint.md` or `apply.sh` raises the version** at the top of `agent-blueprint.md`, with a line on what is new for a project
  that updates.
- **Scripts live only inside `agent-blueprint.md`,** under `<!-- file: PATH stage: N -->`. No line in them may start
  with three backticks.
- **The plugin in `plugin/` holds a copy of `agent-blueprint.md` and `apply.sh`,** and never fetches them, because plugin
  directories refuse that. After every change to either, run `cp agent-blueprint.md apply.sh plugin/skills/blueprint/`, and
  set `version` in `plugin/.claude-plugin/plugin.json` to the blueprint's version with `.0` after it. If only the plugin
  changed, raise that last number, or nobody who installed it gets the change.
- **Rules that must work from the first message** belong in the prompts (3.2 and 3.3), in the box at the top and in the
  prompts of `README.md`. The prompts in 3.2 and 3.3 hold the same rules: change both.
- `tools/doctor.sh` searches a project's `CLAUDE.md` for exact phrases. If you reword one in template 7.2, change both.
- **Test:** `sh tests/run.sh`. After a change to a prompt, let a fresh agent act it out in an empty folder: that finds
  more than reading.
- Ask the owner every question as a choice, with a recommendation and room for their own answer, and notify them at once.
