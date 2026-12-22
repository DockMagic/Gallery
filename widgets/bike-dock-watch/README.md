# Bike Dock Watch

Check for a bike before leaving home and an empty slot before riding back.

![Bike Dock Watch tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Bike Dock Watch popup](images/popup.webp)

## What it does

Watch a few stations in one city and get a morning alert when bikes run low. With automatic refresh enabled, it checks every two minutes while the Dock is visible.

## On the Dock

The starred station’s bike count sits to the left of the wheel and empty slots to the right. The smallest side tile keeps just the wheel and bike count. Old readings are marked.

## In the popup

Search for your city or network. Pick a dot to bring its station to the top, then click the row to save it. Click again to remove it. Teal blocks are bikes and tomato outlines are open slots.

Star your main station. For a morning alert, choose a saved station, set the minimum and switch the alert on. It checks from 5 AM to noon in your local time.

## Motion

Slots lift, land and settle with a little clunk when counts change. They stay still between updates and respect Reduce Motion.

## Data and permissions

Network access fetches public station data from [citybik.es](https://citybik.es/). The source link opens on click. Notifications are optional. Your choices stay on your Mac. No account, key or location access is needed.

## Make it yours

Ask your agent for weekday-only alerts, an evening reminder for empty slots, or a different pair of ink colors.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
