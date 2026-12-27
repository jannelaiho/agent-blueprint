---
name: blueprint
description: Start a new software project with the agent blueprint, bring in one that has already started, or update one that uses it. Use only when the user asks for the agent blueprint.
---

This folder holds the agent blueprint: `agent-blueprint.md`, and `apply.sh`, which copies its files into a project. Follow
these copies. Wherever the blueprint tells you to clone its repository or to use the clone, use this folder instead.

1. Find out which part of `agent-blueprint.md` applies. Look at the working folder and at what the user wrote:
   - A new project, and nothing of its own in the folder: part 3.2. What the user wrote says what they want to build. If
     they didn't say, ask that first.
   - A repository just made from the blueprint's own template, which still has `apply.sh` and `agent-blueprint.md` in its
     top folder: part 3.2, with that repository's own files.
   - A project whose `docs/blueprint.md` is version 2 or later: part 3.9.
   - Any other project that has already started: part 3.3.

   If what the user wrote and what you see don't fit together, ask which project they mean.
2. For part 3.2 or 3.3, read `agent-blueprint.md` in full, in parts if it doesn't fit in one read. Then follow the prompt in
   that part as if the user had written it here. For part 3.9, follow that part.
3. Run `apply.sh` from the top folder of the project, by its full path in this folder. Only in a repository just made from
   the template, run `sh apply.sh here` there instead.
4. This copy may not be the newest. Before an update, tell the user which version it has (the third line of
   `agent-blueprint.md`), and that a newer one comes with `claude plugin update agent-blueprint@jannelaiho` or
   `npx skills update -g blueprint`. Do the same when `apply.sh` says "Already at version", instead of calling the project
   up to date. If it says that this copy is older than the project's, stop there.

Ask the user every question as a choice they can pick, with your recommendation and room for their own answer, and
notify them at once when you need them.
