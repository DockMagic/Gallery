# Parcel Weight

Weigh a public package before adding it to your project and compare its unpacked size with another release.

![Parcel Weight tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Parcel Weight popup](images/popup.webp)

## What it does

Looks up the latest release and shows the package’s own unpacked size, excluding everything it pulls in. One kilobyte is 1,000 bytes.

## On the Dock

The brass scale shows the last size weighed. Larger tiles include the package name. An empty scale invites you to try express.

## In the popup

Enter a name and press Return. The next lookup goes to the opposite pan, or you can select either pan yourself. Each ticket lists the version, file count, direct dependency count, licence and any deprecation note. Select a recent package to reuse its saved result.

## Motion

The pans tip toward the heavier package and settle. With Reduce Motion on, they move straight to the final position.

## Data and permissions

Network access to registry.npmjs.org lets you look up public releases on demand. No account is needed. The two pans, draft and six most recent distinct packages stay on your Mac.

## Make it yours

Ask your agent for a different enamel colour, a longer history or a warning when a package exceeds your size budget.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
