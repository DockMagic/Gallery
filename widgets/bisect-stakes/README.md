# Bisect Stakes

Find the first build that broke your app by testing one flagged stake at a time.

![Bisect Stakes tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Bisect Stakes popup](images/popup.webp)

## What it does

Enter the number of builds strictly between the last good and first bad builds. The first bad build gets a stake too. Paste optional names in order, one per line.

## On the Dock

The field shows the next test and how many checks a midpoint search needs, rounded up. The Full tile shows the first bad build’s name once you find it.

## In the popup

Choose Good or Bad to rope off builds. Skip leaves a blue band and defers the test. You may need to revisit it. Undo backs up one decision. The strip below the field maps the whole hunt. Its outline marks the visible stakes, with their numbers above. Page through larger fields, edit names, or copy the result under the big flag.

## Motion

The flag hops between stakes on the Dock and in the popup. Only the newly cleared stretch gets roped off. A tall pennant lands on a mound when one build remains. Reduce Motion shows the result immediately.

## Data and permissions

No permissions needed. Your draft, names and checks stay on this Mac. Copy name writes the result to your clipboard.

## Make it yours

Ask your agent for a snowy field, keyboard shortcuts for verdicts, or a printable test history.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
