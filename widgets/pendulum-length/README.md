# Swing Lab

Time ten full swings of a pendulum and estimate gravity from one trial or a whole set.

![Swing Lab tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Swing Lab popup](images/popup.webp)

## What it does

Swing Lab divides the elapsed time by ten to find the period. It calculates gravity from the period and length, then shows the absolute percentage difference from 9.81 m/s².

## On the Dock

A brass pendulum hangs over squared paper beside your latest gravity estimate. Open Swing Lab to start your first trial.

## In the popup

Measure from the pivot to the centre of the bob. Enter 1–1000 cm, release at a small angle and tap Start timing. Stop on the tenth return to the starting side, within ten minutes.

Try different lengths to plot period squared against length in metres. A positive best-fit slope gives a second gravity estimate. Scroll through the trials, edit a measurement, confirm a removal or copy the table as CSV. Edit fields show two decimals and keep the full precision of unchanged measurements.

## Motion

Enter a length to see three swings on the Dock and in the notebook. The last swing tapers off. During timing, the pendulum keeps swinging at the ideal period for your length. It settles when timing ends. With Reduce Motion on, the pendulum stays still and the popup shows “Timing” while the stopwatch continues to measure your trial.

## Data and permissions

Trials, drafts and the timer stay on your Mac. No network or special permissions are needed. Copy CSV writes to the clipboard only when you ask.

## Make it yours

Ask for a choice of swing counts, uncertainty bars or a dark graph-paper theme.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
