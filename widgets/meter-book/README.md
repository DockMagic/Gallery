# Meter Book

Keep a local reading book for each property and see what your electricity might cost this month.

![Meter Book tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Meter Book popup](images/popup.webp)

## What it does

Meter Book divides the change between the last two readings by the days between them. It estimates a full month using that daily average, your current unit price and a daily standing charge.

## On the Dock

The selected property’s electricity use appears in kWh per day. Full tiles also show the estimated monthly cost. A warning marks a reading due a calendar month after the last one.

## In the popup

Name a property and enter whole readings for electricity in kWh or gas and water in cubic metres. Enter prices in pounds per displayed unit and per day. For a meter that passed zero, select **Rolled over?** and choose the number of digits.

Gold bars show monthly use and pale bars show the same months a year earlier. Usage is spread evenly between readings. A dash means the dates lack coverage. The current month and its comparison run to the same point in the month. Page back to see complete months.

Use **Remind at 9 am** for each property and meter. The next reading falls one calendar month after the latest entry. Saving a new reading updates the reminder. Removing a property or its last remaining reading cancels it.

## Motion

Save a reading to see the black drums roll and the aluminium disc spin. Its red mark circles three times and slows to a stop in eight tenths of a second. Reduce Motion switches them instantly.

## Data and permissions

Meter Book requests notification access for reading reminders at 9 am local time. You can still see due dates in the widget without it. Readings, rates and drafts stay in local DockMagic storage.

## Make it yours

Ask your agent for another currency, a different reminder schedule or a lighter wood finish.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
