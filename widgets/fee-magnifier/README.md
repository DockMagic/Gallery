# Fee Magnifier

Compare up to three money transfer offers and see what each one costs in your own currency.

![Fee Magnifier tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Fee Magnifier popup](images/popup.webp)

## What it does

See how much your family would receive at the daily European Central Bank reference rate and at each offered rate. The glass picks out the hidden markup. Small differences are normal because the reference is daily.

## On the Dock

Choose your sending and receiving currencies once. The tile remembers the pair and shows its latest reference rate, even while you review an older offer. During a refresh or outage, the tile keeps the last rate for that pair and marks it as cached or offline. The smallest side tile uses a clock or crossed-out Wi-Fi symbol. Open the popup for the full date.

## In the popup

Enter the amount and each offer’s rate. Leave a flat fee blank if it’s zero. Choose whether fees are paid on top or deducted from the amount. Click a payout for the cost breakdown.

Click the pencil to name an offer. If the rate differs from the reference by more than 20%, the slip flags the gap and keeps the payout and cost visible. If reversing the rate brings it within 20%, the slip shows Invert rate instead. Check the currency direction before using it.

Pick an offer date with the calendar. Save the comparison to keep the published rate with it. Open Saved to review, edit or delete it.

## Motion

The brass magnifying glass travels between offers and enlarges the print beneath it. On the Dock it moves across the currency slip when you hover or a new rate arrives. Reduce Motion switches off the travel.

## Data and permissions

Network access to Frankfurter is used for the currency pair and, when needed, the lookup date. Amounts, fees, offer names and saved comparisons stay on your Mac. No account is needed. If the connection drops, the popup labels the last available rate and its date.

## Make it yours

Ask your agent to highlight the lowest total cost, add a favourite pair shortcut or switch the brass finish to silver.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
