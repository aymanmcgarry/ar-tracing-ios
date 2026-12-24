# Onto Paper

An iPhone app for tracing. Pick a picture, rest the phone above a sheet of paper, and follow the lines you see on the screen.
Working name. Private until launch.

## What it does
- 120 built-in pictures from old natural history books, or your own photo with the background removed.
- Turns any picture into lines or shading, with a Detail slider.
- Lays it over the live camera. Move, turn and resize it, then lock it.
- Notices when the phone was bumped, and lines the guide up with the page again.
- Takes a clean picture of the finished page, and a time-lapse if you turn it on.
- Unfinished drawings wait under Keep going.

Free: 24 pictures, 3 of your own photos, every tool. $19.99 once opens everything. No account, ads, tracking or server.

## Where things are
| Folder | What |
|---|---|
| `OntoPaper/Start` | Opening the app, and `Desk`: what is on screen and what happens next |
| `OntoPaper/Choosing` | Built-in pictures, own photos, unfinished drawings, how the picture should look |
| `OntoPaper/Guides` | Cutting out a subject, lines and shading |
| `OntoPaper/Tracing` | The camera, placing and locking, time-lapse, bumps and Line up |
| `OntoPaper/Finishing` | The finished page, saving and sharing |
| `OntoPaper/Paying` | The one payment |
| `OntoPaper/Choices` | Settings, help and privacy |
| `OntoPaper/Design` | Colors, fonts and shared controls |
| `design` | Approved design. `docs/PICTURES.md` lists where every picture comes from |

Needs iOS 17. Only Apple's own frameworks. The Xcode project is made from `project.yml` with `xcodegen generate`.

## Trying it on a Mac
Actions, then "Try on a Mac". It is only started by hand, because the free Mac minutes are shared with other projects.
Logs and pictures of every step land on the `check-results` branch. The simulator has no camera, so it shows `Tests/paper.jpg`.

An iPhone app that also runs on iPad, in an iPhone-sized window. It has no widgets.

## Only a real iPhone can tell
Close focus and which lens is used, the light, how often Line up finds the page, the bump sensor, and how good cut-outs of real photos are.

## Before launch
- Replace the two placeholders in `OntoPaper/Start/Facts.swift`: the contact address and the web page with the privacy text.
  The rows that use them stay hidden until then.
- Test on a real iPhone and a real iPad.
- Apple developer account and a trademark check on the name.
