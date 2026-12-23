# Umbrella Verdict

One glance tells you whether to pack an umbrella for the next twelve hours.

![Umbrella Verdict tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Umbrella Verdict popup](images/popup.webp)

## What it does

You get a YES if any hour reaches a 40% chance of precipitation, starting with the current hour. Otherwise you get a NO.

## On the Dock

A coral umbrella opens for YES. A teal one folds for NO. Tiny tiles skip the lettering. An old forecast dims the tile’s verdict and adds a clock badge at every size.

## In the popup

Search for your city and pick it once. A large umbrella sits beside the answer. Twelve drops show hourly chances in city time. Bigger drops mean higher odds, and coral marks 40% or more. The first hour at 40% or above gives you an estimated start time.

## Motion

When the answer turns to YES, the umbrella springs open and three drops bounce off the canopy. It plays once, then rests. It stays still when the Dock is hidden or Reduce Motion is on.

## Data and permissions

Network access lets the free forecast service look up your city by name and check its coordinates every 30 minutes while the Dock is visible. Your city, search draft and last forecast stay saved on your Mac. No device location, account or key is needed.

## Make it yours

Ask your agent to lower the cutoff for bike rides, change the ink colors or highlight your commute hours.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
