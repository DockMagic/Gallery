# Sky Traffic

Watch nearby aircraft cross an amber radar scope and collect the countries you spot.

![Sky Traffic tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Sky Traffic popup](images/popup.webp)

## What it does

Choose a town and a radius from 1 to 150 km. Sky Traffic counts airborne aircraft with recent positions inside that circle. Coverage varies by area.

## On the Dock

The sweep lights up nearby aircraft as dots beside the count. A pin or “Town” invites you to set up. A clock, “Saved” or “Limit” marks an older count.

## In the popup

Search for your town, choose a match and set the radius at the top. Sort by closest or highest. Click an arrow or a row to follow a plane and see its trail. Click again to stop.

Each row shows a callsign or aircraft code, distance, altitude in feet, speed in km/h and registration country. The feed doesn’t give a destination. Open the logbook to see when you last spotted each country.

## Motion

The beam circles every ten seconds. Arrows estimate travel for up to a minute from the last position. A dot means the track is unknown. Animation pauses when the Dock is hidden or Reduce Motion is on.

## Data and permissions

Network access sends your town search to a [place lookup service](https://open-meteo.com/en/docs/geocoding-api) and the surrounding search area to an [anonymous aircraft feed](https://openskynetwork.github.io/opensky-api/rest.html). No device location, account or key is needed. Settings, search drafts, recent reports, trails and the logbook stay on your Mac.

With automatic refresh enabled and the Dock visible, traffic updates every minute while open and every ten minutes otherwise. If the shared daily limit is reached, the last report stays visible with its age and scanning pauses for an hour.

## Make it yours

Ask your agent for nautical miles and knots, a slower sweep or a logbook sorted by first sighting.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
