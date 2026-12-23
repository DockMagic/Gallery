# Sun Shield

A vintage beach-poster sun shows the UV index in your city and helps you keep track of sunscreen.

![Sun Shield tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Sun Shield popup](images/popup.webp)

## What it does

Search for your city once and select the right match. Sun Shield estimates current UV from hourly forecasts and requests updates every 30 minutes.

## On the Dock

The sun changes colour with UV strength. The full badge spells out the risk level, and small sizes keep just the number.

## In the popup

Follow the curve from sunrise to sunset in city time. The dot marks now during daylight. Choose one of six swatches by how easily you burn. The rough time to burn assumes unprotected skin and constant UV. Damage can occur sooner.

Before you click **Applied now**, “Reapply every” shows a suggested interval. Clicking starts the countdown. At zero UV, the reminder disappears and your application time stays saved.

The interval uses the shorter of the current estimate and two hours, defaulting to two hours when no estimate is available. Follow the label and reapply right after swimming or sweating.

## Motion

Each time you open the popup, the curve and fill draw once from sunrise to sunset, then the daylight dot appears. Reduce Motion shows the finished chart immediately.

The rays turn slowly and sharpen as UV rises. They rest at zero UV, when the Dock hides or when Reduce Motion is on.

## Data and permissions

Network access lets Open-Meteo look up your city by name and fetch the forecast using city coordinates. Your swatch and application time stay on your Mac. No account, API key or device location required.

## Make it yours

Ask your agent for a sunset palette, a 12-hour clock or a second city for trips.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
