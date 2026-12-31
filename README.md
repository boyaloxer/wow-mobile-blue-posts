# WoW Mobile: Blue Posts

What Blizzard writes about WoW Forever, in the game. An app for [WoW Mobile](https://github.com/boyaloxer/wow-mobile), in World of Warcraft: Forever.

- **All of it.** Hotfixes, news and replies, with the full text and not only a headline.
- **For your class.** Posts with changes for your class are marked, and one click takes you to them.
- **While you play.** New posts can come in by themselves, with a notification.
- **Copy link.** To read or answer on the forum.

## Install

1. Install [WoW Mobile](https://github.com/boyaloxer/wow-mobile).
2. Press **Code**, then **Download ZIP**. Put the folder from it in `World of Warcraft/_forever_/Interface/AddOns` and rename it to `WoWMobile_BluePosts`.
3. Get the [Charging Dock (WoW Mobile Companion App)](https://github.com/boyaloxer/wow-mobile-charging-dock), version 0.27 or newer. An addon can't go online,
   so this small program for Windows and Mac brings the posts. **[Download the latest release](https://github.com/boyaloxer/wow-mobile-charging-dock/releases/latest)**
   (the dock runs on a Mac, but Blue Posts has not been tried there yet).
4. Open the dock, wait a minute, then start the game.

There is no key to add and nothing to set up.

## How new posts arrive

The dock looks every minute. In the game, opening Blue Posts brings in what is new, and it also looks by itself every 10 minutes and tells you. The game
reads each file only once, so that works up to 20 times; a `/reload` starts the count again. **Update** looks right away. This needs version 0.27 of the
dock: with an older one, new posts come in up to three times.

## Where the posts are from

From Blizzard's own [World of Warcraft forum](https://us.forums.blizzard.com/en/wow). The feed of [WoW Forever Info](https://wowforeverinfo.com/blue-tracker/)
helps to find replies deep inside a topic, and Blizzard's news pages, which are shown as a short summary with a link. The posts are Blizzard's, and this app isn't made or
endorsed by Blizzard.

## For developers

`python3 tools/test.py` runs the app in a simulated game. It needs [wow-mobile](https://github.com/boyaloxer/wow-mobile) in the folder beside this one.
`BluePosts.lua` describes the file the app reads.

## License

Copyright (C) 2026 boyaloxer. Free software under the [GPL-2.0-only](LICENSE).

Forks are welcome. The license asks you to keep the copyright notices, say what you changed, and share your version's source under the same license.
Please also link back here and give your version a name and an icon of its own, so nobody mistakes it for this one.
