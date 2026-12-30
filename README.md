# twm — Thicket Web Mind

[![builds.sr.ht status](https://builds.sr.ht/~pepe/twm.svg)](https://builds.sr.ht/~pepe/twm)
[![GitHub Actions](https://github.com/pepe/twm/actions/workflows/test.yml/badge.svg)](https://github.com/pepe/twm/actions/workflows/test.yml)

The environment organism of a Thicket: the Symbiont scaffolding every
Flower grows on, itself grown on the [gp](https://git.sr.ht/~pepe/gp)
substrate. Gestated inside the metabolon Thicket and shaped by the needs
of four running Flowers (metabolon, interstudy, pacts, bow) before its
birth as this repository.

twm is at 0.x, and its API still moves between minor versions. If you
depend on it, pin a release tag.

Development happens at [git.sr.ht/~pepe/twm](https://git.sr.ht/~pepe/twm).
[github.com/pepe/twm](https://github.com/pepe/twm) is a mirror, with issues
and pull requests turned off; send patches and reports to <pe@pan.earth>.

## Requirements

- Janet with the event-loop fix for cancelled producers, "Unregister stream
  from EV upon closure" (#1770), released in v1.42.0. CI builds Janet's
  master branch.
- `spork`, `jhydro`, and gp at its release 0.6.0, the tag `bundle/info.jdn`
  pins, which `janet-pm deps` installs.
- For gp's native modules, a C and a C++17 compiler: MSVC on Windows, GCC
  or Clang elsewhere. twm itself is Janet only.

## Installing

```sh
git clone https://git.sr.ht/~pepe/twm
cd twm
janet-pm deps
janet-pm install
```

## Modules

The five a Thicket is built from:

- `twm/base` — the effect discipline. Logging, journaling, and
  stacktraces are lawful effects, never ambient side effects. Re-exports
  the substrate (gp) and spork surface the upper modules stand on.
- `twm/app` — Symbiont machinery. Handlers (`defh`) and RPC functions
  (`defr`) with declared dynamics, HTTP and RPC servers as producers,
  store lifecycle (`PrepareStore`, `SeedStore`), heart-beat, aether
  spawn/occupation, datastar helpers, test validators.
- `twm/thicket` — the Mycelium fabric. Peer connection and registration,
  Thicket session capability saving, Tree projection refresh
  (`^tree/refresh-view`), and mycelium navigations.
- `twm/sentry` — the guardian. Shapes session Capabilities
  (`=>session/?eq`), gates requests on the bearer's cap (`check-session`,
  `session/check-with`), handles `/logout`, which acts only when asked
  over Datastar and sends anything else (303) to the place, navigates sentry
  initial state.
- `twm/demiurge` — the lifecycle authority. Births, supervises,
  heart-checks, restarts, builds, deploys, and releases Symbionts; runs
  test suites against a freshly born Tree. Answers its operators on a door
  of its own when its membrane node names an `:rpc` other than its
  mycelium node's (`demiurge/door`). Owns lifecycle truth, never
  business truth. Project specifics reach it through state
  (`:config`, `:nav/symbiont`), never through imports.

And the ones they stand on:

- `twm/tree` — the Tree's side: registering and deregistering peers,
  saving and granting sessions, and its own `run` and `main`.
- `twm/symbiont` — `run` and `main` around a symbiont's setup and start
  events.
- `twm/handle` — a symbiont's view followed from a terminal: the membrane
  functions a symbiont merges in (`membrane/funcs`), and `run` and `main`
  for a handle that calls it once or follows its view live (`session`).
  A live session leaves after the seconds its app gives as `:idle`
  without a key; by default it never does.
- `twm/guarded` — what a guarded symbiont owes the Demiurge's idle
  timeout: counting its use (`^activity`, `session/checker-with`,
  `/watching`), reporting it to the ping (`-:ping/active`), and leaving
  when stopped (`stop/guarded`), telling its live streams first.
- `twm/schema` — the schemas a configuration is checked against: peers,
  the Tree, sentries, symbionts, mycelium, membrane, and deployment.
- `twm/navigation` — navigations into a symbiont's mycelium and membrane
  configuration.
- `twm/lifecycle` — serializable peer intent and generation identity.
  Process handles stay with the Demiurge's observer.
- `twm/projection` — installs Tree snapshots atomically, one in flight at
  a time, and coalesces refreshes.
- `twm/delivery` — coalesced delivery of invalidations to peers; the Tree
  never waits for a listener.
- `twm/readiness` — the readiness gate a place opens once its projection
  is installed. It describes readiness, not authentication.
- `twm/handover` — the browser-side waiter that follows a place through a
  listener handover.
- `twm/operation` — detached maintenance operations, one at a time, with
  receipts.
- `twm/artifact` — build artifact identity: content digests, provenance
  records, and verified installs.
- `twm/dev` — watchers that restart or re-test a project's Demiurge when
  its sources change.
- `twm/yarlyk` — the portable warrant: signing a Yarlyk (`yarlyk/issue`)
  and checking one at a door (`yarlyk/verify`) for issuer, door,
  consequence, validity and replay; and the key of one crossing between
  Thickets (`door/psk`).
- `twm/baskak` — the role that warrants: given an avatar, a door and a
  capability, it checks an explicit grant and the grounds its Thicket
  supplies, and issues a Yarlyk or says why not. It authorizes nothing.
- `twm/door` — a guardian's second way in, its own RPC listener with the
  key of one relation. It verifies a Yarlyk, applies its own `:door/admits`,
  publishes one more session of its place and returns it, for the Avatar
  to post to the place's `/_door/open`.

## Entering from another Thicket

A Thicket speaks to another only through its Membrane. An Avatar in one
Thicket enters a place guarded in another so:

1. Its Baskak warrants the crossing: the avatar's live session is the
   ground, and a grant in the Baskak's own configuration names the door and
   the capability as a flag (`{:avatar :dan :door "interstudy/dan-sentry"
   :admin true}`).
2. The Avatar presents the Yarlyk at the destination guardian's door
   (`:entry/admit`), a membrane rpc node of the guardian's own name with the
   relation's `:key`. The guardian checks it against `:door/issuers`, its
   own id and `:door/admits`, hands the place to its symbiont if it is still
   holding it, and answers `{:token :address}` only once the place answers
   on its address. A place that does not answer within a few seconds
   (`door/await-max`) is refused as `:not-answering`, and its session ended.
3. The token is one more live session of that place; nobody else's ends.
   The Avatar opens the place in a window of its own: it has the browser
   post the token to the place's `/_door/open`, which the place serves when
   its membrane node lists the Avatar's origin under `:origins`, and which
   takes a post from those origins only. The place answers with the token
   as its own `session` cookie and sends the window to its `:address`, so
   the place is its own page, never drawn into the Avatar's.

The Yarlyk's validity is the Baskak's (`:yarlyk/ttl`, bounded by the door's
`:door/yarlyk-max`), the session's lifetime the destination's, and the
scope is the grant and the admit together. A guardian may also hold several
identities (`:identities`), each its own entrance whose sessions it owns.

Neither Thicket is of a special kind. The one people sign in to and cross
from is an ordinary Thicket with its roles so arranged: a guardian keeping
their identities, an Avatar for each and a Baskak warranting their
crossings.

## Conventions

A consuming project imports `twm/...` (installed) for the organism and
`gp/...` for the substrate — the two dependency kinds never look alike.
A Tree born onto an empty store endows itself from its configured
`:seed`. Sessions are granted (by the Demiurge at spawn, or by the Tree
at registration) and borne as `:cap/session` — a symbiont verifies its
cap; it never reads the registry. A session belongs to the guardian whose
entrance granted it, and every call that publishes or reads one names
that guardian (`session/owner`), so a Tree may keep one per door; a Tree
keeping one for the whole Thicket ignores the name. A door may hold
several live sessions at once (`sessions/record`): a sign-in adds one,
and a logout ends only the one it presents.

## The Shadow is not the Tree

This library and this README are a projection of what the running
implementations enact. They carry no authority over the Thicket Web Mind
canon, which lives at [pan.earth](https://pan.earth) and alone decides
what TWM is. Everything the canon holds open, negative, or in tension is
deliberately absent here — it lives only in the Tree.

[`CANON.md`](CANON.md) is the working canon: a candidate text under
active cultivation, as its Status section says.

## Development

Work in a local Janet tree, which git ignores as `dev`:

```sh
janet-pm env dev
. dev/bin/activate      # dev\bin\activate.ps1 in PowerShell
janet-pm deps
janet-pm install
janet-pm test
```

Tests import twm from the working tree (`../twm/...`) and gp, spork, and
jhydro from the installed tree. `janet-pm test` still wants twm installed
first. A single file runs from the repository root with
`janet test/demiurge.janet`.

CI runs on [builds.sr.ht](https://builds.sr.ht/~pepe/twm) under Alpine, and
on GitHub Actions under Linux, macOS, and Windows.

## License

MIT; see [LICENSE](LICENSE).
