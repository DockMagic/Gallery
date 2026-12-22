# Receipt List

Print tasks on a little thermal receipt, stamp them done, and tear away the finished lines.

![Receipt List tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Receipt List popup](images/popup.webp)

## What it does

Keep one checklist with running totals for done and remaining tasks. Copy the whole list as plain text with checkboxes.

## On the Dock

The curl of paper shows how many tasks are left. Larger tiles also show the first unfinished task. When the list is empty, compact and side tiles say **Add** where space allows. Click the tile to enter your first task. Counts above 999 appear as 999+ on the tile.

## In the popup

Type a task and press Return. Click a line to stamp it, or click again to undo the stamp. **Tear done** removes all stamped lines permanently. Scroll through longer receipts while the totals stay in view.

## Motion

New lines slide into place, stamps spring down, and finished strips tilt and peel away. The printer rests between actions and respects Reduce Motion for these effects.

## Data and permissions

No extra permissions. Tasks, stamps, and unfinished typing stay in local storage. **Copy list** writes to the clipboard only when clicked.

## Make it yours

Ask your agent for a blue ink stamp, a wider receipt, or a separate list for errands.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
