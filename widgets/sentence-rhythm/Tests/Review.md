# Sentence Rhythm review

## Motion verbs

- **Grow left to right.** In Roll.swift, Note scales horizontally from zero to full width around the leading edge over 0.4 seconds. The paper and keys are separate views. With 20 words on the scale, the 18-word preview bar spans about 310 points in the popup and 134 points on the largest tile. The smallest side tile has about 16 points of travel available.
- **Glide as I edit.** Note interpolates its entire width change over 0.3 seconds. With 20 words on the scale, adding five words moves the right edge 86 points in the popup. Passage keeps row identities when earlier sentences are inserted or removed. The popup animates row layout and MiniRoll animates vertical offsets for 0.3 seconds. A whole row in the popup spans about 24 to 44 points.
- **Point and highlight.** The editor marks the sentence range and brings it into view. The roll outlines the corresponding bar. This is selection feedback. Tile hover and closing the popup replay the full horizontal growth.
- **Reduce Motion and rest.** No periodic updates. Reduced motion bypasses the growth, width and row animations. These timings are checked in source. The renders show still states and cannot verify playback.

## Picture check

The short and long keys align across rows beside the colored notes. The side glyph shows the total above the keybed and omits the overflow count so the grid and notes can use the full width. The large tile has the same ivory key shading, two inks and ruled paper as the popup.

The scroll view follows the caret when a bar leaves the nine visible rows. It brings the entire row into view over 0.25 seconds, or instantly with Reduce Motion. A red number block marks the current row separately from the hover highlight.
