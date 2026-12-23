# Pressure Swing

Follow your town’s sea level pressure and pin observations to compare with the weather later.

![Pressure Swing tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Pressure Swing popup](images/popup.webp)

## What it does

See how pressure changed over three hours. Under 1 hPa counts as steady, 1 through 3 as rising or falling, and anything above 3 as fast.

## On the Dock

A slim glass tube with a round bulb shows the hourly pressure in hPa. Larger scales have engraved numbers. Small tiles use arrows for direction, with two for fast changes and a sideways arrow for steady pressure. The smallest side tile shows just the reading and arrow.

## In the popup

Find your town, then follow the solid line through the past 48 hours and the dashed forecast through the next 48. Times use your Mac’s clock. Type a short observation and choose **Pin now**. The journal keeps the time, town and current reading when available, even after you switch towns.

## Motion

The liquid moves for 0.4 seconds, then its surface tilts and wobbles gently for 0.7 seconds before settling. Reduce Motion makes the change instant.

## Data and permissions

Network access sends your town search and the selected coordinates to free lookup and forecast services. No account or device location is needed. Notes and drafts stay on your Mac. You can refresh manually and keep writing offline.

## Make it yours

Ask your agent for amber liquid, a different trend threshold, or a journal filter for fishing trips.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
