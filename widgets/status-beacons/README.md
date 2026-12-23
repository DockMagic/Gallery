# Status Beacons

A little lighthouse watches your public status pages and sweeps red when a service reports trouble.

![Status Beacons tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Status Beacons popup](images/popup.webp)

## What it does

Pages are checked every five minutes while the Dock is visible. The first reading is quiet. Only a change in service state triggers an alert.

## On the Dock

Green means all clear. Red flags trouble. Amber marks maintenance or a reading that needs checking. Blue means the watch is empty or starting up.

## In the popup

Paste a public status page address and choose Add. Each buoy shows the service state, open incidents and latest available update. Choose **Copy address** to copy the full HTTPS address. The button briefly says **Copied**. Use the cross to remove a buoy. When your Mac is offline, the last readings stay visible with their check times.

## Motion

Buoys bob gently on the night sea. When a service reports trouble, its buoy turns red and rocks faster and farther, and the lighthouse beam sweeps slowly in red. Motion pauses when the Dock is hidden or Reduce Motion is on.

## Data and permissions

Use free HTTPS pages that offer a public v2 summary at /api/v2/summary.json. No account or key is needed. Allow each host for checks and notifications for changes. Copying an address needs no extra permission. Addresses, drafts and recent readings stay in local storage. If your list can’t be read, saving pauses until **Try again** succeeds.

## Make it yours

Ask your agent to give buoys nicknames, sort troubled services first or paint the lighthouse in sunset colors.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
