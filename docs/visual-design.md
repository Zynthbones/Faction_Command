# Visual design

Agreed 2026-12-20. Change this doc first, then the code.

## The five rules
1. **No colours except the neon accents.** Everything else is soft white, stark black and greys.
2. **No curves.** Only straight lines and corners. UI boxes are squares, or rectangles with the corners cut off (long hexagons). No plain rectangles, no circles.
3. **No solid shadows or shading.** Shade only with small dots (halftone, like comic books).
4. **2D icons have no internal detail**, except a hole, shown only by its edge. White lines have a semi-transparent black inside; black lines have a semi-transparent white inside.
5. **Most things get a distinct outline.** Icons, markers, badges and pieces carry a clear edge in a contrasting colour (black on white, white on black) so they read against anything behind them.

## Players and colours
- One player is white, the other black.
- Each player picks a neon accent from a fixed set of about 8, on the players-and-decks screen. Both may pick the same one (black and white already tell them apart).
- Accents show as edge highlights, the dots on shaded faces, highlights, and later in animations.
- Who goes first is random: a hexagonal coin flip animation at the start of the match.

## Board
- 3D board, fixed tilted camera. Cards and UI stay flat (2D).
- Squares alternate soft white and light grey.
- Resource spaces are raised tiles with a slight outline.
- Pass-and-play: the view flips so each player sees from their own side.

## Pieces
- Simple origami shapes, as simple as possible while still distinct, like chess pieces. No legs.
- Each unit stands on a base. **The base has defense + 2 sides**: a triangle for 1 defense, a square for 2, a pentagon for 3, a hexagon for 4. Odd-sided bases point a corner forward, toward the enemy's side. The base shows the card's printed defense, not temporary changes.
- Buildings have no base (they have no defense).
- **The dots of its shading show offense**: 0 tiny points, 1 plain dots, 2 short lines, 3 triangles, 4 four-point stars, 5 five-point stars, and so on.
- Greyish models get a pure black or white border (the owner's colour). Created pieces (bugs, extra warriors, canons, fire) have that border dotted.
- Wounded pieces stay upright and crack like chipped glass: a fine spiderweb of thin straight lines (spokes from an impact point joined by broken rings). Through the cracks a grid of large cubes, alternating the accent and the opposite team colour, drifts slowly past, so the cracks pulse.
- Selecting or hovering a piece shows its stats as numbers on a small white sword and shield icon with a black outline, floating above it.
- Later: a card's texture can be applied to its model, once cards have art.
- Card to piece: a universal "fold" animation. The card turns into a ball of shifting polygons that shrinks and resolves into the piece.

## Animations
Snappy: each about 0.2 to 0.4 seconds at Normal speed (Settings: Slow, Normal, Fast, Off). When one action causes several things, they play in order.
- **Play a card:** the card flies from the hand to its square, becomes a ball of shifting polygons, then resolves into the piece. Action cards fly to the board's centre and fold away edge-on.
- **Attack that kills:** the attacker slides into the square and the target shatters into polygon shards. Ranged kills where the attacker stays put fire a strike first.
- **Attack that does not kill:** a strike (a thin dart in the attacker's accent) flies to the target, the target shakes and its cracks appear, then the attacker slides to its new square (rules: Attacks, in `docs/design.md`).
- **Wounded by anything:** the piece shakes as its cracks appear.
- **Death not by attack** (actions, sacrifices): the piece flattens back into a card, flies around the nearest side of the board and tucks under it.
- **Draw:** the inverse: a card slides out from under the board on the player's side and flies into the hand (face down until it lands).
- **Discard:** the card flies from the hand past the board's edge and tucks under it.
- **Turn end:** the light swings a few degrees (see Light and shadow).
- **Winning kill:** the last kill of the game plays its own sound, the screen shakes a little harder, and an accent halftone flash (a ring of the winner's accent dots) bursts from the kill. Then the win screen animates in.
- **Win screen:** the winner's accent halftone dots flood out from the winning kill (or the board centre) and settle into a dense field, then a cut-corner banner in the winner's colour slides in with "Player N wins!" and the button. Shown only after the board's animations finish.
- **Kill jolt:** every kill gives the camera a short, small shake (Settings: Screen shake).
- **Threat quiver:** hovering or selecting a piece gives every enemy piece it could hurt next turn a short, small quiver that fades out in about half a second, counting normal attacks and damaging abilities and Actives (Demon, Archivist, Hero, Machine and its charged shot, Aviator, Hornet's bug bomb, Bombardier, Canon, Ballista, Fire, Cursed, Broodlord's bugs).

### Piece ideas
Units: Mercenary (paper dagger point-up in a cone), Bulwark (wide creased tower shield), Imperator (triangle figure, three-point crown), Demon (cone with two swept horns), Archivist (open book on its spine), Corrupted (crumpled jagged shape), Gambler (die on one corner), Templar (tall bishop shape with a cross fold), Mariner (paper boat), Saint (slim cone with a floating halo), Jester (three-point floppy hat), Broodlord (lumpy egg-sac dome), Hero (pawn with a cape fold), Machine (boxy turret with a long barrel), Aviator (paper aeroplane), Iterator (abstract knight's head), Architect (set-square triangle with a cut-out), Siege Engineer (block with a crane arm), Hermit (hooded cone), Hornet (diamond body, folded wings, stinger), Cursed (cracked faceted ball with one eye hole), Anomaly (impossible triangle), Bombardier (short mortar angled up), Warrior (pawn with a spear point), Bug (tiny folded beetle).

Buildings (lower and squarer): Bricks and Roads (stacked bricks), Library (standing books), Canon (squat cannon), Ballista (flat crossbow), Camp (tent), Mine (tunnel arch), Nest (bowl of woven strips), Guild Hall (pitched roof with a banner), Graveyard (tombstone), Farm (barn), Temple (stepped pyramid), Fire (folded flame), Stronghold (crenellated tower), Ammo Stockpile (stacked crates), Dark Altar (slab with candle points), Observatory (dome with a telescope).

"Curves" such as the halo, dome and bowl are faceted (made of flat faces).

## Light and shadow
- Pieces cast shadows on the board, drawn as grey halftone dots (no solid shadows).
- The light sets the direction of the shadows and of the pieces' dot shading (dots on the faces turned away from it), never brightness. It orbits very slowly above the board and briefly speeds up for a few degrees at each turn end.
- The board tilts and shifts a few degrees toward the cursor (touch: toward the last tap) to sell the 3D.

## Background
- A slow "halftone tide": grey halftone dots behind the board and menus, sized by slowly drifting 2D noise.
- Every so often (about every 33 seconds) a band of light slowly sweeps across (about 12 seconds) and tints the dots in one player's accent, alternating between the players. Player 1's sweeps travel left to right, player 2's right to left.

## Highlights
- Move, attack and both icons (hexagons, triangles, six-point stars) and slide lines are monochrome: the acting player's colour (white or black) with an opposite-colour edge. Choices, picked targets and the selection use the accent.
- Moves are hexagons, attacks are triangles, squares that are both get a six-point star. Choices use the accent colour.
- Attack triangles (and stars) on a square with a piece float at the piece's middle and draw over it, so the piece never hides them.
- Hovering a piece projects small 3D icons over the board showing its moves and attacks. Slide moves are arrows: lines ending in a hexagon. Arrows or squares that are both move and attack get a six-point star.

## Cards
- Hand cards are regular octagons grouped (overlapping when crowded) under the board, each with the piece icon and title. The icon is the piece's silhouette as an edge line in the owner's colour with a semi-transparent opposite-colour inside. Action cards share one action icon for now.
- Hovering a card pops it up out of the hand, slides it a little toward the centre, and stretches it into a tall octagon (more height than width) with the icon the same size, adding offense and defense. It drops back when the pointer leaves. The selected card has a thick accent edge.
- While popped out, the card tilts a few degrees toward the pointer's side and lifts a little more, easing back when the pointer leaves.
- Action cards are the special cards: their drop-shadow border is wider and a bright band sweeps along its checker now and then (shimmer).
- The opponent's hand shows as face-down octagons in their colour above the board: the right count, never which cards.
- UI buttons shrink a little while pressed.
- Drop-shadow borders: buttons, panels and cards get a second border offset 4 px down-right, drawn behind them so only the shadow side shows. It is filled with the same slowly drifting checker as wounded cracks: both accents on UI, the owner's accent and soft white on cards (scripts/ui/shadow_edge.gd).
- Selecting a card shows its piece slowly turning beside the description.

## Input
- Desktop: left click selects, right click confirms.
- Touch: tap selects, a second tap on the same target confirms. No cursor on touch.
- Cursor (desktop): two short vertical bars, one above and one below a centre dot, in the player's colour with the opposite-colour outline. A second copy sits exactly on top.
  - On select, both bars rotate 90 degrees around the dot to sit left and right; the copy rotates the opposite way, so mid-way it briefly reads as four bars in an X, then the two copies overlap again.
  - On deselect or confirm, it returns to vertical.

## Sound
- Short synthesized sounds, light on bass (nothing boomy), no samples yet.
- **Chained steps:** when one action causes several things in a row, each step plays a soft note a step higher than the last (a rising pentatonic run). One step plays the base note.
- **Kills:** a soft, short thump under the note.
- **Winning kill:** its own rising chord with a bright shimmer.
- **Buttons:** a very short, quiet tick when pressed (pitch varies slightly so repeats don't grate). Nothing on hover.
- Settings: Sound volume (slider, 0 to 100) and Screen shake (slider, 0 to 100; scales kill jolts, the wounded shake and the threat quiver). Both sit under Animation speed.

## Type
- A clean geometric sans.

## Order of work
1. Fold animation and pieces sliding when they move.
2. Then action and ability animations, then sound.

## Built so far (first pass, 2026-12-20)
- 3D board (scripts/ui/board_3d.gd), raised resource tiles, camera flips to the acting human's side (fixed on white's side for AI vs AI).
- All 41 piece shapes (scripts/ui/piece_models.gd), base sides = DEF + 2 (no base for buildings), halftone dot shapes = OFF (shaders/halftone.gdshader), black/white border with dotted border for created pieces (shaders/outline.gdshader).
- Wounded pieces crack; moves slide.
- Action animations (2026-12-20): fold, strike, shake, shatter, tuck under the board, draw and discard (scripts/ui/board_3d.gd for the board, scripts/ui/fx_cards.gd for flat cards). Frames: tests/screenshot_anims.gd.
- Highlights: hexagon moves, triangle attacks, star for both, grey hexagons for placing. Hover projects the pattern with slide lines. Selected piece shows sword/shield numbers.
- Tap or left click arms a target, a second tap or right click confirms.
- Accent picker on the players screen; hexagonal coin flip picks who goes first.
- Cut-corner UI boxes and the Outfit font (fonts/, SIL Open Font License).
- Desktop cursor with the rotating bars.
- Polish pass (2026-12-20): synthesized sounds (scripts/ui/sfx.gd) with rising chain notes, kill thumps and a winning-kill chord; kill jolts; threat quiver (GameState.threats_from); winning-kill flash and animated win screen (scripts/ui/win_fx.gd, shaders/halftone_burst.gdshader); hand card tilt; action card shimmer; attack icons over pieces; volume and shake sliders. Frames: tests/screenshot_polish.gd.

Not yet: card faces showing the model, ability animations, music. Buildings and off-0 units have no dots (offense 0), so they render flat.

## Debug model gallery
- "Model gallery" (small button at the right of the main menu) shows every unit and building on one board. Drag to turn, right-drag or two fingers to pan, wheel or pinch to zoom. Buttons switch white/black and wounded.
