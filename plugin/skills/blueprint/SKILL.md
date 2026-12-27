---
name: blueprint
description: Start a new software project with the agent blueprint, bring in one that has already started, or update one that uses it. Use only when the user asks for the agent blueprint.
---

This folder holds the agent blueprint: `agent-blueprint.md`, and `apply.sh`, which copies its files into a project. Follow
these copies. Wherever the blueprint tells you to clone its repository or to use the clone, use this folder instead.

1. Find out which part of `agent-blueprint.md` applies. Look at the working folder and at what the user wrote, and
   take the first of these that fits:
   - A new project, and nothing of its own in the folder: part 3.2. What the user wrote says what they want to build. If
     they didn't say, ask that first.
   - A repository just made from the blueprint's own template, which still has `apply.sh` and `agent-blueprint.md` in its
     top folder: part 3.2, with that repository's own files.
   - A project with `docs/blueprint.md` where the goal in `docs/project.md` is still a `<placeholder>`: the setup was never
     finished. Go on with the prompt of part 3.2 from the first step that isn't done, or of 3.3 if the project
     had already started when it got the blueprint.
   - A project whose `docs/blueprint.md` is version 2 or later: part 3.9.
   - Any other project that has already started: part 3.3.

   If what the user wrote and what you see don't fit together, ask which project they mean.
2. For part 3.2, read parts 1, 2, 3.2, 3.4 and 3.10 of `agent-blueprint.md` first, and after the summary is confirmed the parts
   that 3.10 lists for the chosen way of working. For part 3.3, read that part first, and then the parts that its prompt
   names. Never read part 8 through: it is the longest part and holds the scripts, which `apply.sh` copies. Then follow
   the prompt in that part as if the user had written it here. If you are Codex, read part 4.15 too, before anything else. For part 3.2, start
   with its setup wizard, and create nothing on GitHub before they have confirmed the summary. For part 3.9, follow that part.
3. Run `apply.sh` from the top folder of the project, by its full path in this folder. Only in a repository just made from
   the template, run `sh apply.sh here` there instead. Add `light` or `yolo` if the summary says so (part 3.10). To switch a
   project that uses the blueprint from one way of working to another, follow the end of part 3.10.
4. This copy may not be the newest. Tell the user which version it has (the third line of `agent-blueprint.md`), and how to
   get a newer one: `claude plugin update agent-blueprint@jannelaiho` in Claude Code. In Codex it is `codex plugin marketplace upgrade
   jannelaiho`. If it was installed with `npx skills`, it is `npx skills update -g blueprint`. Then a new session. This is information, so don't wait for an answer.
5. For part 3.9, compare the versions before you file an issue:
   - This copy is newer: go on.
   - Both are the same: there is nothing to take in. Run `sh tools/doctor.sh` in the project, which only reads, and offer to
     mend what it finds missing. If both that script and `tools/lib.sh` are missing, and `docs/blueprint-skip` doesn't name
     them, the files were never copied: follow part 3.3 instead. If only one of the two is missing, say which. Otherwise say what step 4 says, not that the
     project is up to date, and stop.
   - This copy is older than the project's: stop, and say what step 4 says.

Ask the user every question as a choice they can pick, with your recommendation and room for their own answer, and
notify them at once when you need them.
