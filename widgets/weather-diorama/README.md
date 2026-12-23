# Island Forecast

A tiny floating island brings your town’s weather to life, from the first ripple of rain to the glow of windows at night.

![Island Forecast tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Island Forecast popup](images/popup.webp)

## What it does

Choose a town and the island follows its weather and local time. It checks for updates every 30 minutes while the Dock is visible, if you allow automatic refresh.

## On the Dock

See the island and temperature in Celsius. The smallest side tiles give the number room by showing it alone. Open the tile to choose your first town.

## In the popup

Use the arrows to turn the island through four views. Drag across the next seven days or tap a date to jump ahead. **Now** takes you back to the current weather. If the forecast is marked **Saved**, use **Start** to return to its first reading.

Check the feels-like temperature, wind speed, humidity and chance of precipitation. Choose **Change town** to travel.

## Motion

Wind turns the sails, rain makes rings on the pond and snow gathers on the roof. The light fades as evening comes. Animation pauses when the Dock hides and respects Reduce Motion.

## Data and permissions

Network access lets [Open-Meteo](https://open-meteo.com/) look up a town by name and fetch weather for its coordinates. No device location, account or key is needed. The chosen town, viewing angle and last forecast stay on your Mac.

Weather data from [Open-Meteo](https://open-meteo.com/) and place data from [GeoNames](https://www.geonames.org/) are adapted under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The free weather service is for non-commercial use.

## Make it yours

Ask your agent for a Fahrenheit switch, a list of favourite towns or a tiny footbridge over the pond.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
