# Agent blueprint

**Say what you want to build. AI agents build it, check each other's work and get it ready to release. You make the decisions.**

<p>
<picture>
  <source media="(max-width: 600px), (min-width: 768px) and (max-width: 960px)" srcset=".github/how-it-works-narrow.png 2x">
  <img src=".github/how-it-works.png" alt="How it works: you say what you want, agents build and test it, another agent reviews the code and sends it back if it finds a fault, a script merges the change only if the review and all checks pass, and you approve the release.">
</picture>
</p>

You answer up to three questions, look over a summary and press Start. Agents then plan the work, write the code and test it, have another agent review it, and come to you with the decisions that are yours.

![From one sentence to a working page: agents build and test it, another agent stops the first version, and the fixed one is merged. Beside it, the finished page that splits a restaurant bill.](.github/example.png)

*From a test run on GitHub.*

It is free and open source, and made for Claude Code and GitHub. It is also set up for [Codex](#use-it-in-codex), where it has been tried less.

## Is it for you?

**Use it** when you have an idea that you want to keep using and improving, and you would rather make decisions than review code. You don't need to have run a software project before.

**Skip it** for throwaway scripts. Even a small change gets a pull request (a proposed change on GitHub) and automatic checks. That takes longer, and uses more of your Claude plan, than asking Claude Code directly.

**Three ways of working.** The summary at the start suggests light or full, and you can change it, also later:

- **Full**, for many users or several agents at once. Every change has a written task, a review and a run of slow tests.
- **Light**, for a small project that you keep using. No written tasks and no separate slow tests, but another agent still reviews code before it goes in.
- **YOLO**, for trying an idea fast. Code goes in when the automatic checks pass, and is reviewed all at once before each release. If you never release, nobody reviews it. You are still asked about costs, releases and what can't be undone.

**What it adds to plain Claude Code:**

- **A second pair of eyes.** An agent that didn't write the code reviews it, and tries to find what is wrong.
- **A script that says no.** Changes go into the project through a script that refuses code until the checks have passed, and, except in YOLO, until the review has too. It catches mistakes. It can't stop an agent that sets out to go around it.
- **Your say on what matters.** The rules tell the agents to ask you before anything that costs money, reaches other people or can't be undone.
- **Notes for the next session.** The goal, the decisions and the rules are kept in the project, so a new agent can carry on where the last one stopped.

## Get started

You need [Claude Code](https://code.claude.com/docs/en/quickstart), a GitHub account, git 2.38 or newer, and GitHub's `gh` command, logged in. [Never used GitHub?](#never-used-github) The steps are below.

The agents work with your GitHub login. They merge their own changes: code after another agent's review (in YOLO without one), most documents without one. Read [what they do with your logins](#what-the-agents-do-with-your-logins) first.

1. Open a terminal in an empty folder, run `claude`, and install the plugin:

   ```text
   /plugin install agent-blueprint --marketplace jannelaiho/agent-blueprint
   ```

2. Say what you want to build:

   ```text
   /agent-blueprint:blueprint A web page that splits a restaurant bill between friends
   ```

3. Answer the questions, and press Start when the summary looks right. Nothing is created on GitHub before that.

**Already have a project?** Run `/agent-blueprint:blueprint` in its folder and leave the text out. It brings the project in, or updates it if it already uses version 2 or later of the blueprint.

## Never used GitHub?

GitHub keeps your project's files and their history, and the agents do their work there. You need an account and two small tools.

1. **Create a free account** at <https://github.com/signup>.
2. **Install git and `gh`.** On a Mac, open Terminal. On Windows, open PowerShell. Then run:

   | Mac, with [Homebrew](https://brew.sh) | Windows |
   | --- | --- |
   | `brew install git gh` | `winget install Git.Git GitHub.cli` |

3. **Log in.** Open a new window and run `gh auth login`. Choose GitHub.com, HTTPS and a web browser, and answer yes when it asks about Git.
4. **Check that it worked.** `git --version` shows 2.38 or newer, and `gh auth status` shows your user name.

If a step fails, paste the message to Claude Code and ask what to do. The blueprint itself has not been tried on Windows yet.

## What the agents do with your logins

The prompts below have your agent fetch the newest blueprint and follow it. The plugin has it follow the copy that you installed. Read [agent-blueprint.md](agent-blueprint.md) first if you want to know exactly what it says. With your logins, the agent then:

- asks you a few setup questions in a new project, such as whether the repository is public or private, and creates it once you have confirmed the summary
- opens issues and pull requests, posts reviews and merges its own work. Another agent reviews code first, except in YOLO. Changes to most documents go in without a review
- protects the main branch and switches on GitHub's blocking of secrets. In a private repository GitHub may offer neither, and the summary says so

It asks you before anything that costs money, reaches other people or can't be undone, and before each release. Once the first release works, it asks whether later ones should go out by themselves. Those are written rules, and an agent can still get one wrong, so give it only the access it needs.

## Use it in Codex

1. Install the plugin from a terminal:

   ```text
   codex plugin marketplace add jannelaiho/agent-blueprint
   codex plugin add agent-blueprint@jannelaiho
   ```

2. Run `codex` in an empty folder, or in your project's folder, and say what you want:

   ```text
   $agent-blueprint:blueprint A web page that splits a restaurant bill between friends
   ```

3. Once the agent has set up the files, it asks you to start a new session in that folder, trust the folder and approve one hook. Until you do, Codex skips the project's rules, its reviewer and the protection of secret files.

Codex works in a sandbox, so it asks you, or its automatic reviewer, before commits and anything on GitHub. The parts have been tried in Codex, but no whole project has been built with it yet. If something goes wrong, [open an issue](https://github.com/jannelaiho/agent-blueprint/issues).

## Other ways to install it

- **Claude Code before version 2.1.275** takes two commands: `/plugin marketplace add jannelaiho/agent-blueprint`, then `/plugin install agent-blueprint@jannelaiho`.
- **Codex:** see [Use it in Codex](#use-it-in-codex).
- **Cursor and other agents:** `npx skills add -g jannelaiho/agent-blueprint` installs the same skill for all your projects, under the name `blueprint`. Keep the `-g`: without it, the skill's files land in the project you are in.
- **Nothing to install:** paste one of the prompts below. They always fetch the newest blueprint.

**You get the newest version, not the last release.** The prompts and the plugin both read the `main` branch, where every change has been reviewed and checked before it went in. A [release](https://github.com/jannelaiho/agent-blueprint/releases) is a note on what has changed since the one before.

The skill holds its own copy of the blueprint. For a newer one, run `claude plugin update agent-blueprint@jannelaiho`. In Codex, run `codex plugin marketplace upgrade jannelaiho`. With `npx skills`, run `npx skills update -g blueprint`.

## Start a new project with a prompt

Paste this to your agent and say what you want to build:

```text
I want to build: <one or two sentences>.

Run "git clone --depth 1 https://github.com/jannelaiho/agent-blueprint" in a temporary folder, read
parts 1, 2, 3.2, 3.4 and 3.10 of agent-blueprint.md there, and follow the prompt in its part 3.2 as if I
had written it here.
Start with its setup wizard, and create nothing on GitHub before I have confirmed the summary.
Ask me every question as a choice I can pick, with room for my own answer, and notify me at once
when you need me.
```

The agent starts with a short setup wizard: at most three questions, such as whether the repository is public or private, and a summary to confirm. It works out the rest itself. Nothing is created on GitHub before that.

You can also press **Use this template** on GitHub first. Then paste the same prompt with a link to your new repository. The agent runs `sh apply.sh here`, which puts the scripts in place and removes the files that belong only to this one.

## Bring in a project with a prompt

```text
Run "git clone --depth 1 https://github.com/jannelaiho/agent-blueprint" in a temporary folder, read
part 3.3 of agent-blueprint.md there, then the parts that its prompt names, and follow that prompt as
if I had written it here.
Ask me every question as a choice I can pick, with room for my own answer, and notify me at once
when you need me.
```

## Update a project with a prompt

For a project that already uses version 2 or later:

```text
Update this project to the newest agent blueprint: run
"git clone --depth 1 https://github.com/jannelaiho/agent-blueprint" in a temporary folder
and follow part 3.9 of agent-blueprint.md there.
```

The project's own changes to the scripts and rules are kept.

## If you are an agent

Read the file itself, from a clone or the raw file. Web tools often return a summary, and the details matter. Part 3.2 is for a new project, 3.3 for one that began without the blueprint or with a version before 2, and 3.9 for an update.

## Change the blueprint

This is for the authors of this repository. Everybody else finds the way in [CONTRIBUTING.md](.github/CONTRIBUTING.md).

Edit `agent-blueprint.md`. The scripts live inside it, each under a line that names its path, so nothing in them is kept twice by hand. The plugin holds a copy of the whole file, which `CLAUDE.md` says how to renew. Raise the version, run `sh tests/run.sh` (needs git, jq, Python with PyYAML) and open a pull request with the scripts themselves (`sh tests/own.sh`). [CLAUDE.md](CLAUDE.md) has the rules.

Found a security fault? See [SECURITY.md](.github/SECURITY.md).

## Licence

[MIT](LICENSE)
