# Fireball Log

Browse the latest bright meteors in a little wooden specimen cabinet.

![Fireball Log tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Fireball Log popup](images/popup.webp)

## What it does

Keeps the 20 most recent reports together so you can see when the last fireball appeared and how its impact energy compares.

## On the Dock

A dark stone rests in a felt tray beside a pinned label on wide tiles. The newest fireball shows its age in local calendar days and its energy in kilotons (kt). On small side tiles, “3d ago” means three days ago, with the energy just below.

## In the popup

Sort the trays by date or energy. Each card shows local time, impact energy, speed, altitude and a globe. Missing readings say “not reported.” Bigger stones mean more energy. Ten dots mark the largest impact, and each filled dot represents up to a tenth of that energy.

## Motion

A white spark with a fading orange tail crosses the tile diagonally once when a refresh finds a new fireball. Reduce Motion keeps it still.

## Data and permissions

Network access reads the public fireball feed at ssd-api.jpl.nasa.gov. No account or key is needed. The last successful list stays on this Mac for offline viewing. Use Refresh to check again.

## Make it yours

Ask your agent for UTC dates, a different wood finish or a way to highlight impacts above one kiloton.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
