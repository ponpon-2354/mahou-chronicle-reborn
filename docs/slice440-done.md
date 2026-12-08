# slice 4.40 done: treant move effects (code-drawn, battle looks only)

## What was built (godot/scripts/main.gd only; no data / battle_core / BUILD_ID changes)
- **Leaf Dance (葉の舞)** `_treant_leaf_fx(from, to)`: per target (one damage event = one target), 11 small green leaf Polygon2D nodes (3 greens) leave the treant, spinning, gather around the target (0.38 s), then slash across it diagonally, fading (0.3 s). Total ~0.68 s. The blow (`_show_blow`) lands at 0.38 s through the existing `battle_impact` mechanism. The old `_burst_particles` leaves in `_actor_motion` were removed; stomp and stage shake remain. Three targets in sequence = whole-party attack; about 11 nodes alive per event.
- **Treant plain attack** `_treant_root_fx(to)`: two Line2D (dark outline + brown core) with a knotted, tapering width curve, plus a dark ground crack under the target. Grow: root arcs up from the target's feet to above its head (0.28 s) → strike: slams down on the target (0.09 s), blow lands, small `SpellFx.shake` → sink back and crack fades (0.30 s). Total ~0.75 s. Nodes freed at the end.
- The treant's own lunge/stomp (`_actor_motion`) is unchanged.

## Verification (all foreground)
- tools/validate.py: PASS (0 errors)
- test_core.gd: 0 FAIL; test_treant.gd: 0 FAIL (DONE failures=0); drive_slice348: 0 failures
- New tests/drive_slice440.tscn: 10 PASS / 0 FAIL (blow waits for effect, effect nodes appear, blow lands, nodes freed — for both moves).
- Acceptance (main body, after the session): stills of both effects were captured and eyeballed. The root slam read clearly at once. The leaves were too small to read, so the main body tuned them up (leaf shape 10x5 -> 16x9, scale up to 1.6, 11 -> 15 leaves, wider gather and slash) and re-shot: the swarm now covers the target's whole figure. drive_slice440 re-run after tuning: 10 PASS / 0 FAIL.
