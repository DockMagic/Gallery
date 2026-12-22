# Sea Dip

A little swimmer shows how the sea near your favourite beach feels by your own standards.

![Sea Dip tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Sea Dip popup](images/popup.webp)

## What it does

Check the sea surface temperature and see whether it’s Brr, Nice or Lovely. You decide where each mood starts.

## On the Dock

The badge shows whole degrees Celsius. Larger badges add the swimmer and a mood. An orange stripe marks a saved reading that may be out of date.

## In the popup

Find a coastal town and choose the right match. See current water and air temperatures, wave height and a week of sea temperatures at local noon. Use the plus and minus buttons to change your limits.

## Motion

The swimmer bobs with the waves and gives a little shiver in cold water. Motion pauses when the Dock hides or Reduce Motion is on.

## Data and permissions

Network access lets the free [Open-Meteo](https://open-meteo.com/en/docs/marine-weather-api) services look up your town and fetch forecasts using its coordinates every three hours. No account, key or device location is needed. Your search, selection, limits and latest report are saved locally.

Marine estimates use nearby model data, including [Copernicus Marine](https://marine.copernicus.eu/). Town lookup uses [GeoNames](https://www.geonames.org/). Conditions at the shore can differ.

## Make it yours

Ask your agent for Fahrenheit, a different swim cap colour or a shortcut to switch between favourite beaches.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
