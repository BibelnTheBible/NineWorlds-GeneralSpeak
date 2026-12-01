# Nine Worlds – GeneralSpeak

A standalone, fictional military comedy chat addon for **Forever WoW 1.60.1 / Interface 16001**, based on lessons learned from PaladinSpeak. Made by Bibeln.

No Nazi content, historical extremist slogans, racial jokes, or real-world political themes. The humor is about absurd fictional military bureaucracy, bad pulls, potato logistics and MMO tactics.

## Features
- Leutnant (Lite), Oberst (Full), General (MAX)
- Swedish and English dialogue pools
- More than 50 randomly combined neutral military titles per intensity and language; titles appear before names
- Detects names from guild roster, party, raid, target and whisper recipient
- /general or /gs opens the settings panel; /gs help for commands
- Roast, Wisdom and Order buttons, and the same commands in slash form
- Channel switches, title switch, original text on chat history recall
- Chat hooking is disabled in combat to avoid protected chat-action errors
- Minimap button, no dependencies

## Installation
Place this repository's files in `Interface/AddOns/GeneralSpeak/` (the TOC and Lua files must be directly in that folder). Enable the addon on the character selection screen. Type `/general`.

## Commands
`/gs on`, `/gs off`, `/gs sv`, `/gs en`, `/gs lite`, `/gs full`, `/gs max`, `/gs channel guild`, `/gs titles`, `/gs roast`, `/gs wisdom`, `/gs order`, `/gs test hej Bibeln`, `/gs guildscan`.

Early preview: **v0.1.0**, not yet tested inside Forever WoW. Do not run GeneralSpeak and another chat converter on the same channels without checking the output.

Development branch: `feature/generalspeak-v0.1`; `main` is unchanged.
