# Dilution Bench

Find how much stock and water or buffer you need for a dilution.

![Dilution Bench tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Dilution Bench popup](images/popup.webp)

## What it does

Enter the stock concentration, target concentration and final volume. Dilution Bench flags stronger targets and suggests a two-step dilution when the stock volume falls below 1 µL.

## On the Dock

A graduated glass beaker shows the stock fraction. The full tile shows both amounts from your last valid recipe. Compact tiles and glyphs stack both amounts. S means stock, W means water and B means buffer. The beaker gives way to text when space is tight. The smallest side glyph omits matching units. Open the popup to check units or read unusually long values.

## In the popup

Choose M, mM, µM or mg/mL and set the volume in µL, mL or L. Switching between mass and molar concentrations requires a molecular weight in g/mol. A spouted beaker and a conical flask show the proportions on a white bench. Both vessels stand empty while recipes load. If loading fails, choose Retry on the bench. Save recipes for next week, reuse them or copy one as a single line.

## Motion

The liquid levels glide into place when the proportions change, then gently rock and settle over about half a second. Reduce Motion makes the change immediate.

## Data and permissions

No permissions needed. Your draft and recipes stay on this Mac. Everything works offline, and Copy puts a recipe on your clipboard.

## Make it yours

Ask your agent to add recipe names, a custom pipette threshold or different glassware colors.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
