# Security

Found a fault that could harm someone who uses the blueprint? Report it privately: open the
[Security tab](https://github.com/jannelaiho/agent-blueprint/security) of this repository and press **Report a
vulnerability**. Please don't open a public issue for it.

These count, for example:

- a way past the merge gate (`tools/ship-pr.sh`) for somebody who can't write to the repository
- a script or workflow that could leak a secret or run a stranger's code where there are logins
- a text in the blueprint that would lead an agent to do harm

Only the newest version gets fixes. Projects take them in with part 3.9 of [agent-blueprint.md](../agent-blueprint.md).
One person looks after this in their free time, so an answer can take a while.

What the protection can't do is written in part 3.6: it stops mistakes, not somebody who has the owner's login.
