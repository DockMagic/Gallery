# VAT Stamp

Check a client’s VAT number with VIES and keep a dated stamp for your records.

![VAT Stamp tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![VAT Stamp popup](images/popup.webp)

## What it does

Choose the issuing country and enter the number. VAT Stamp removes spaces and a repeated country prefix. A service outage gets a grey stamp, so you know to try again.

## On the Dock

The latest check appears in green for valid, red for invalid or grey for no verdict. Tiny side stamps pair the country prefix with a result symbol.

## In the popup

See the registered name and address when available. Recheck or edit a client, browse earlier stamps, or confirm deletion of a client and their history. Save CSV exports all checks with UTC timestamps. The ledger shows local time.

## Motion

The stamp comes down at an angle and squashes briefly on contact. Ink spreads around the letters and worn border, then settles over about 0.4 seconds. The Dock shows a smaller strike that fits the tile. Reduce Motion makes it instant.

## Data and permissions

Checks run only when you ask. Network access sends the country and number to the European Commission’s free VIES service. Drafts and results stay in local storage. File permission lets you choose where to save a CSV. No account needed.

## Make it yours

Ask your agent to change the paper tint, add a client search field or export one client at a time.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
