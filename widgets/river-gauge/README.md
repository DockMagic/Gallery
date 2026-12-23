# River Gauge

Watch daily river flow near a town with a painted survey post and a four-week flow chart.

![River Gauge tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![River Gauge popup](images/popup.webp)

## What it does

Compare today’s modelled discharge with yesterday’s and watch for your own alert threshold. This is a model estimate, not a depth measurement or an official warning. Follow local flood alerts for safety.

## On the Dock

Water wraps around a capped olive and white post. Its graduations run from zero to the chart maximum. A narrow band marks your alert line. The arrow badge shows rising, steady or falling flow. A rust-red tile warns when today’s estimate reaches your line. A circled exclamation mark flags stale or unavailable data.

## In the popup

Search for a town and choose a match. Select **Change place** to search again. Hover over the chart for daily flow in cubic metres per second across the past 14 days, today and the next 14 days, all in UTC. The rust-coloured dot marks the highest forecast day. The scale shows the midpoint, and an ALERT label marks your dashed line.

Enter an alert line in m³/s or choose Clear to switch it off. Changing places clears the line.

## Motion

When the level changes, the water eases up or down, glides just past the new mark and gently settles back. The ripples and level changes share the same eight frames per second. Motion pauses when the Dock is hidden. With Reduce Motion on, the water stays still and level changes appear instantly.

## Data and permissions

Network access sends your town search to a [place lookup service](https://open-meteo.com/en/docs/geocoding-api) and the selected town’s coordinates to a [free flood model service](https://open-meteo.com/en/docs/flood-api). The model may pick a nearby river. No account, key or device location is needed.

The widget saves your search, place, alert line and latest readings locally. It requests updates every six hours while the Dock is visible. You can also refresh from the popup.

## Make it yours

Ask your agent to add favourite towns, show cubic feet per second or give the post a different paint colour.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
