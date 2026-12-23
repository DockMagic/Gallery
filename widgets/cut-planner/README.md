# Cut Planner

Turn a parts list into a scaled shop drawing and see how many sheets or boards to buy.

![Cut Planner tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Cut Planner popup](images/popup.webp)

## What it does

Cut Planner places the largest pieces first and tries several straight, edge-to-edge cutting patterns. It leaves room for the blade and turns pieces when grain allows. Waste includes saw cuts and offcuts. Another arrangement may use fewer sheets.

## On the Dock

The tile shows how many sheets you need and a miniature of your first sheet. Cut pieces fade as you tick them off. An exclamation mark means the plan or a save needs attention.

## In the popup

Enter the sheet length, width and blade width in one unit throughout. Decimals and common fractions like 1/8 and 12 1/2 work. Choose **Add part** for each size. **Lock grain** keeps its length parallel to the sheet length.

Page through the sheets, hover over a checklist row to find its piece, and tick it off after cutting. Hatching marks offcuts. For stock over 5:1 in either direction, zigzags mark a shortened view. Use the printed dimensions for cutting.

Check the status column for excluded parts. The planner supports 150 rows and 1,000 placed pieces. **Save CSV** exports the list and cut counts.

## Motion

Pieces slide into place largest first when you open a plan, switch sheets or edit the stock, blade width or parts. The quarter-second slides overlap so the whole sheet settles in under a second. Presses and checkmarks give brief feedback. Reduce Motion shows the finished drawing and checkmarks immediately.

## Data and permissions

The list and checkmarks stay on this Mac and work offline. File saving lets you choose where to put the CSV.

## Make it yours

Ask your agent to add favorite sheet sizes, a trim allowance around the edges, or a list of offcuts worth keeping.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
