---
name: blueprint-update
description: Update a project that already uses the agent blueprint to its newest version. Use only when the user asks to update the agent blueprint in a project.
---

The user wants this project to take in the newest agent blueprint. The project's own changes to the scripts and rules stay.

1. Look at the version at the top of `docs/blueprint.md` in the project. If the file is missing or its version is before 2,
   this is not an update: say so, and follow part 3.3 of the blueprint below instead of part 3.9.
2. Run `git clone --depth 1 https://github.com/jannelaiho/agent-blueprint` in a new temporary folder, not in the project.
   Keep the clone: later steps run its `apply.sh`.
3. Follow part 3.9 of `agent-blueprint.md` in the clone.

Ask the user every question as a choice they can pick, with your recommendation and room for their own answer, and
notify them at once when you need them.
