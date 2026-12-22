# Then and Now

See how today’s forecast high in your city compares with the same date over the past 40 years.

![Then and Now tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Then and Now popup](images/popup.webp)

## What it does

Search for a city to see its local date in colour. Each stripe represents one year, from the oldest on the left to last year on the right. Blue means cooler than average and red means warmer.

## On the Dock

A signed number shows the difference in whole degrees Celsius. A small thermometer joins it when there’s room. A clock marks an older forecast.

## In the popup

Hover over a stripe to read that year’s high. Click to pin it and click again to release it. Arrows mark the highest and lowest daily highs. Enter a birth year within the chart’s range to mark it with a diamond.

Grey gaps drop out of the average, so 29 February compares leap years only.

## Motion

The stripes rise one after another, then rest. A selected stripe lifts forward with a soft shadow. With Reduce Motion on, both changes happen instantly.

## Data and permissions

Internet access lets you [search by city](https://open-meteo.com/en/docs/geocoding-api) and fetch the [daily forecast](https://open-meteo.com/en/docs) and [historical estimates](https://open-meteo.com/en/docs/historical-weather-api). The widget requests a daily refresh and saves the city and weather locally. Your optional birth year is saved with the city on your Mac and never sent. Clear the field to remove it. No location permission, account or key is needed.

## Make it yours

Ask your agent to show Fahrenheit, compare overnight lows or add a second city.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
