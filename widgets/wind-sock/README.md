# Wind Sock

Check the wind before a ride or flight with a striped windsock and a twelve-hour outlook.

![Wind Sock tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Wind Sock popup](images/popup.webp)

## What it does

Search for a city, choose km/h, mph or knots, and set your wind limit. It starts at 25 km/h.

## On the Dock

The orange and white sock points downwind, with north at the top. It droops in light air and stretches as the speed beside it climbs.

## In the popup

The compass points downwind and the text tells you where the wind comes from. If either wind or gusts exceed your limit, you’ll see **Too windy**. Otherwise, it’s **Calm** below 6 km/h and **Breezy** from there up.

Each bar shows hourly wind at 10 metres in city time. Orange bars exceed the dashed limit. Conditions at flight height can differ.

## Motion

Gusts add a gentle ripple. Motion pauses when the Dock hides or Reduce Motion is on.

## Data and permissions

Network access sends your city search and the selected city’s coordinates to free search and forecast services. No account, key or device location is needed. The widget requests updates every 15 minutes while the Dock is visible and keeps your settings and last forecast locally. Old readings are marked.

## Make it yours

Ask your agent for separate riding and flying limits, favourite cities or a second row of hourly gusts.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
