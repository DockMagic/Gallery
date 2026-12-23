# Heat Flag

Turn a handheld meter reading into a heat index on a worksite pennant and keep a daily log for your crew.

![Heat Flag tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Heat Flag popup](images/popup.webp)

## What it does

Heat Flag combines air temperature and relative humidity using the National Weather Service method. It assumes shade. Full sun can add up to 15°F, and a low reading is no guarantee of safety.

## On the Dock

A yellow worksite sign carries the latest heat index in whole degrees Fahrenheit. If the reading is from another day, every tile shows its date and the pennant looks muted. Caution starts at 80°F, extreme caution at 90°F, danger at 103°F and extreme danger at 125°F. The smallest side tiles use warning marks for danger.

## In the popup

Enter °F or °C and humidity, then log the reading now or pick an earlier time. Use the calendar to revisit a day, the pencil to edit, or the bin to delete after confirmation. Save one day or the whole log as CSV.

## Motion

When the latest reading changes, the old pennant slides down the pole and rolls up. The new colour rises and unfurls. The whole change takes eight tenths of a second on the Dock and in the popup. Reduce Motion shows the result immediately.

## Data and permissions

Readings and unfinished entries stay on your Mac. File saving lets you choose where to put a CSV. No internet connection or account is needed.

## Make it yours

Ask your agent to add a daily peak, show Celsius alongside Fahrenheit, or group readings by job site.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
