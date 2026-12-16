# Brief: A Demiurge's door is a listener of its own

## Telos

The Canon says the Mycelium is strictly local, and since 16 December: "A door establishes a Membrane relation, not an exception to Mycelium locality. Sharing a listener is lawful only if the internal Mycelium relation remains mechanically confined to the host."
twm's Demiurge makes that impossible to follow for a thicket whose operators reach their Demiurge from another computer. It listens once, on its Mycelium node's `:rpc`, with the thicket's Mycelium key. A handle is built with that key and the membrane `:rpc` of the node it reaches, so it reaches a Demiurge only where the membrane node names the Mycelium listener. The only way to reach a Demiurge from outside is then to put its Mycelium where outside reaches it. metabolon and metabolon-staging do exactly that on tots' box, so that `dmc` answers from the laptop, and tots D-063 had to make an exception of it, which the Canon now rejects (tots D-068).
twm is to bring TWM to life (`TELOS.md`): it should let its users follow the Canon, not make them break it. The mechanism belongs here (tots D-051): a Demiurge whose door is not its Mycelium listens on each.
Judge "done" by this:
- a Demiurge whose membrane node names an `:rpc` other than its Mycelium node's answers its operators on the first and its peers on the second, each a listener of its own;
- one whose two nodes name one address listens once, exactly as today;
- a handle built as today reaches the door;
- all of it shown by tests, with nothing of any one dependent written in twm.

## What to read first

1. `AGENTS.md`, `TELOS.md` and `ledger.md` here, and through them tots' rules at `governance-4`, D-051 above all. `CANON.md`: "Reading the Canon", "Locality", "Mycelium Participation and Mycelium-Only Symbionts", "Boundaries and Membrane", and "Security as Field Protection" on key custody.
2. `twm/demiurge.janet`: `demiurge/serve`, which alone opens a subthicket's parent door; `^subthicket/door`, a listener of its own with its own key and a chosen set of functions, the nearest model; `^psk/take`, which closes the Mycelium listener and opens it again under a new key; `rpc-funcs`.
3. `twm/app.janet`: `^space/rpc`, `^rpc/start` and the watch `RPC`, which open a symbiont's Mycelium listener; `space/held`.
4. `twm/navigation.janet`: `=>symbiont/membrane`, which already gives a Demiurge whose membrane node is an RPC node its `:membrane/rpc` and `:membrane/key`, unused today; `=>handle/initial-state`, which builds a handle from the Mycelium `:psk` and its node's membrane `:rpc`. `twm/door.janet`: `^door/open`, a guardian's door, a listener of its own on `:membrane/rpc` with `:membrane/key`.
5. `test/demiurge.janet` and `test/subthicket.janet`, which tests the parent door as a second listener.
6. Read, not changed: metabolon's `command.janet`, whose `MembraneRPC` already opens a membrane listener of its own beside a Mycelium on a socket; metabolon's and tots' `demiurge.janet`, which add their own functions to the Demiurge's and run `RPC`, metabolon's also in its one-shot `run` mode; tots' `tdm.janet`.

## What is decided

The keeper decided, in tots on 2026-12-16 (tots D-068, grounds here under D-034):

- A door is never an exception to Mycelium locality. A Demiurge's door that others reach is a listener of its own, beside its Mycelium on a socket.
- The mechanism is twm's, and twm goes first (tots D-051). tots then moves metabolon's and metabolon-staging's Mycelium onto a socket and drops its exception, on a brief of its own written against what is merged here. tots' own root Demiurge will use the same door for the tunnel of tots D-045.
- The key of the door is this brief's question, below.

The rest of the shape is proposed as D-016, `proposed` in `ledger.md`, for the keeper to accept or correct in review of this brief.

## The keeper is asked to decide

1. **The door's key.**
   - **K1:** the thicket's Mycelium key, as a handle is built today and as metabolon's `command` keys its door. *Recommended:* every handle built today reaches the door unchanged, and the work stays on locality.
   - **K2:** the membrane node's `:key` when it has one, as a guardian's door has, else the Mycelium key; a handle reaching a node with a `:key` is built with it. This is better key custody, since a laptop holding a handle no longer holds the key of the Mycelium. It changes how every handle is built, though no handle reaches a node with a `:key` today.

   With K1, the door and the Mycelium share a key. The Canon allows it, but forbids calling them cryptographically independent ("Key custody is therefore part of the authority map"). K2 can follow later as its own decision.
2. **What the door answers.** The same functions as the Demiurge's Mycelium listener, read when the door opens, as `^subthicket/door` reads them. *Recommended:* what the operators reached before, they reach now, and no more. `dmc` forwards namespaces as it finds them, and tots' `tdm` asks for the functions tots adds. A smaller set, by least privilege, would be a later decision of its own.

## To find out before the plan

These are the analyst's proposals and open points for the planner to bring back, not decisions already accepted.

- **Where the door is opened.** *A proposal:* in `demiurge/serve`, beside the parent door. Both dependents run the watch `RPC` in other modes too: metabolon's `run` raises one peer's session with it, and a door opened there would contend with the serving Demiurge for its address.
- **When it opens.** *A proposal:* with the Mycelium listener, before the peers are up, as the Demiurge answers its operators today. A guardian waits for its Tree before admitting, but a Demiurge's operators must be able to ask it while its peers fail to rise.
- **When the two are one.** *A proposal:* the door is opened only when its address differs from the Mycelium's, compared as the configuration gives them. Say how a socket path and a TCP address compare, and what happens when a node names an address that resolves to the same listener by another spelling.
- **A new Mycelium key.** Under K1, `^psk/take` must take the door with it. Say how, and test it.
- **Going away.** The door closes when the Demiurge stops or leaves, its socket file with it where it is one, as the parent door does.
- **The handle.** Show that a handle built by `=>handle/initial-state` from a configuration whose two nodes differ reaches the door, and that a call there answers as it did on the Mycelium.
- **The Canon's words.** "Door" is the Canon's ("A door establishes a Membrane relation"). Name any other word the work needs and the Canon lacks as provisional.

## The steps

1. Plan from the sources above: the change to `twm/demiurge.janet`, the answers to the questions above, and the tests that show each case:
   - two nodes, two listeners, each answering its own;
   - one address, one listener, as today;
   - a handle reaching the door;
   - a new Mycelium key taking the door with it (K1);
   - the door closing with the Demiurge;
   - a door on a socket as well as on TCP.

   Show the plan to the keeper before writing code.
2. Carry it out on `edit/2026-12-16-demiurge-door`: `twm/demiurge.janet` and the navigation it needs, their docstrings, the README's line on `twm/demiurge` if it needs one, and the tests. The whole suite passes, `test/docs.janet` with it.
3. Report the result and any deviation. The analyst checks it against the Telos; the keeper merges, and decides whether and when a release is made.
4. Then the analyst writes tots' brief, under tots D-068: an environment with this twm, metabolon-staging before metabolon, their Mycelium on a socket, and the exception gone from tots' expansion.

## Rules

- Plan first and show the plan to the keeper before writing code.
- Change only twm's code, docs and tests. Not gp, not metabolon, not tots, not `CANON.md`.
- As small as it can be. No new key in the configuration: a Demiurge's membrane node already names its door.
- A Demiurge whose door is its Mycelium listener behaves exactly as today.
- This repository is public: no host of the box, no secret, no one's data, in the brief, the code, the tests or the commits.
- No release or tag; no push unless the keeper asks.
- Commits carry `Brief: briefs/2026-12-16-demiurge-door.md`, `Drafted-by:` with the model and version, and `Refs: D-016, tots D-068`.

## Note, 2026-12-16: what the keeper decided

The keeper accepted both recommendations: the door is keyed with the thicket's Mycelium key (K1), and it answers the same functions as the Demiurge's Mycelium listener. D-016 is accepted. A key of the door's own (K2) and a smaller set of functions remain later decisions of their own.
