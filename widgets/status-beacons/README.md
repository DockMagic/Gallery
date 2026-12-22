# Status Beacons

A little lighthouse watches your public status pages and sweeps red when a service reports trouble.

![Status Beacons tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Status Beacons popup](images/popup.webp)

## What it does

Choose five-minute checks to follow services while the Dock is visible. The first reading is quiet. Only a change in service state triggers an alert.

## On the Dock

Green means all clear. Red flags trouble. Amber marks maintenance or a reading that needs checking. Blue means the watch is empty or starting up.

## In the popup

Paste a public status page address and choose Add. Each buoy shows the service state, open incidents and latest available update. Click a buoy to open the page, or use the cross to remove it. When your Mac is offline, the last readings stay visible with their check times.

## Motion

The red beam sweeps slowly during trouble. It rests when the Dock is hidden or reduced motion is on.

## Data and permissions

Use free HTTPS pages that offer a public v2 summary at /api/v2/summary.json. No account or key is needed. Allow each host for checks and notifications for changes. Opening pages needs link access. If blocked, the widget tries to copy the address instead. Addresses, drafts and recent readings stay in local storage.

## Make it yours

Ask your agent to give buoys nicknames, sort troubled services first or paint the lighthouse in sunset colors.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
