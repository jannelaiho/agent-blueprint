# Agent blueprint

How to run a software project where one person sets the direction and AI agents build, test, review and ship. It covers the whole way from an idea to a maintained product, and contains working scripts for GitHub.

Everything is in one file: [agent-blueprint.md](agent-blueprint.md). Tool names assume Claude and GitHub.

## Before you start

The prompts below have your agent fetch the newest blueprint and follow it. The plugin has it follow the copy that you installed. Read [agent-blueprint.md](agent-blueprint.md) first if you want to know exactly what it says. With your logins, the agent then:

- asks you a few setup questions in a new project, such as whether the repository is public or private, and creates it once you have confirmed the summary
- opens issues and pull requests, posts reviews and merges its own work. Another agent reviews code first. Changes to most documents go in without a review
- protects the main branch and switches on GitHub's blocking of secrets. In a private repository GitHub may offer neither, and the summary says so

It asks you before anything that costs money, reaches other people or can't be undone, and before each release until you choose automatic ones. Those are written rules, and an agent can still get one wrong, so give it only the access it needs. You need git 2.38 or newer and GitHub's `gh`, logged in.

## Install it as a plugin

In Claude Code, run this in a session:

```text
/plugin install agent-blueprint --marketplace jannelaiho/agent-blueprint
```

Before version 2.1.275 it takes two commands: `/plugin marketplace add jannelaiho/agent-blueprint`, then `/plugin install agent-blueprint@jannelaiho`.

Then run it in the folder of your project:

```text
/agent-blueprint:blueprint <what you want to build>
```

It starts a new project. In a project that has already started, leave the text out: it then brings that project in, or updates it if it already uses version 2 or later of the blueprint.

In Codex, Cursor and other agents, `npx skills add -g jannelaiho/agent-blueprint` installs the same skill for all your projects, under the name `blueprint`. Keep the `-g`: without it, the skill's files land in the project you are in.

The skill holds its own copy of the blueprint. For a newer one, run `claude plugin update agent-blueprint@jannelaiho`, or `npx skills update -g blueprint`. You can also use the prompts below, with nothing to install. They always fetch the newest one.

## Start a new project

Paste this to your agent and say what you want to build:

```text
I want to build: <one or two sentences>.

Run "git clone --depth 1 https://github.com/jannelaiho/agent-blueprint" in a temporary folder, read
agent-blueprint.md there in full, and follow the prompt in its part 3.2 as if I had written it here.
Start with its setup wizard, and create nothing on GitHub before I have confirmed the summary.
Ask me every question as a choice I can pick, with room for my own answer, and notify me at once
when you need me.
```

The agent starts with a short setup wizard: at most three questions, such as whether the repository is public or private, and a summary to confirm. It works out the rest itself. Nothing is created on GitHub before that.

You can also press **Use this template** on GitHub first. Then paste the same prompt with a link to your new repository. The agent runs `sh apply.sh here`, which puts the scripts in place and removes the files that belong only to this one.

## Bring in a project that has already started

```text
Run "git clone --depth 1 https://github.com/jannelaiho/agent-blueprint" in a temporary folder, read
agent-blueprint.md there in full, and follow the prompt in its part 3.3 as if I had written it here.
Ask me every question as a choice I can pick, with room for my own answer, and notify me at once
when you need me.
```

## Update a project that already uses version 2 or later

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
