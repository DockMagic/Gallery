# Power Hours

Find the cheapest stretch of electricity for a dishwasher cycle, a laundry load or an overnight charge in Germany or Austria.

![Power Hours tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Power Hours popup](images/popup.webp)

## What it does

Power Hours compares consecutive hours across today and tomorrow, including runs that cross midnight. It picks the lowest average price for a full run starting on a future hour, assuming steady power use.

## On the Dock

The big number is your current price in euro cents per kilowatt-hour. A short green battery means relatively cheap power. A fuller, redder one means higher prices. Small tiles round the number.

## In the popup

Choose your country and enter your surcharge and tax. Both start at zero, and tax applies after the surcharge. Hover over a bar for its price. Set a run time from 1 to 24 hours, then drag the block or choose **Find cheapest**. Times follow the selected country’s clock.

**Remind me** schedules one alert for the start. Cancel it before setting a different one.

## Motion

Bars rise in sequence and the block snaps to whole hours. Both settle quickly and respect Reduce Motion.

## Data and permissions

Network access checks free public electricity prices hourly. Tomorrow appears once prices are published. If an update fails, the popup shows the age of saved prices. Notifications are for the optional reminder. Settings stay on your Mac. No account, key or personal details are needed.

## Make it yours

Ask your agent to add appliance presets, a latest finish time or an estimated cost based on the energy your appliance uses.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
