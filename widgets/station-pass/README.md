# Station Tracker

Follow the International Space Station on a glowing green globe and celebrate when it passes near home.

![Station Tracker tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Station Tracker popup](images/popup.webp)

## What it does

See what’s beneath the station and trace the last 18 minutes of its orbit. If the signal drops, the tracker marks the last reading with its age.

## On the Dock

A pulsing dot marks the station on a wireframe globe. Larger tiles name the country or ocean below, using country codes for longer names. At the smallest size, only the dot remains.

## In the popup

Drag the globe to explore, then choose **Recenter** to follow the station again. Check its speed, altitude and sunlight or shadow.

Type a home city or enter latitude and longitude. A gold diamond marks home. When the point beneath the station comes within 1,000 km, look for a little burst of gold.

## Motion

Flick the globe and it eases to a stop in about a second and a half. Touch it to stop the spin or choose **Recenter** to follow the station. With Reduce Motion on, the globe stops as soon as you let go.

The marker pulses gently and older positions fade like radar echoes. The pulse pauses when the Dock is hidden or Reduce Motion is on.

## Data and permissions

Network access lets the tracker fetch public station readings and country codes. With automatic updates enabled and the Dock visible, it checks every 30 seconds while open and about every three minutes otherwise. Ocean labels are approximate.

City search works offline. Your home selection, search draft and last reading stay on your Mac. No location permission, account or API key is needed.

## Make it yours

Ask your agent to switch to miles, change the close-pass distance or give the globe an amber glow.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
