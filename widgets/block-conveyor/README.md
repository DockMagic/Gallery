# Block Conveyor

Watch Bitcoin transactions move from the waiting queue to freshly mined blocks on a miniature factory belt.

![Block Conveyor tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Block Conveyor popup](images/popup.webp)

## What it does

Follow the latest blocks, compare fee estimates and see how close the network is to its next difficulty adjustment.

## On the Dock

The gold number is the normal fee in satoshis per virtual byte (sat/vB). The smallest tiles give the number priority over the crate. Click to see the details.

## In the popup

Read the belt from left to right. Up to two waiting crates show median fees, from cool blue to amber to coral as fees rise. Three mint crates show block height, transaction count and age, newest first.

Compare slow, normal and fast fees below the belt. The bar tracks progress toward the next difficulty change, with an estimated time and a count of blocks left.

## Motion

When a refresh finds a new block, the press stamps the crate, tape seals it and the belt rolls forward. The belt rests between blocks and respects Reduce Motion.

## Data and permissions

Network access lets the widget check free public data from mempool.space every minute while the Dock is visible. No account, API key or personal data is needed. If a check fails, the last reading stays available locally with its age in the popup.

## Make it yours

Ask your agent to put the fast fee on the tile, swap the crate colours or show the estimated adjustment date alongside the countdown.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
