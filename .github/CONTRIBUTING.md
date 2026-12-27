# Contributing

Issues are welcome: a fault you met, a step that an agent misread, or something missing. Say which version you used and
which agent.

For a change, open an issue first and say what you would do. A pull request may be declined, also a good one, because
the blueprint is meant to stay short and to fit any project.

In your fork:

- Commit under your own name, with an address that you are happy to show.
- One change for each pull request, with a title such as `fix: say what changed`, and `Closes #<issue>` in the text.
- Edit the scripts inside `agent-blueprint.md`. Then run
  `cp agent-blueprint.md apply.sh plugin/skills/blueprint/`, because the plugin holds a copy.
- Run `sh tests/run.sh`. It needs git 2.38 or newer, jq, and Python with PyYAML.
- Keep names, addresses, private notes and links to agent sessions out of the files and the text.
- Leave the version number alone, and don't run `apply.sh here`: that is for new projects made from the template.

[CLAUDE.md](../CLAUDE.md) is for those who work in this repository itself. Its rules on versions, authors, review and merging
are not yours to follow.

The merge script lets in only commits by this repository's own authors. So an accepted change goes in through a pull
request of the owner, which names yours. Yours is then closed with a link to it.

Your contribution is published under the [MIT licence](../LICENSE).
