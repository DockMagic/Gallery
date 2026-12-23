# Record Telescope

Watch DNS changes on a star chart and get a notification when a record first matches the value you expect.

![Record Telescope tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Record Telescope popup](images/popup.webp)

## What it does

Enter a public hostname, choose A, AAAA, CNAME, MX, TXT or NS, and give the expected value. Any matching answer of that type counts. For MX, include the priority if it matters to you. For TXT, the widget trims surrounding whitespace unless you put the value in double quotes.

## On the Dock

The telescope shows how many records match out of the total. Gold stars mark matches. If the sky fills up, a small count shows how many more records you’re watching. Once the first answer arrives, the count stays visible during checks. If a lookup fails, the tile shows **Offline** or **Error** above the count and uses the last known answer for that record.

## In the popup

Select a star to compare answers, see the time to live in seconds, or edit or delete the watch. Use **Check now** for a fresh lookup. Other caches may still show an earlier answer.

The change log keeps the first reading and the 200 most recent changes for each record. If large answers fill the 5 MB archive, it keeps fewer changes while preserving the first and latest readings.

## Motion

A sight line sweeps the chart during a check. When a record starts matching, its star flares once on the chart and the tile. Eight rays burst to twice their steady length around a white core, then settle to a gold shine as a ring expands. Hovering tilts the telescope barrel. Reduce Motion skips the animations.

## Data and permissions

Network access sends only the hostname and record type to a free public DNS resolver. Notification access is for first matches. Expected values, drafts, answers and history stay on your Mac. Offline, you can still see the last saved answer and when it was checked. No account or key is needed.

## Make it yours

Ask your agent for a different sky palette, a filter for waiting records, or an export of the change log.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
