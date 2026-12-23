# Tube Lines

Check your London Tube commute before you leave with a white enamel platform sign on your Dock.

![Tube Lines tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Tube Lines popup](images/popup.webp)

## What it does

Tick the lines you use. Tube Lines shows the worst service on your journey and keeps the last report if the connection drops.

## On the Dock

Each line has a coloured bar. A gap means disruption, and the sign spells out the status. If space runs out, the worst line stays visible. A plus count shows how many more are in the popup. On the smallest side tiles, the age of a saved report takes the place of that count.

## In the popup

Read each line’s status, any reasons supplied and the last update in London time. Use the arrows to reorder your journey or **Edit lines** to change it. **Undo** restores the last line you unticked.

## Motion

When a disruption starts, the bar splits once. The two pieces slide apart in half a second and stay apart until service recovers. Reduce Motion shows the gap immediately.

## Data and permissions

Network access to api.tfl.gov.uk reads the public Tube status feed. Powered by TfL Open Data. No account or key is needed. The full feed is requested together, so your choices stay on your Mac with the last report. When a report gets old or you go offline, its age appears on the Dock and in the popup. On short side tiles, an amber “13m” means the report is 13 minutes old.

## Make it yours

Ask your agent for a return journey in reverse order, a larger type option or a different enamel border.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
