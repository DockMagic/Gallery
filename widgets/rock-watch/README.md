# Rock Watch

Count down to the next asteroid flyby in a black-and-white star atlas.

![Rock Watch tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Rock Watch popup](images/popup.webp)

## What it does

Follow the next 30 days of asteroid passes within about 19.5 Moon distances of Earth. A close pass doesn’t mean danger.

## On the Dock

The tile shows whole days remaining. Under a day, it reads <1d. At the smallest size, the countdown gets the whole tile.

## In the popup

Page through five passes at a time. Match each numbered rock to its local time, distance, speed and estimated diameter. Compare it with a bus, stadium or mountain. The rocks are enlarged so you can see them.

## Motion

A rock drifts past Earth and slowly tumbles. The chart eases into place. Motion pauses when the Dock hides and respects Reduce Motion.

## Data and permissions

Network access lets Rock Watch check the free [JPL close approach feed](https://ssd-api.jpl.nasa.gov/doc/cad.html) every six hours. It saves the last schedule locally. When diameter is unknown, it estimates size from brightness assuming 15% reflectivity. No account, key or personal information needed.

## Make it yours

Ask your agent to show hours on the last day, switch to miles per second, or highlight passes inside the Moon’s orbit.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
