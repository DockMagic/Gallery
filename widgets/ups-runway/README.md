# Backup Watts

Estimate how many minutes your battery backup can keep your devices running during a power cut.

![Backup Watts tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Backup Watts popup](images/popup.webp)

## What it does

Enter watt-hours or volts and amp-hours, then adjust efficiency and battery health. The estimate uses the total watts of devices switched on. Heavy loads can shorten runtime further.

## On the Dock

Each battery cell represents 15 minutes. The gauge fills at 120 minutes, and the estimate can go higher. The tile shows load in watts where space allows. The display turns amber above 80% of rated watts.

## In the popup

Enter the rated watts and add devices by name and wattage. Switch one off while others keep running to see the minutes gained beside the runtime and for four seconds on the Dock. Edit a device or use the trash button and confirm removal.

## Motion

The switch slides. On both displays, cells drain or refill in sequence over 0.8 seconds, then hold. Reduce Motion makes the change instant.

## Data and permissions

No permissions needed. Your setup and unfinished edits stay on your Mac. Everything works offline.

## Make it yours

Ask your agent to add a shutdown reserve, group devices by rack, or compare two batteries.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
