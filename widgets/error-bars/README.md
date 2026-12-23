# Replicate Lab

Compare replicates across up to six named groups in a journal-style dot plot and copy the results as a table.

![Replicate Lab tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Replicate Lab popup](images/popup.webp)

## What it does

Each group gets a count, mean, median, sample standard deviation (SD), standard error of the mean (SEM) and two-sided 95% confidence interval. SD uses n − 1, SEM is SD divided by √n, and the interval uses Student’s t with n − 1 degrees of freedom.

A teal ring marks points more than two sample SDs from the mean. Every point stays in the calculations. A single value gives a mean and median, with dashes for the unavailable statistics.

Small measurements keep extra decimal places. Scientific notation starts below 0.0001 or at 100,000 in absolute value. The copied table keeps extra precision.

## On the Dock

The tile follows the last group in the list. On small side tiles, the mean sits above the selected margin in teal. A single replicate shows “n = 1” below the mean. The miniature plot stays when both lines fit.

## In the popup

Name a group, type or paste numbers, then choose **Add group**. Use decimal points and separate measurements with spaces, commas, semicolons or line breaks. Switch between **SD**, **SEM** and **95% CI** above the plot.

Select a row to edit it or confirm its deletion. **Copy table** puts tab-separated results, both interval limits and any flagged values on the clipboard.

## Motion

Black points drop into place, then teal bars stretch out from the mean. Hover over the tile to replay the motion. Reduce Motion shows the finished plot immediately.

## Data and permissions

No permissions required. Groups, unfinished entries and the selected bar setting stay on this Mac. The widget works offline and writes to the clipboard only when you choose **Copy table**.

## Make it yours

Ask your agent to add measurement units, offer a different confidence level or let you pin a favorite group to the Dock.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
