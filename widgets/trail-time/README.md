# Trail Time

Plan a hike and see when to turn back to leave daylight in reserve.

![Trail Time tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Trail Time popup](images/popup.webp)

## What it does

Naismith’s rule adds an hour per 5 km and an hour per 600 m climbed. Your pace factor scales walking time, then rests are added. The turn-back time splits the time between departure and sunset equally after reserving your safety margin.

## On the Dock

Read your estimated arrival beside a contour sketch. The full tile also shows when to turn. Red means you’ll cut into your margin or arrive after sunset. A +1d marker means the following day.

## In the popup

Add legs for the whole walk, including the return. Enter start and sunset in 24-hour time and select next-day sunset if needed. Adjust rest, margin and pace. A factor of 1.2 adds 20% to walking time.

The strip below the map plots cumulative climb against distance, marks leg boundaries and shows total metres climbed and kilometres walked. The map is illustrative. Allow extra time for rough terrain and changing conditions.

## Motion

When you edit the legs, the dotted trail draws one leg at a time, pausing at each waypoint. Longer legs get more of the trail. A rust flag drops into place at the finish. Reduce Motion shows the finished route and flag immediately.

## Data and permissions

None required. Your plan saves locally as you type and works offline.

## Make it yours

Ask your agent for miles and feet, named waypoints or a separate pace for the return.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
