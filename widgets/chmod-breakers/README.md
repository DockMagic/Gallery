# Permission Breakers

Flip switches to see how a three-digit chmod mode translates into file permissions.

![Permission Breakers tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Permission Breakers popup](images/popup.webp)

## What it does

Read adds 4, write adds 2, and execute adds 1. Each row adds up to one digit for the owner, group, or others.

## On the Dock

The tile starts at 644 and remembers your last valid mode. The compact bottom tile and full tiles show the matching permission letters underneath.

## In the popup

Read the three counter windows from top to bottom to get the mode. Flip an ON/OFF breaker, type three digits or nine permission characters, or choose 600, 644, 755, or 700. A sentence explains the result, and a warning appears when others can write. Copy the command and add your own file path before running it.

## Motion

Switches snap into place with a short bounce as the row totals and octal readout roll to their new values. Reduce Motion makes the change instant.

## Data and permissions

No permissions required. The mode stays on your Mac and works offline. Copy writes the command to your clipboard. The widget never changes files.

## Make it yours

Ask your agent to add favorite presets, change the breaker colors, or explain how execute works for directories.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
