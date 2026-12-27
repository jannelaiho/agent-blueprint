# Contributing

Issues are welcome: a fault you met, a step that an agent misread, or something missing. Say which version you used and
which agent.

For a change, open an issue first unless it is small. A pull request may be declined, also a good one, because the
blueprint is meant to stay short and to fit any project.

- One change for each pull request, with a title such as `fix: say what changed`.
- Edit the scripts inside `agent-blueprint.md`. There is no second copy.
- Raise the version at the top, with a line on what is new, when you change `agent-blueprint.md` or `apply.sh`.
- Run `sh tests/run.sh`. It needs git 2.38 or newer, jq, and Python with PyYAML.
- Keep names, addresses, private notes and links to agent sessions out of code, commits and descriptions.

The checks on a pull request from outside start after an approval. A separate reviewer then reads the change.
[CLAUDE.md](../CLAUDE.md) has the full rules, for people and agents alike.

Your contribution is published under the [MIT licence](../LICENSE).
