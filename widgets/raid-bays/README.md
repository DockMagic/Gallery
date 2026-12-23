# Raid Bays

Try different drive sizes and see how much studio storage survives a drive failure.

![Raid Bays tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Raid Bays popup](images/popup.webp)

## What it does

Compare RAID 0, 1, 5, 6 and 10 using the smallest drive in every bay. Wasted space includes both unused capacity on larger drives and space reserved for mirrors or parity.

## On the Dock

See usable space and failure tolerance. After a pull, larger tiles show how many more drives can fail. “0 spare” means one more failure loses the array. In RAID 10, “Partner critical” means losing the other drive in that pair loses the array.

On the smallest side tiles, up to six coloured bars show individual bays. A pulled drive leaves a shorter bar lower in its slot.

## In the popup

Drag a size into the rack, click a preset or enter a custom size in TB. Click an installed size to edit or delete it. The Simulation column shows what each level could still survive. Select a row for the Dock. In RAID 10, brackets mark mirror pairs. Try pulling one drive from each pair, then both from the same pair.

## Motion

Pull a tray and it slides out in 0.3 seconds. On the Dock and in the popup, the lights then change one bay at a time, 120 milliseconds apart. Pulled drives turn red. The other drives turn amber if the array survives or red if data is lost.

In RAID 10, only the affected pair changes. A surviving partner turns amber, and both drives turn red if the pair fails. Healthy drives stay mint. Reduce Motion makes the changes instant.

## Data and permissions

No permissions required. The plan and draft stay on your Mac. This offline simulator never touches real disks. RAID is not a backup.

## Make it yours

Ask your agent for different preset sizes, a cost per usable TB or a comparison of two saved plans.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
