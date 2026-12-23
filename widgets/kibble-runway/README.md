# Kibble Runway

See how many days of dog food are left and when to order your next bag.

![Kibble Runway tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Kibble Runway popup](images/popup.webp)

## What it does

Adds up each animal’s daily portion and counts down in full days. Your delivery time moves the reorder date earlier.

## On the Dock

The cutaway paper sack shows how full the bag is. Small side tiles use a solid fill for easier reading. Three days before the reorder date, the tile turns amber and says “Order soon.” From the reorder date onward, it turns rust and says “Order now.” The smallest side tiles shorten these to “Soon” and “Order.”

## In the popup

Add a bag in kilograms, pick its opening date and enter daily portions in grams. Weigh or estimate what’s left to correct the count. A decrease since opening or the previous weigh-in sets the daily rate. Finish a bag to keep its price per kilogram for comparison.

## Motion

Pellets drop each day and a scoop dips when you change a weigh-in. Reduce Motion keeps both still.

## Data and permissions

Bags and drafts stay on this Mac and work offline. Notifications let you get a 9 AM reorder reminder. The widget checks at startup and each new day. If the order is more than 30 days away, keep the widget running or reopen it within that window. Reopening keeps an existing reminder in place. You can turn reminders off in the popup.

## Make it yours

Ask your agent for a different sack color, a reserve of extra days, or a choice of reminder time.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
