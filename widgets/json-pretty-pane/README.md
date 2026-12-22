# JSON Folder

Paste JSON into a blueprint-style editor to format it, find mistakes, and explore a searchable tree.

![JSON Folder tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![JSON Folder popup](images/popup.webp)

## What it does

JSON Folder adds indentation while preserving key order, duplicate keys, and number precision. If something breaks, it shows the first error’s line and column as you edit.

## On the Dock

A check inside the braces means valid JSON. The count includes keys inside nested objects. A cross flags a mistake and the number switches to the line to fix. The smallest side tiles show the symbol alone.

## In the popup

Press ⌘V to paste. Use Go to error to jump to a mistake, or search keys and values and open branches with the arrows. Choose Value or Path, then click a row to copy. Format and Minify change the text you’ll save with ⌘S.

## Motion

Branch lines draw themselves as you open them. The tile responds to hover and press, then rests. Reduce Motion skips the animations.

## Data and permissions

Everything runs locally. File saving asks where to put your JSON. History starts off. Turn it on to keep the last five distinct pastes of up to 900 KB each on this Mac. Turning it off deletes them.

## Make it yours

Ask your agent for four-space indentation, a different blueprint color, or a shortcut to copy a whole branch.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
