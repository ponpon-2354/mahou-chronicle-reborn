# Slice 4.42 done: the Leaf Dance leaves are now drawn pixel art

Chiba (2026-12-08): "安物じゃない？ しっかり作って欲しい" — the flat green diamonds are replaced by drawn leaves.
Flight, timing and damage are unchanged.

## What was drawn
![preview](leaf-preview.png) (8x zoom; left = leaf_a, right = leaf_b)

- `godot/assets/battle_sfc/fx/leaf_a.png` — normal green leaf
- `godot/assets/battle_sfc/fx/leaf_b.png` — lighter yellow-green leaf
- Size **30 × 16 px**, **7 colours** each (outline, shadow, body, light face, highlight, vein, stem), no anti-aliasing.
- Shape: long, pointed lanceolate leaf (willow/laurel-like). Rounded shoulder near the base, long straight taper to a
  one-pixel needle tip; the blade arcs up toward the tip and the upper half is wider than the lower, so it is not a
  symmetric diamond. Short brown stem at the base.
- Shading: dark-green outline all round; upper half on the light face with a highlight band just inside the edge;
  lower half body green with a shadow band along the lower edge.
- Veins: a pale cream midrib from the stem to just short of the tip, plus paired side veins swept toward the tip.
- Generator: `tools/art/draw_leaf.py` (PIL; rerun to regenerate PNGs and the preview). `.import` files committed.

## Game hook (`_treant_leaf_fx` in godot/scripts/main.gd only)
- Polygon2D → `Sprite2D` (centred, so it spins about its middle as before), child of `battle_stage` as before.
- Each leaf: random texture a/b, random horizontal flip (scale.x = ±1), slight random tint via `modulate`,
  `TEXTURE_FILTER_NEAREST`. Scale is kept at 1 so the dots stay crisp (the old 1.0–1.6 random scale is dropped).
- 15 leaves per target, 0.38 s arrival, gather-then-slash motion, fade and `queue_free` — all unchanged.

## Verification (all foreground)
- `python3 tools/validate.py` — 0 errors, 0 warnings
- `test_treant.gd` — DONE failures=0
- `drive_slice440.tscn` — 0 failure(s). The "2 resources still in use at exit" line also appears on the previous
  commit without this change (pre-existing, unrelated).
- BUILD_ID unchanged; nothing exported or published. In-battle screenshots are left to the acceptance side.
- Acceptance (main body): the 8x preview and an in-battle still were eyeballed -- the leaves read as drawn leaves (vein, shading, stem) swarming all three heroes. Published as slice442.
