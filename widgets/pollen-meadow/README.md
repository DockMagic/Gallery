# Pollen Meadow

A tiny watercolour meadow shows which pollen is highest in your European city today.

![Pollen Meadow tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Pollen Meadow popup](images/popup.webp)

## What it does

Grass, birch and weeds bloom with the day’s highest hourly forecast. Weeds combine mugwort and ragweed in each hour.

## On the Dock

The word shows the highest level among your ticked plants. At the smallest size, just the leading plant and its level appear.

## In the popup

Enter a city and choose Find. Tick the plants you want to track. All three stay visible in the five-day outlook, where one to four flowers mean None, Low, Medium and High. A dash means no forecast. Later days may have only a few hours of data.

## Motion

Plants sway gently and a few specks drift up at High. Motion pauses when the Dock hides or Reduce Motion is on.

## Data and permissions

Network access sends your city name for lookup and city coordinates for forecasts every three hours. Your ticks stay local. No device location, account or key is needed. The levels are a simple display scale, not a personal allergy prediction.

Forecasts use [Open-Meteo](https://open-meteo.com/en/docs/air-quality-api) and CAMS European air quality data. City names come from GeoNames.

## Make it yours

Ask your agent for a dusk palette, separate weed forecasts or different level cutoffs.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
