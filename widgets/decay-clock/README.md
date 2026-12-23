# Isotope Shelf

Track the remaining activity of a sample on a yellow-and-black decay meter.

![Isotope Shelf tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Isotope Shelf popup](images/popup.webp)

## What it does

Choose F-18, Tc-99m, P-32, I-131, Co-60, Cs-137 or C-14, or enter a custom half-life. A year counts as 365.25 days. This calculator is for reference only. Never use it for dosing or radiation safety decisions.

## On the Dock

The meter shows the selected sample’s percentage left, updated each minute while the Dock is visible and motion is enabled. Compact tiles show the isotope. Full tiles add a needle scale and include the sample name when it fits. Below one percent it reads <1%.

## In the popup

Add a name, isotope, starting activity, unit and local reference time. Select a sample to see percentage ticks and elapsed time on its curve. A dashed line marks one half-life when it falls within the chart. Drag the brass knob or click the graph to read ahead or pick a future date and time to extend the graph. Choose a day on the calendar and type the year and 24-hour time (HH:mm). Choose Now to return.

## Motion

The curve draws once, then the orange dot drops and settles at the current reading on both the tile and the graph. Reduce Motion shows the complete curve immediately and pauses automatic updates. Reopen the popup for a fresh reading.

## Data and permissions

Samples and unfinished entries stay on this Mac. No network or special permissions are needed.

## Make it yours

Ask your agent to add a favorite isotope, change the meter color or show a second activity unit.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
