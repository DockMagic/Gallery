# Hash Prints

Turn text or a chosen file into three ink patterns and check a checksum on a manila evidence card.

![Hash Prints tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Hash Prints popup](images/popup.webp)

## What it does

Calculate MD5, SHA-1 and SHA-256 together. Patterns help you spot differences by eye. The comparison checks every digit.

## On the Dock

See the last compared print with a check or cross. A question mark means the SHA-256 print is still unchecked. Larger tiles add words.

## In the popup

Enter text and choose **Hash text**, or use **Pick file**. Copy any hash with the button beside it. Paste a hexadecimal checksum to see **✓ Match** or **✕ Mismatch**. Its length selects the algorithm.

## Motion

A light sweeps over the prints during a scan. The card rests between checks and respects reduced motion.

## Data and permissions

File access lets the widget read the file you choose. Everything runs locally. It saves the last hashes, input type, byte count and comparison status. Source text, filenames, file contents and the pasted checksum stay out of storage. **Clear** removes the result and drafts.

## Make it yours

Ask your agent for blue ink, a different print pattern or a button to copy all three hashes together.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
