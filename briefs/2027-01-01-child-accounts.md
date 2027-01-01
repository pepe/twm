# Brief: A child Thicket runs under an account of its own

## Telos

A parent raises every child Thicket under its own account. So on one host each of them can read the configuration, the data and the keys of every other, its parent's included, and only good behaviour keeps them apart. "Sharing a machine does not merge worlds", the Canon says; the host should hold to it too.
The keeper decided on 1 January 2027 that four child Thickets on tots' box, one of them a child of another, each get an account of their own. twm cannot do that yet: a child put under another account cannot read what its parent tells it, cannot be reached, and cannot be ended.
Judge "done" by this:
- a child whose block names an account runs under it, with all its peers, and can read nothing of its parent's or its siblings';
- its parent raises it, reaches it, stops it and ends it as any other child;
- a child that names no account is raised, reached and stopped exactly as today, on Windows too;
- tests show all of it.

## What to read first

1. `AGENTS.md`, `TELOS.md` and `ledger.md` here, and through them tots' rules at `governance-4`, D-051 above all. `CANON.md`: "Locality", "Nested Thickets", and "Security as Field Protection" on key custody.
2. `twm/demiurge.janet`: `subthicket/spawn`, `subthicket/variable`, `demiurge/serve` and `^subthicket/door`; `subthicket/terminate`, `^peer/insist`, and the `os/proc-kill` in `^peer/run`.
3. `twm/app.janet`: `supervisor/arm` and its docstring; `^rpc`, which opens every socket at 0600.
4. `test/subthicket.janet`, which raises a real parent, child and peer.
5. Read, not changed: tots' `expand.janet`, `subthicket`, which writes a child's block, and `edge.janet`, where tots already writes a command with `doas` in front.

## What is decided

- In tots, by the keeper, on 1 January 2027: the four accounts. The entry in tots' ledger is still to be written; here it is grounds (tots D-034).
- twm goes first and gives the mechanism (tots D-051). Which child runs as whom, and what the host allows, is tots' to say, on a brief of its own written against what is merged here.

The shape below is proposed as D-017, `proposed` in `ledger.md`, for the keeper to accept or correct in review of this brief.

## The shape

The child's `:subthicket` block gets one key, `:account`: the words that run a command as that account, such as `["doas" "-u" "<name>"]`. twm runs the command it runs today with those words in front. Every other key of the block keeps its meaning.
Trying it showed what else has to follow the child to its account:

1. **The folder.** The parent cannot enter the child's checkout, so the account is changed before the `cd`, not after. The child's imports are then read from its own folder, never from its caller's.
2. **The log.** It is opened after the change too, by the child's account.
3. **What the parent tells the child:** its name, its door and its key. Today that is a file only the parent can read. *A proposal:* the variable that names the file carries the relation itself, and the child drops it from its environment once read, so no peer inherits the key and no file holds it.
4. **The pipe.** The child watches its parent by its stdin, a pipe of the parent's account that it cannot open again. It then stays after `:stop`, for the reason `supervisor/arm` gives. *A proposal:* the parent lets it be opened again first, `chmod o+r /dev/stdin`. A third account still cannot reach it.
5. **The door.** 0660 for such a child instead of 0600. The folder it stands in says who gets in.
6. **The signals.** `:stop` at the door comes first, as today. SIGTERM where that cannot be made, and SIGKILL when the budget is over, are refused across accounts, and the parent then waits for good. They are sent as the child's account.

Tried on 1 January 2027 on `fee12d7`, in a container and not on any box, with Alpine's `doas` and a throwaway patch of about sixty lines. The child rose, was reached and stopped, came back after dying, left when its parent was killed, and was ended when it hung. A grandchild under a third account did the same. `test/subthicket.janet` passed unchanged.

## To find out before the plan

- **What the host must allow.** It worked with one line that lets the parent act as its child, and with narrow lines that allow only this command and a `kill`. A narrow line has to match the command word for word. *A proposal:* one function gives the command, twm runs it, and tots can print it for the host's rules. `doas` sets its own `PATH`, so the host's line must name it.
- **Windows.** There is no such change of account there. *A proposal:* `:account` is refused, saying so.
- **Tests.** *A proposal:* most of it is tested with words that change nothing, such as `["env"]`. One suite changes the account with `sudo -n` where that is allowed, as on both CI services, and says so where it is not. `sudo` stays between parent and child as a process of root's, which the child's account cannot signal.
- **The word.** "Account" is not the Canon's. Name it as provisional.

## Out of scope

- A Steward or any other peer under an account of its own: it stands on the same Mycelium and reads a configuration its Demiurge writes. A later brief.
- The Binder, or any other concept of how a world is born. The keeper keeps that open.
- The accounts themselves, their folders, groups and rules: tots'.

## The steps

1. Plan from the sources above, with the tests for each line of "done". Show the plan to the keeper before writing code.
2. Carry it out on `edit/2027-01-01-child-accounts`: the code, its docstrings and the tests. The whole suite passes, `test/docs.janet` with it, on Windows too.
3. Report the result and any deviation. The analyst checks it against the Telos; the keeper merges, and decides about a release.
4. Then the analyst writes tots' brief: who runs as whom, what the host allows, where the doors stand, and the order in which the Thickets move.

## Rules

- Change only twm's code, docs and tests. Not gp, not tots, not `CANON.md`.
- As small as it can be: no new key but `:account`.
- This repository is public: no host of the box, no secret, no one's data, in the brief, the code, the tests or the commits.
- No release or tag; no push unless the keeper asks.
- Commits carry `Brief: briefs/2027-01-01-child-accounts.md`, `Drafted-by:` with the model and version, and `Refs: D-017, tots D-051`.
