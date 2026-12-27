---
name: blueprint-start
description: Start a new software project with the agent blueprint. Use only when the user asks to start a project with the agent blueprint.
---

The user wants to start a new project with the agent blueprint. What they wrote with this command says what they want to
build. If they wrote nothing, ask that first.

1. Run `git clone --depth 1 https://github.com/jannelaiho/agent-blueprint` in a new temporary folder, not in the project.
2. Read `agent-blueprint.md` there in full, not a summary of it.
3. Follow the prompt in its part 3.2 as if the user had written it here.

Ask the user every question as a choice they can pick, with your recommendation and room for their own answer, and
notify them at once when you need them.
