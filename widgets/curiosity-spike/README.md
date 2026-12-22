# Curiosity Spike

See which encyclopedia articles drew the most readers yesterday and which ones suddenly took off.

![Curiosity Spike tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Curiosity Spike popup](images/popup.webp)

## What it does

Ranks the top ten articles for the previous UTC day, skipping home and utility pages. Choose English, Spanish, French or German. Titles follow the selected edition.

## On the Dock

A magenta rocket rides a lime sparkline above the shortened top title. The wide tile reads “Loading” while it fetches the first ranking. The smallest tiles keep just the rocket and line.

## In the popup

View counts stay the same size across all ten rows. Bars compare each count with the leader. Each line traces seven days, and pink marks up to three biggest percentage gains over the previous day. A dash means there’s no usable baseline. Hover for a full title or click to read.

## Motion

Rows land in rank order. Each bar grows from zero as its sparkline draws from left to right, then everything rests. Reduce Motion skips the entrance.

## Data and permissions

Network access reads free public pageview counts every six hours while the Dock is visible. Link access opens articles in your browser. Your edition and last results stay local. No account, key or personal data required.

## Make it yours

Ask your agent for another edition, a two-week trend line or highlights based on extra views instead of percentages.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
