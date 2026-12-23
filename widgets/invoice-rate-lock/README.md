# Rate Lock

Track how exchange rates change the value of your invoices between billing and payment.

![Rate Lock tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Rate Lock popup](images/popup.webp)

## What it does

Rate Lock compares each invoice’s value on its issue date with its value at the latest published rate. On weekends and holidays it shows which earlier rate it used.

## On the Dock

The signed amount is the net change on open invoices in the selected home currency. When space is tight, a gain of €1,450 appears as +€1.45k or, on the narrowest tiles, +€1.5k. Open the book for the full amount. Choose an open invoice in another home currency to see that total separately.

The large tile shows the ECB publication date. A successful check keeps the usual labels even if the latest rate is from Friday. The tile shows the rate’s age when a refresh fails or the rates haven’t been checked today.

## In the popup

Add the amount, currencies and issue date. Pick a draft to see its rate history, edit it or delete it. Record a payment date to use the ECB reference rate, or enter the amount credited to see the actual gain or loss. The bank rate is that credit divided by the invoice amount. Paid drafts stay in their own list and can be reopened.

## Motion

Paper slides into the book and the rate line draws across it. When the issue rate first arrives, the padlock’s shackle drops and clicks shut on the draft and the Dock tile. It stays closed on later checks. A stamp inks the paid seal, and deleted drafts tear along the perforation. With Reduce Motion, the lock closes immediately and the other effects are skipped.

## Data and permissions

Network access to Frankfurter retrieves European Central Bank reference rates by date and currency. Your bank may use a different rate. Amounts and payment details stay in local storage. No account or key is needed. Saved rates remain available offline.

## Make it yours

Ask your agent for a different binding colour, a favourite currency pair or a monthly summary of paid drafts.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
