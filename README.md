# Jarvis

Hold Control, say what you want, and your Mac does it.

![Scenes from the Jarvis ad](images/preview.png)

*These pictures are illustrations from the ad, not screenshots.*

## Try saying

- "Volume 30", "dark mode", "open YouTube", "close all my tabs"
- "Find me a red BMW under ten grand"
- "Change my wallpaper"
- "Undo that"
- "When I say work mode, open Gmail and Spotify and turn the volume to 20"

Press Esc to cancel while it's working.

## It also has a silly side

![Six of Jarvis's animations: a missile, zombies, rubber ducks, a black hole, a party and a storm](images/fun.jpg)

![Six made-up scenes: a dragon breathing fire, pirates chasing someone, a burger and some fries, skeletons in a flood, a unicorn and pickles in sunglasses](images/cartoons.jpg)

*Drawn by the app itself, shown here on a plain background.*

- "Launch my missiles", "woah, zombies!", "release the ducks", "open a black hole", "party mode", "flip a coin", "tell me a joke", and about twenty more.
- Shout about something ("woah, dragons!", "what if zombies appeared") and it plays a little cartoon with drawn characters. A dragon might pretend to set fire to the window you have open, then eat Jarvis.
- Stranger ones ("I'm a pickle") are made up by Claude, on your own plan, and kept on your Mac. Say "do that again" to replay one.
- The sounds are real recordings that come with every Mac: instruments, thunder, explosions, laughter.
- They're only pictures and sounds, and you can turn them off.

## See what it's doing

- A small window at the side shows each step as it happens, and whether Jarvis itself, your Mac's own AI or Claude did it.
- The Jarvis app window is for typing instructions, playing the animations, making shortcuts and changing settings.

## What you need

- A Mac with an Apple chip on macOS 15 or later. It has only been tested on one Mac, running macOS 27.
- [Handy](https://handy.computer), a free app that turns speech into text on your Mac, with its "Parakeet Unified English" model (about 700 MB).
- For anything beyond simple commands: [Claude Code](https://code.claude.com/docs/en/setup), installed and signed in by you, with your own paid Claude plan. Without it, simple commands still work.

## Install

1. Download `Jarvis.zip` from this project's Releases page and open it.
2. Follow `READ ME FIRST.txt`, which takes about 10 minutes.

Your Mac will warn that it can't check Jarvis for malware, because Apple hasn't reviewed it. All the code is here if you'd rather read it or build it yourself.

## Before you use it

- It really clicks and types on your Mac, and it can get things wrong. Watch it.
- Your voice recordings stay on your Mac. For anything beyond simple commands, what you said, the text in your front window and sometimes a picture of that window go to Claude. Facts you've asked it to remember go too. Don't use it with something private on screen.
- Those requests count towards your own Claude plan's limits.
- It's built not to pay for things, type in password boxes or turn off security protections, but don't rely on that alone.

## Build it yourself

You need Xcode 27 or its command line tools.

- `bash build.sh` builds Jarvis and installs it to `~/Applications`, replacing any copy already there.
- `swift test` runs the tests.
- `bash package.sh` makes the download.

## Credits and licence

Jarvis is under the [MIT licence](LICENSE). For harder requests it runs Claude Code, which you install and sign in to yourself; it never sees your Claude password. Some test phrases are from Amazon's [MASSIVE dataset](https://github.com/alexa/massive) (CC BY 4.0), some of them adapted.

This is a hobby project with no guarantees. It isn't made or endorsed by Anthropic, Apple, Spotify, Handy or Marvel.
