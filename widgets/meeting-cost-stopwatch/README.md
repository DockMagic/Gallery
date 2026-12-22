# Meeting Meter

Watch the cost of a meeting add up on a little black taxi meter.

![Meeting Meter tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Meeting Meter popup](images/popup.webp)

## What it does

Enter the number of people and their average hourly rate in USD, then press Start. Someone joining late? Add them when they arrive and the earlier cost stays the same.

## On the Dock

Amber digits show cost and elapsed time. The smallest side tile shows just the cost, rounded to whole dollars from $10 up.

## In the popup

See what each minute costs, adjust attendance with plus and minus, or pause for a break. End & Save keeps the latest 500 meetings with their start dates, durations and totals.

## Motion

The hire flag drops at the start. Changing digits roll once a second while running and stay still with Reduce Motion enabled.

## Data and permissions

No permissions needed. Settings and meeting history stay local. The meter skips sleep and reopens paused at the last saved checkpoint after a restart.

## Make it yours

Ask your agent to switch currencies, add a budget warning, or give the digits a green glow.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
