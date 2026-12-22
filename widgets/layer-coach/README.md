# Layer Coach

A little paper figure shows you what to wear for the weather in your city.

![Layer Coach tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Layer Coach popup](images/popup.webp)

## What it does

Choose your city once. Layer Coach checks the weather hourly and picks clothes using the feels-like temperature.

## On the Dock

See the current temperature in Celsius beside a cutout in a striped T-shirt, sweater or coat. The smallest side tiles show just the temperature.

## In the popup

Compare outfits for 8 AM, 2 PM and 7 PM in your city and get a quick packing tip. Move the slider toward “I run cold” for warmer layers or “I run hot” for lighter ones.

## Motion

When you open the popup, the top drops in first. A scarf, hat or sunglasses follow as needed, each with a little paper flap. Only new pieces move when the outfit changes. Everything stays still with Reduce Motion.

## Data and permissions

Network access lets [Open-Meteo](https://open-meteo.com/) look up your city by name and return weather for its coordinates. City search uses [GeoNames](https://www.geonames.org/) data. Your choice, comfort setting and last forecast stay on your Mac. No device location, account or key is needed.

## Make it yours

Ask your agent for Fahrenheit, different commute times or a wardrobe in your favorite colors.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
