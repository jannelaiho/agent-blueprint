# Agent blueprint

How to run a software project where one person sets the direction and AI agents build, test, review and ship. This plugin is the short way in to the [agent blueprint](https://github.com/jannelaiho/agent-blueprint).

It has one skill, `blueprint`. It looks at the folder you are in and then does one of three things:

- starts a new project, when you say what you want to build
- brings in a project that has already started
- updates a project that already uses version 2 or later of the blueprint

Install it in Claude Code:

```text
/plugin install agent-blueprint --marketplace jannelaiho/agent-blueprint
```

Then run `/agent-blueprint:blueprint` and say what you want.

Or install it in Codex, from a terminal:

```text
codex plugin marketplace add jannelaiho/agent-blueprint
codex plugin add agent-blueprint@jannelaiho
```

Then start `codex` and write `$agent-blueprint:blueprint` and what you want.

## What it runs and fetches

The plugin holds the whole blueprint, `agent-blueprint.md`, and its script `apply.sh`. The agent reads and follows that copy, and the plugin fetches no instructions from elsewhere. The copy saved in your project, `docs/blueprint.md`, does name this repository as the place for a later update without the plugin. `apply.sh` copies rules, scripts and CI workflows into your project, and commits nothing. While following the blueprint, the agent creates or uses a GitHub repository, issues and pull requests in your account. In the first setup it also changes that repository's settings and protects its `main` branch, without asking first. For a new project it first asks its setup questions, such as whether the repository is public or private, and creates nothing on GitHub before you confirm.

You get a newer blueprint when you update the plugin: `claude plugin update agent-blueprint@jannelaiho`, or in Codex `codex plugin marketplace upgrade jannelaiho`.

It needs git 2.38 or newer, and for the work on GitHub the `gh` command, logged in. The plugin sends nothing anywhere else.

MIT licence.
