# Ready for the Steam store page

Nothing here is published. When we have our own Steam ID, the texts are pasted into Steam's forms and the pictures uploaded.
Why each is as it is, and what is still to decide: [store-page.md](../store-page.md).

`python tools/store_check.py` says which pictures are missing or the wrong size.

- `1-short-description.txt`, `2-about-this-game.txt` (Steam's own marks for bold and lists), `3-tags.txt`, `4-ai-disclosure.txt`
- Pictures, once the name is settled: `header`, `small_capsule`, `main_capsule`, `vertical_capsule`, `library_capsule`,
  `library_header`, `library_hero`, `library_logo`, `app_icon`, `shortcut_icon`

## Screenshots (Sean takes these)

Highest quality, full screen, at least 1920 x 1080 and 16:9, nothing painted on top. At least five:

| Name | What |
|---|---|
| `screenshot_1` | Castle: a faceoff at centre ice, all six in view |
| `screenshot_2` | A slap shot as it leaves, the power bar at its peak |
| `screenshot_3` | A big check landing (no flying head) |
| `screenshot_4` | Tavern: a scramble before the net |
| `screenshot_5` | Elven galleries: ice or roots across the rink |
| `screenshot_6` | Four on one screen |
| `screenshot_7` | The camp: three cards by the fire |
| `screenshot_8` | The compendium, on the Dragon-Knight |

Big files: keep the trailer and the full-size screenshots out of the repo (it is public and keeps every version for good). Put
them in a folder of your own with these names and run `python tools/store_check.py <that folder>`.
