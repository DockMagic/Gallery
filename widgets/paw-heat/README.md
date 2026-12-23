# Paw Heat

Paw Heat estimates when pavement may be hot for your dog and finds the next cooler hour in your town.

![Paw Heat tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Paw Heat popup](images/popup.webp)

## What it does

An hour gets a **Careful** mark when air temperature and sunshine both reach your thresholds. The starting values are 25°C and 500 W/m². The sunshine setting is a rule of thumb.

Pavement can stay hot after the air cools. If you can’t hold the back of your hand on it for seven seconds, it’s too hot for paws.

## On the Dock

A little dog stands on a street in sun or shade. On small tiles, **Hot?** flags a Careful hour and **Test** reminds you to check the pavement. Larger tiles also show the first later hour with cooler air that falls outside the Careful rule. A **+1** beside the time means tomorrow.

## In the popup

Search for a town, then drag across today or tomorrow to check the air temperature and sunshine in local time. Tap the cooler hour to jump there or choose **Now** to return. Use the plus and minus buttons to adjust either threshold. Select the town name to change or remove it.

## Motion

Scrub the hours to move the sun across the street and stretch the shadows on both the tile and the popup. With Reduce Motion, the scene changes instantly.

## Data and permissions

Network access lets Open-Meteo look up your town by name and fetch the forecast using its coordinates. Town results use GeoNames. No account or device location is needed. Paw Heat saves your search, town, settings and latest forecast locally and flags old data.

## Make it yours

Ask your agent to draw your dog’s coat markings, add Fahrenheit, or highlight your usual walking hours.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
