# Brief: A handle's session leaves when it stands idle

## Telos

A handle's live session runs until someone quits it. Pepe opens metabolon's cmc on one key, from jwno, in a window of its own, and on 2026-11-30 found several of them open on one screen, each following the same view. They are clutter, and a running cmc also stops a new `cmc.exe` from being installed: it is silently not replaced (metabolon `AGENTS.md`, D-006).
The keeper wants a live session that nobody has touched for a while to leave by itself; for cmc, after five minutes. Whether a session leaves, and after how long, is its app's to say; the handle gives the mechanism (tots D-051).
Judge "done" by that: an app can tell the handle to leave after so many seconds without a key from the terminal, and the session then leaves as `q` leaves it; a key restarts the count; a session whose app says nothing never leaves for it. All shown by tests, with nothing of any one app written in twm.

## What to read first

1. `AGENTS.md`, `TELOS.md` and `ledger.md` here, and through them tots' rules at `governance-4`, D-051 above all; `CANON.md`, "Reading the Canon", and its stop horizon ("In stop-horizon Divination ..."), where a desktop session with an unfinished draft may need a longer timeout.
2. `twm/handle.janet`: `session` (its state, `leave`, and its three producers: `tui/key-producer`, the one-second `tui/ticker` that draws, and `follow`), `quit`, `^key` (it reads `os/clock :monotonic` already, for the hold), `asked` (an app key given as a table, or as a function asked when it is needed), and the docstring of `session`.
3. `test/handle.janet`: how the suites drive `^key` on a bare state (`:handle-hold`, `:handle-quick`); `test/docs.janet`.
4. gp's `gp/tui.janet`: `ticker`, `key-producer`, `read-keys` and `decode` (a resize arrives as the key `{:key :resize}`), `close`. Read, not changed.
5. The first dependent, metabolon's `cmc.janet`: its `app`, and `plan/draft`, a planning draft that lives only in cmc's process until it is sent. Read for what it will need, not changed.

## What is decided

The keeper decided, in conversation with Claude on 2026-11-30:

- A live cmc session leaves after five minutes idle.
- It is done in the handle, as a session leaving when idle. Focusing a running cmc instead of opening another, in jwno's config in `~/bin`, was weighed and is not this work.
- The work is split by tots D-051: twm first, on this brief and its branch; metabolon's use of it after, on a brief of its own there, written against what is merged here. gp is not changed.

The rest of the shape is proposed as D-015, `proposed` in `ledger.md`, for the keeper to accept or correct in review of this brief.

## To find out before the plan

These are the analyst's proposals and open points for the planner to bring back, not decisions already accepted.

- **The app's word.** A proposal: an app key, provisionally `:idle`, the seconds without a key after which the session leaves. Weigh letting it be a function too, asked as `:quick` and `:hold` are, so that an app can hold off while it has something unfinished; say what cmc would need for its planning draft.
- **The default.** A proposal: a session whose app says nothing, or says nil, never leaves for idleness, so every handle but one that asks behaves as today.
- **What counts as a key.** A proposal: everything the terminal gives `^key` restarts the count (keys, a paste, the mouse and the wheel) except a resize, since a tiling window manager resizes windows nobody is touching. Nothing from the symbiont restarts it: a new view, a message, an explanation.
- **Unfinished work.** Whether a session leaves with text in its line, or, in cmc, with a planning draft open. The analyst recommends that it leaves all the same: what matters is in the Tree, and both are cheap to type again. The Canon's stop horizon leans the other way. This is the keeper's to decide; bring back what each answer costs in the handle and in cmc.
- **Where the count is checked.** A proposal: on the one-second ticker that already draws, against `os/clock :monotonic`, so that no producer is added. Say what the count does when the computer sleeps and wakes, on Windows above all; either answer is acceptable once it is known.
- **How it leaves.** A proposal: through `quit`, as `q` does, the terminal given back and the exit 0. Say whether anything is said on leaving; for cmc nothing would be seen, since its window closes when cmc ends (its Windows Terminal profile closes on exit).
- **Testing without waiting.** A proposal: the check tested as a function of the state and a clock reading, or with a small `:idle`, and a `:leave` that records the call instead of exiting.
- **The Canon's words.** Whether a handle's session, its leaving and its idleness have names in the Canon; name any word it lacks as provisional.

## The steps

1. Plan from the sources above: the change to `twm/handle.janet`, the answers to the questions above, and the tests that show each case (an app with `:idle` leaves after it; a key restarts the count; a resize does not; an app without it never leaves; leaving goes through `quit` with 0). Show the plan to the keeper before writing code.
2. Carry it out on `edit/2026-11-30-handle-leaves-when-idle`: `twm/handle.janet`, its docstring, `test/handle.janet`. The whole suite passes, `test/docs.janet` with it.
3. Report the result and any deviation. The analyst checks it against the Telos; the keeper merges, and decides whether and when a release is made.
4. Then the analyst writes metabolon's brief for cmc's use of it: five minutes, and a cmc built and installed by metabolon D-006, with no cmc running.

## Rules

- Plan first and show the plan to the keeper before writing code.
- Change only `twm/handle.janet` and `test/handle.janet`. Not gp, not metabolon, not tots, not `~/bin`; not `CANON.md`.
- No release or tag; no push unless the keeper asks.
- Commits carry `Brief: briefs/2026-11-30-handle-leaves-when-idle.md`, `Drafted-by:` with the model and version, and `Refs: D-015`.
