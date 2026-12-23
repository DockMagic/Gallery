# Trigger Hunt

Pin meals and stomach symptoms to an evidence board to see which foods most often come before symptoms.

![Trigger Hunt tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Trigger Hunt popup](images/popup.webp)

## What it does

Choose a window from 1 to 168 hours. The default is 24 hours. A meal counts as soon as a symptom starts within its window. Otherwise, it waits until the window closes. Waiting meals stay out of both rates. The board updates automatically when a window closes.

After five counted meals with a food, compare how often symptoms followed meals with and without it. Each meal counts once, even if several symptoms follow. One symptom can match several meals.

**These are patterns, not causes.**

## On the Dock

The board highlights the food with the highest symptom rate. Compact tiles show the percentage in red. Full tiles also show days logged, including days with waiting meals. The smallest tiles prioritize the food name. An ellipsis marks a shortened name.

While you gather evidence, the plate fills toward five counted meals.

## In the popup

Enter foods separated by commas. Pick a time using the hour and five-minute chips, then use −1 or +1 for the exact minute. Log each symptom’s start time and strength from 1 to 5. Strength doesn’t affect the ranking.

Open **Patterns** for full food names, comparisons and the number of meals still waiting. Use **Log** to edit or delete entries.

## Motion

When there’s a match, red string draws itself between the pins on the tile and in the popup, then stops in under a second. With Reduce Motion on, the string appears in place.

## Data and permissions

None required. Entries and unfinished drafts stay on this Mac. The board works offline.

## Make it yours

Ask your agent to change the pin colors, add frequently used food tags, or let you compare weekends with weekdays.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
