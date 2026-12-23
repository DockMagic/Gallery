# Mail Seals

Spot domains with weak or missing mail records at a glance.

![Mail Seals tile, largest size](images/tile.webp)
![Compact size and on a side Dock](images/sizes.webp)
![Mail Seals popup](images/popup.webp)

## What it does

Mail Seals looks up MX, SPF and DMARC over public DNS. Each domain counts once if any seal is cracked or missing.

## On the Dock

The full tile shows the weak count and the three labeled seals for the domain with the most issues. Missing records break ties. Only domains that answered count. A question mark or an unchecked count flags incomplete results. Retry replaces the count only when no domain answered. Smaller tiles show the count and one sealed envelope. Open it to add your first domain or retry an unavailable lookup.

## In the popup

Add a domain and, optionally, a DKIM selector. Unchecked domains come first with a question mark. Pick one and choose Retry to check just that domain. The rest follow in order of severity, each with a seal showing its worst result. Pick a domain to edit or delete it. Open Details to read the rules and copy a record.

Green wax means a mail route, SPF with a final -all mechanism, even before a modifier, or a DMARC policy of quarantine or reject. Cracked wax flags weaker settings. Pale wax with a question mark means a check is pending or unavailable. An empty impression means the record is absent. DKIM checks for a published key separately. These checks don’t verify signatures or delivery.

## Motion

After a successful check, MX, SPF and DMARC stamp down a quarter second apart in the popup and on the full tile. Each seal drops from a shadow, squashes briefly and leaves a fading ring. Small tiles stamp once. Hover turns the wax and pressing shrinks it. Reduce Motion keeps the wax still.

## Data and permissions

Network access sends lookup names to dns.google. Domains, drafts and recent results stay in local storage. Checks run at startup and after adding or editing a domain. Choose Check all for a fresh lookup.

## Make it yours

Ask your agent to change the wax colors, group domains by client or add a filter for missing records.

## Build it yourself

Give this folder to an AI agent connected to DockMagic's MCP server and ask it to build it (`dm_build`). DockMagic compiles it on your Mac and puts it on your Dock.
