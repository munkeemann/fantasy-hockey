# Collecting play logs properly (#555)

For Sean and Max. The game's side is built and tested; **where the logs go is still to be decided by you**, because every
option needs an account somebody owns.

## Today

A player who says yes sends each match's log to a Discord channel by a webhook. The webhook's address is packed into every
build. It can only write to that one channel, but anybody who takes the game apart could use it to fill the channel, and the
only cure is to replace it. That is fine among friends and not for a game on sale.

## What is built now

- **The game can send to a service of our own instead.** Put `collector https://...` in the build's address file (the same
  GitHub secret as now) and it does; with a webhook's address nothing changes. The address is then no secret: the service
  takes match logs and nothing else, checks each one, limits how many, and never shows anybody what it holds.
- **Only your own controls leave your PC.** An online match's log is kept by its host and has everybody's controls in it.
  Before, a host who said yes sent the others' too, though they had never been asked. Those lines now stay on the host's PC
  (positions, goals and other match events still go, with no names).
- **The question says "game settings" too**, since those were always in the log.
- A log that waited over 30 days is dropped instead of sent. If the service answers "closed", the game empties its queue.
- `tools/log_collector.py` is a small working collector to test with; `--check` sends real files through the game's own code.
  It shows what the real one must do: name, size, contents, a limit per install and per day, no list, no reading back.

## Where they could go

| Way | Cost | For | Against |
|---|---|---|---|
| Stay on Discord | none | nothing to do | the address is in every build; Discord holds the players' data |
| **A small Cloudflare Worker and its storage** (recommended) | none at our size | no server to look after, takes the files straight in, old ones can be deleted by a rule | an account; about a day to write and try |
| A rented server | a few dollars a month | full control | somebody has to keep it patched and running |
| A ready-made game analytics service | free to start, then by use | charts at once | built for events, not whole match logs; another company in the privacy policy |

Checked 26 Dec 2026: the free plan allows [100,000 requests a day](https://developers.cloudflare.com/workers/platform/limits/)
and the storage has [10 GB free](https://developers.cloudflare.com/r2/pricing/). A match is a few hundred KB, so 10 GB is
very roughly 30,000 matches; deleting after 90 days keeps it there for a long while. The free plan gives each request only
10 ms of computing, so checking a file's inside may have to happen when we download it instead of as it arrives.

## To decide

1. **Where they go.** Recommended: the Cloudflare one, in an account you both can get into.
2. **How long to keep them.** Recommended: 90 days.
3. **When Discord stops.** Recommended: before strangers can buy the game. Then delete the webhook; older builds' uploads
   just fail quietly.
4. **Deleting on request.** Each install has a random code in `install_id.txt` in the game's data folder, and its first 8
   characters are in each file's name. That is enough to find somebody's logs. Showing the code in Settings would make it easy.

## Then, to finish (about a day)

Write the Worker to do what `tools/log_collector.py` does, point `tools/fetch_logs.py` at the storage, put the new address in
the GitHub secret, send one match from a real build, then delete the webhook. Finish the privacy policy (its draft is beside
this file) and link it from the question and the store page.
