# Plan: a child Thicket runs under an account of its own

Planner's answer to briefs/2027-01-01-child-accounts.md (branch edit/2027-01-01-child-accounts, brief 809fc86). D-017; tots D-051.

## Context

A parent raises every child Thicket under its own account, so on one host each can read the configuration, data and keys of every other. The keeper wants four child Thickets on tots' box under accounts of their own; twm cannot do that yet. This gives the mechanism: one new key, `:account`, in a child's `:subthicket` block.

Done = such a child runs under its account with all its peers and cannot read its parent's or siblings' files; its parent raises, reaches, stops and ends it as any other; a child without `:account` is handled as today, on Windows too; tests show all of it.

## Findings from the sources

- The places the brief names are as it says. A signal is sent in **three** places, not two: `^peer/insist`, `subthicket/terminate`, and the kill after an invalid frame in `^peer/run`. All three must follow the child.
- **`PATH` is a hole if left as it is.** `subthicket/spawn` puts the child's `:environment` `bin` first in `PATH` before anything runs. With an account, the child owns that folder, so it could plant a `doas` or `chmod` there that its parent would run as itself. The child's `PATH` must be set only after the change of account.
- **The key may not go on a command line**, which every account can read (`ps`). It stays in the environment, which only the process's own account and root can read.
- `^rpc` without a space opens its socket with gp's default, 0600. gp's `server/start` already takes 0660, so gp needs no change.
- **For tots' brief:** `peer/spit-conf` writes `conf.<peer>.jdn`, with the thicket's key, under the process's umask. What a child cannot read therefore also depends on the parent's folders and umask, which are the host's.

## Answers to "To find out"

1. **What the host must allow.** One function, `subthicket/command`, takes the `:subthicket` block and returns the command run as the account. twm runs it, and tots can print it. Everything that is not secret (`CONF`, `JANET_PATH`, `TWM_SUPERVISED`, the addition to `PATH`) is in that fixed command, so the host lets **one** variable through, `TWM_PARENT`, and need not name `PATH`. Besides the command, it must allow `kill`, whose pid changes each time.
2. **Windows.** `:account` is refused when the child is raised, saying why.
3. **Tests.** `["env"]` for most, and a real change of account with `doas -n` where the host allows it. The brief proposed `sudo`; the keeper chose `doas` alone (1 January 2027).
4. **The words must end by becoming the command**, as Alpine's `doas` does, so the pid the parent holds is the child's. Under words that stay in front of it, as `sudo` does, a signal would not reach the child. twm gets no search for the real pid; the docstring says what the words must do.
5. **The word.** "Account" is provisional; the docstring says so.

## The change

**`twm/demiurge.janet`**

- `peer/subthicket`: the docstring describes `:account`.
- New `subthicket/account [sub]`: the words, or nil. Asserts a non-empty list of non-empty strings (an empty one would silently change nothing) and refuses Windows.
- New `subthicket/command [sub]`: `/bin/sh -c <script> sh …`. As the account, the script enters the checkout, opens the log, puts the environment's `bin` in front of `PATH`, and `exec`s `env CONF=… JANET_PATH=… TWM_SUPERVISED=1 janet demiurge.janet`. The script is one fixed line; paths are arguments. The log's path is made absolute by the parent.
- `subthicket/spawn`: with an account, it writes no relation file and opens no log. `TWM_PARENT` carries the relation itself, with `:socket-mode 8r660`. It runs `/bin/sh -c 'chmod o+r /dev/stdin; exec "$@"' sh <account> <command>`, with `PATH` untouched. A failed `chmod` is said on stderr and does not stop the child. Without an account, the code path is today's.
- New `peer/signal [state peer proc &opt signal]`: `os/proc-kill` as today, or `<account> kill -TERM|-KILL <pid>` with a nonzero exit as a failure. Used in the three places above, so a refused signal is logged by what logs it now.
- `demiurge/serve`: `TWM_PARENT` starting with `{` is the relation; anything else names the file, as today. It is dropped from the environment once read.
- `^subthicket/door`: passes the relation's `:socket-mode` to `^rpc`.

**`twm/app.janet`**

- `^rpc`: one more optional argument, the socket mode, used when no space is given.
- `supervisor/arm`: the docstring says a pipe from another account must first be opened to this one, and who does it.

Not touched: gp, tots, `CANON.md`, `twm/schema.janet` (it does not describe `:subthicket` today).

## Tests: `test/subthicket.janet`

- **`:account-words`, everywhere:** the command for a block with and without `:log` and `:environment`; no key in it; an empty or malformed `:account` refused; on Windows, any `:account` refused.
- **`:account-same`, outside Windows, with `["env"]`:**
  - the child rises, is reached, runs its peer and stops cleanly;
  - there is no relation file, and the peer's environment holds no `TWM_PARENT`;
  - the log is written, and a Unix door is 0660;
  - killing the parent ends the herd; a frozen child is asked by SIGTERM; one that outstays its `:shutdown` is killed.
- **A planted `doas`** in the child's environment `bin` is not run by the parent.
- **`:account-other`, where `doas -n -u nobody` works and lets `TWM_PARENT` through; otherwise it prints that it was skipped:**
  - the thickets stand in a folder under `/tmp`, the child's with its own copy of `twm/`, owned by `nobody`; its door is in a folder whose group is the parent's;
  - child and peer run as `nobody`, and `nobody` cannot read the parent's configuration or data, nor a sibling's;
  - a third account (`daemon`) cannot reach the door;
  - rising, stopping, coming back after dying, leaving with a killed parent, and being ended when hung all work.
- The existing suites stay unchanged and show that a child without `:account` is as before.

## Verification

1. Windows: the whole suite in `dev/` (`janet-pm install`, `janet-pm test`), `test/docs.janet` with it.
2. WSL `alpine`, which the keeper allowed on 1 January 2027: Janet master, spork and gp in a folder of their own, and the suite run as an ordinary user. `doas` is the only thing needed system-wide, and I say so before installing it. There I also try the narrow `doas` lines by hand: this command, `kill`, and `setenv { TWM_PARENT }`.
3. The CI services have no `doas` rule for this, so there `:account-other` is skipped and says so; `:account-same` runs.
4. macOS stays unverified until CI runs. `/dev/stdin` and `chmod` behave differently there, so it is the likeliest place for a surprise.

## Commits

On this branch, never pushed:

1. This plan, alone, as `briefs/2027-01-01-child-accounts.plan.md`.
2. The code, its docstrings and the tests.

Trailers: `Brief: briefs/2027-01-01-child-accounts.md`, `Drafted-by: Claude Opus 5.6 (claude-opus-5-6)`, `Refs: D-017, tots D-051`; no `Co-Authored-By`. Then I report the result and any deviation to the keeper and the analyst.
