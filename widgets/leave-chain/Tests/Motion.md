# Leave Chain motion review

I checked these paths in the source and inspected the rendered sizes. The layout tool shows stills. It cannot verify live pointer input, notification delivery or frame pacing.

- **Drag to reorder.** A row follows the pointer. Crossing the midpoint moves neighbouring rows by 64 points over 0.2 seconds. The matching paper link moves toward its neighbour, and releasing sets the new order on both surfaces over 0.26 seconds.
- **Drag an edge to change minutes.** The strip end travels up to 29 points left or 24 points right. Each 4 points of pointer travel changes the duration by one minute, even beyond that visual range. The matching loop changes length.
- **Snap together.** Separate back and front walls enter together from 44 points to the right and about 18 points above in the popup. The spring passes the resting point by about 7 points at 0.3 seconds and returns. Tile travel scales to 35% of the available width up to 20 points.
- **Tap and tear off.** A check-in removes the completed link. The two jagged masks open across both paper walls over 0.2 seconds. The halves turn 35 degrees in opposite directions, spread by 32% of the link width each and fall 60 points over 0.3 seconds. The tile uses a shorter drop of at least 8 points.
- **Leave time and hover.** At zero the tile swings from 13 degrees to 24 degrees in the opposite direction and returns in roughly half a second. Hover rotates the loops by 15 degrees. The visible clock wakes at minute boundaries. Reduce Motion skips event travel.

The smallest side tile uses a short name, a miniature linked chain and a labelled clock. At the largest size the cut rims and overlapping front and back walls are visible against the wood. I reversed the back-wall drawing order after the first render so the strips visibly pass through each other.
