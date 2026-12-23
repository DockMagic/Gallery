# Ghost Characters

Paste a config value to spot invisible characters and lookalike letters, then choose what to fix before you copy it.

![Ghost Characters tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Ghost Characters popup](images/popup.webp)

## What it does

Ghost Characters highlights zero-width spaces and joiners, non-breaking spaces, byte order marks, tabs, line endings, direction controls and smart quotes. It also spots common Greek and Cyrillic lookalikes mixed into Latin words.

## On the Dock

The tile starts at **Scan**. After a check, it shows **Clean** or the number of ghosts in your original text.

## In the popup

Paste up to 65536 UTF-8 bytes. Compare the character, code point and byte counts. Select any cell to see its Unicode name, code point and UTF-8 bytes, or use **Ghosts only** to skip straight to the highlights.

Open **Review fixes** to preview the result. Line breaks stay in place by default. Check one to remove it, or uncheck another fix to keep something like an emoji joiner. Copy the result whenever you’re ready. Your original stays intact.

## Motion

A violet-white beam sweeps once from left to right across the original text and grid after each check and when you reopen a result. Ghost cells glow as the beam passes, then stay lit. With Reduce Motion, they light up instantly.

## Data and permissions

No permissions required. Checks work offline and nothing is sent anywhere. The widget saves one draft and your fix choices on this device. **Clear** removes the draft.

## Make it yours

Ask your agent to group fixes by type, add a shortcut to jump to the next ghost or change the violet glow.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
