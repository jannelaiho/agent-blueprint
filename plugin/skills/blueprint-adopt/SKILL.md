---
name: blueprint-adopt
description: Bring a software project that has already started in line with the agent blueprint. Use only when the user asks to take the agent blueprint into an existing project.
---

The user wants to bring this project in line with the agent blueprint. If you don't know which project they mean, ask
that first.

1. Run `git clone --depth 1 https://github.com/jannelaiho/agent-blueprint` in a new temporary folder, not in the project.
   Keep the clone: later steps run its `apply.sh`.
2. If the project has a `docs/blueprint.md` of version 2 or later, it already uses the blueprint: follow part 3.9 of
   `agent-blueprint.md` in the clone instead, and tell the user.
3. Otherwise read `agent-blueprint.md` there in full, in parts if it doesn't fit in one read, and not a summary of it.
   Then follow the prompt in its part 3.3 as if the user had written it here. You already have the clone it asks for.

Ask the user every question as a choice they can pick, with your recommendation and room for their own answer, and
notify them at once when you need them.
