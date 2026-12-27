---
name: blueprint-start
description: Start a new software project with the agent blueprint. Use only when the user asks to start a project with the agent blueprint.
---

The user wants to start a new project with the agent blueprint. What they wrote with this command says what they want to
build. If they wrote nothing, ask that first.

1. Run `git clone --depth 1 https://github.com/jannelaiho/agent-blueprint` in a new temporary folder, not in the project.
   Keep the clone: later steps run its `apply.sh`.
2. Read `agent-blueprint.md` there in full, in parts if it doesn't fit in one read, and not a summary of it.
3. Follow the prompt in its part 3.2 as if the user had written it here, with what they want to build in its first line.
   Start with its setup wizard, and create nothing on GitHub before they have confirmed the summary.
   You already have the clone it asks for. If the working folder already holds a project of its own, ask whether they
   mean that one. If so, follow part 3.9 when its `docs/blueprint.md` is version 2 or later, otherwise part 3.3.

Ask the user every question as a choice they can pick, with your recommendation and room for their own answer, and
notify them at once when you need them.
