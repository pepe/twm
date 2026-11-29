# Brief: A door answers once its place does

## Telos

When an Avatar opens a door to a place that is not running, the place's guardian still holds it, and `door/admit` hands it over and answers the token in the same breath: the guardian lets go of the place's addresses, the Demiurge is asked to raise the symbiont, and the token goes back to Locker at once.
Locker's `/open` page posts the token to the place's `/_door/open` as soon as it has it, and the post reaches nginx about 0.1 s before the place's socket exists again: the window shows nginx's 502 (`connect() … No such file`; seen 2026-11-29 08:47:15 UTC, pepe → metabolon's dashboard; tots `HANDOVER.md`, "Open"). A second click, or a place already running, opens signed in.
The handover came into `door/admit` with the embedding (`e4b3a70`), when the Avatar's page fetched the place itself and no window stood at the place's address. A sign-in hands over too, but tells its browser to wait: its transition carries `handover/wait-script`, which asks the place's `/_ready` until the risen symbiont says it is ready. A door's window is told nothing, and since D-012 the page posting the token, on Locker's origin, cannot read a place's answers across origins, so it cannot wait on `/_ready` itself.
A token is worth handing out only once there is a place to take it.
Judge "done" by that: the first click on a door to a place that is not running opens the place signed in, as a second click does now; `:entry/admit` answers its token only once the place answers on its address, whoever started it; a place that does not come up in time is a refusal that leaves no session behind; all shown by tests.

## What to read first

1. `AGENTS.md`, `TELOS.md` and `ledger.md` here (D-012, and D-014, which this brief proposes), and through them tots' rules at `governance-4`, D-051 above all.
2. `twm/door.janet` whole: `door/admit`, `door/held?`, `door/functions`.
3. `twm/sentry.janet`: `door/ops`, `handover/space`, `handover/after-response`, `handover/transition`, `/content` (what a guardian holding a place does with a live session), `^place/resume`, `StandDown`.
4. `twm/app.janet`: `space/listen`, `space/let-go` (the held entry keeps its `:url`), `^space/resume`, `door/open-route`, `space/handler` (`/_ready`), `produce/wait` (an RPC answer that waits, with its deadline); `twm/handover.janet`, `twm/readiness.janet`; gp's `gp/net/server.janet` `host-port` (a `unix:` address).
5. Locker at `master`, read and not changed: `avatar.janet` `door/call` (10 s for the whole call), `door/admission`, `/open`, `<door/closed/>`.
6. `test/door.janet` (the recording `ops`), `test/socket.janet` (a Unix listener in a test); `README.md`, "Entering from another Thicket".
7. tots `HANDOVER.md` (on the laptop), "Open": the 502 as seen, and the two ways out it names.

## What is decided

- A place entered through a door opens in a window of its own, by `/_door/open` (D-012, locker D-003). This brief keeps that, and the admission's checks, as they are.
- The fix goes in twm first (tots D-051). Locker changes only if it must, on a brief of its own, once this is merged and released.

## What is proposed (D-014)

For the keeper to accept; until he does, D-014 stands as `proposed`.

- `door/admit` answers its token only once the place answers on its HTTP address. A place the guardian holds is handed over first, as now, and then waited for. A place it does not hold (running, or rising for an earlier admit) is waited for all the same; a running place answers at once.
- "Answers" means a connection to the address is accepted: the address the guardian let go of, `(space/held place)` `:http :url`. That is what nginx needs. Whoever then answers `/_door/open`, the risen symbiont or a guardian that took the place back, sets the cookie, and the place's own page waits for its readiness as it already does.
- The wait is short: every 50 ms, for at most 5 s, a constant beside `door/yarlyk-max`, so it ends well inside Locker's 10 s for the whole call.
- A place that does not answer in time is `[:refused :not-risen]`, and the session published for it is ended, as `:entry/end` ends that one token. The log line names the outcome, as now.
- The waiting is the guardian's, given to `door/admit` in `ops` beside `:publish` and `:handover`, so `twm/door.janet` stays testable with recorded ops.

Weighed and set aside:

- Dropping the handover from `door/admit`, so that the guardian hands over when the window arrives with its cookie. Metabolon's, Present Star's, Interstudy's and Locker's sentries all have `:resume`, and a guardian holding a place offers it to any live session (`/content`): "Welcome back … Continue", the second click again, in words meant for a sign-in.
- The window waiting on the place's `/_ready`, the other way `HANDOVER.md` names: the page posting the token is on Locker's origin, and reading `/_ready` from there needs the cross-origin answers D-012 took out.
- nginx retrying: it does not wait for a socket that does not exist yet, and it is tots'.

## To find out before the plan

These are the analyst's proposals for the planner to check against the code and bring back, not decisions already accepted.

- **The order.** The proposal keeps publish, then hand over, then wait: a newborn reads the session as it registers, and one published later reaches it by a push that races the window's first request (as `^place/resume` says of a guardian). Confirm it for a rising symbiont, or say why another order is right.
- **Waiting in the RPC.** Whether `:entry/admit`, run on the door's RPC listener, may wait while the guardian's manager goes on applying what the handover produced (`^aether/spawn`, `^place/leave`), and whether one admit waiting holds up another Avatar's. `produce/wait` already waits inside an RPC answer; say what it shows.
- **A connection or `/_ready`.** The proposal is a connection accepted. Say whether anything the window does after `/_door/open` (the 303 to the place's root, the root page) needs `/_ready` to say `ready` first. If it does, ask `/_ready` instead, without asking a role, so a guardian that took the place back counts too; gp has no HTTP client.
- **The probe itself.** Whether a place logs an accepted connection closed without a request as a failure; if it does, say how the probe avoids it.
- **A place between holders.** The symbiont stood down and the guardian not yet back (`StandDown`, then the Demiurge's `:space/resume`): show that an admit in that moment waits for whichever comes and hands over nothing twice.
- **The guardian's sandbox.** Whether a guardian's `:caps` (`:net` in the dependents' confs) let it connect to its own place's address, a Unix socket included.
- **Names.** `:not-risen`, the `ops` key and the constant are proposals; bring back better ones in the code's words.

## For the keeper

- Accept D-014, or say what to change.
- Locker words a reason it does not know as "The door refused the warrant." (`<door/closed/>`), which is wrong for a place that did not come up. Whether Locker gets a line for `:not-risen` on a brief of its own, after this is merged and released, or lives with it.
- Whether and when a twm release carries this; the box moves to it on a tots brief.

## The steps

1. Plan the change to `twm/door.janet`, `door/ops` in `twm/sentry.janet`, their docstrings, `README.md` step 2, and the tests: a held place is handed over and then waited for, in that order; a place not held is waited for and not handed over; a place that does not answer is refused as `:not-risen`, with its session ended; the guardian's real wait returns once a listener appears on a Unix address after a delay, not before, and gives up at its deadline when none does. Show the plan to the keeper before writing code.
2. Carry it out on `edit/2026-11-29-door-answers-once-its-place-does`. The whole suite passes, `test/docs.janet` with it.
3. Report the result and any deviation; the keeper merges, and decides whether and when a release is made.

## Rules

- Plan first and show the plan to the keeper before writing code.
- Change only `twm/`, `test/` and `README.md`. Not `CANON.md`; not gp; not Locker, Metabolon, Present Star, Interstudy or tots.
- No release or tag; no push unless the keeper asks.
- Commits carry `Brief: briefs/2026-11-29-door-answers-once-its-place-does.md`, `Drafted-by:` with the model and version, and `Refs: D-014, D-012`.
