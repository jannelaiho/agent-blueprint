# Agent blueprint

How to run a software project where one person sets the direction and AI agents build, test, review and ship. This plugin is the short way in to the [agent blueprint](https://github.com/jannelaiho/agent-blueprint).

| Skill | Use it to |
| --- | --- |
| `blueprint-start` | Start a new project. Say what you want to build after the command |
| `blueprint-adopt` | Bring in a project that has already started |
| `blueprint-update` | Update a project that already uses version 2 or later |

Install it in Claude Code:

```text
/plugin install agent-blueprint --marketplace jannelaiho/agent-blueprint
```

## What it runs and fetches

The plugin holds only these three instructions. Each one has the agent clone the newest public blueprint from GitHub into a temporary folder, read it and follow it. The blueprint's `apply.sh` then copies rules, scripts and CI workflows into your project, and commits nothing. While following the blueprint, the agent creates or uses a GitHub repository, issues and pull requests in your account. In the first setup it also changes that repository's settings and protects its `main` branch, without asking first. For a new project it first asks its setup questions, such as whether the repository is public or private, and creates nothing before you confirm.

It needs git, and for the work on GitHub the `gh` command, logged in. The plugin sends nothing anywhere else.

MIT licence.
