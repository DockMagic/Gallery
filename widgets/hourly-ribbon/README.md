# Hourly Ribbon

Follow the temperature through the next 24 hours on a soft silk ribbon that shifts from cool blue to warm coral.

![Hourly Ribbon tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Hourly Ribbon popup](images/popup.webp)

## What it does

Search for a city and choose °C or °F. Your city and units are remembered.

## On the Dock

Click the tile to set your city. Before setup, the smallest tile shows just the pastel ribbon.

The number shows the current temperature. The curve traces the next five hours. A ~ marks an older reading.

## In the popup

Drag along the ribbon to see the local time, temperature, feels-like temperature, wind in km/h and rain chance. Click the city name to change places.

## Motion

The ribbon unrolls from left to right when you open the forecast. A gentle ripple follows your drag and settles when you let go. Reduce Motion shows the full ribbon immediately and keeps it still.

## Data and permissions

Network access lets you search by city name and fetch forecasts using the city's coordinates. Refreshes are requested every 30 minutes while the Dock is visible. The last forecast stays saved locally. No device location, account or key is needed.

[Forecast data](https://open-meteo.com/) and [city data](https://www.geonames.org/) are used under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Temperatures are rounded and drawn as a curve.

## Make it yours

Ask your agent for sunrise markers, wind in mph or a mint-to-peach palette.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
