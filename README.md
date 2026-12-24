# Onto Paper

An iPhone app for tracing. Pick a picture, rest the phone above a sheet of paper, and follow the lines you see on the screen.
Working name. Not in the App Store yet.

## What it does
- 130 built-in pictures from old natural history books, 10 new ones with every monthly update, or your own photo with the background removed.
- Turns any picture into lines or shading, with a Detail slider.
- Lays it over the live camera. Move, turn and resize it, then lock it.
- Lift to look: the guide fades for three seconds when the drawing hand leaves the paper, without touching the phone.
- Part by part: splits any picture into six parts with about the same amount of lines, in an order that keeps the drawing hand off finished lines.
- Notices when the phone was bumped, and lines the guide up with the page again.
- Takes a clean picture of the finished page, and a time-lapse if you turn it on.
- Unfinished drawings wait under Keep going.

Free: 24 pictures, 3 of your own photos, every tool. The Full Shelf plan, $4.99 a month, opens everything. Drawings that were started can always be finished. No account, ads, tracking or server.

## Where things are
| Folder | What |
|---|---|
| `OntoPaper/Start` | Opening the app, and `Desk`: what is on screen and what happens next |
| `OntoPaper/Choosing` | Built-in pictures, own photos, unfinished drawings, how the picture should look |
| `OntoPaper/Guides` | Cutting out a subject, lines and shading |
| `OntoPaper/Tracing` | The camera, placing and locking, part by part, the hand watcher, time-lapse, bumps and Line up |
| `OntoPaper/Finishing` | The finished page, saving and sharing |
| `OntoPaper/Paying` | The monthly plan |
| `OntoPaper/Choices` | Settings, help and privacy |
| `OntoPaper/Design` | Colors, fonts and shared controls |
| `design` | Approved design. `docs/PICTURES.md` lists where every picture comes from |

Needs iOS 18, the oldest version we can test. Only Apple's own frameworks. The Xcode project is made from `project.yml` with `xcodegen generate`.

## Trying it on a Mac
Actions, then "Try on a Mac". It is only started by hand and one at a time, because the Macs are shared with other projects.
The plan names the devices and, after a colon, single tests:
`iPhone SE (3rd generation) @ 26.2 : OntoPaperUITests/EveryScreenTests; iPad (A16) @ 26.2 : OntoPaperUITests/TracingStoryTests`

- Payments are tested on iOS 26.2, because Apple's test store is broken on 26.3 to 26.5.
- `StorePicturesTests` makes the screens for the App Store page and only runs when it is named.
- `RandomTapsTests` taps around for 15 minutes and only runs when it is named.
- `tools/look-inside.sh` looks for leftovers and works on Linux too. On the Mac it also opens the finished app.
- Logs and pictures of every step land on the `results-…` branches. The simulator has no camera, so it shows `Tests/paper.jpg`.

An iPhone app that also runs on iPad, in an iPhone-sized window. It has no widgets.

## New pictures every month
Each month's 10 pictures arrive as a real App Store update. Nothing in the app is locked by date, and it never holds pictures it doesn't show.
Version 1.0 has the first set, Hummingbirds. The next five wait in `next/`, outside the app, with their names in every language.
`tools/next-pictures.py` checks that at least two sets are ready, and `tools/next-pictures.py --add` puts the next one into the app.
`design/source/monthly.py` cut them out of the scans.

## Only a real iPhone can tell
Close focus and which lens is used, the light, how often Line up finds the page, the bump sensor, and how good cut-outs of real photos are.

## Before launch
- Test on a real iPhone and a real iPad.
- Apple developer account and a trademark check on the name.
