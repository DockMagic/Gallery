# Breathe Outside

Check your city’s air before a run and find the cleanest two hours ahead.

![Breathe Outside tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Breathe Outside popup](images/popup.webp)

## What it does

Enter a city name and pick the right match. The widget shows the current US Air Quality Index (AQI) and a short running tip.

## On the Dock

Pale glass grows hazier as pollution rises. A low paper label shows the AQI number and, at larger sizes, a short rating.

## In the popup

Compare PM2.5, PM10, ozone and nitrogen dioxide on a wooden specimen shelf. Hover over the 24-hour forecast card for readings in city time. The underlined pair has the lowest peak AQI, with ties settled by average, then earliest start. The handwritten card below shows that window and its peak AQI. Even that window can have poor air.

## Motion

Specks drift down and settle. Dirtier air brings more specks. Motion pauses when the Dock hides or Reduce Motion is on.

## Data and permissions

Network access sends your city search and the chosen city’s coordinates to the free lookup and forecast services. Allow 30-minute refreshes to keep the model estimates current. Your city, search draft and last report stay saved locally. No device location, account or key is needed.

Air quality estimates from [CAMS ENSEMBLE via Open-Meteo](https://open-meteo.com/en/docs/air-quality-api). City search uses [GeoNames via Open-Meteo](https://open-meteo.com/en/docs/geocoding-api).

## Make it yours

Ask your agent to show only daylight running windows, add a second city or swap the brass lids for corks.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
