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
| `OntoPaper/App` | Start, and `AppModel`: what is on screen and what happens next |
| `OntoPaper/Screens` | One file per screen, shared parts in `Style.swift` |
| `OntoPaper/Camera` | Camera, time-lapse, bump sensor, saving to Photos |
| `OntoPaper/Imaging` | Lines and shading, cut-out, clean page, Line up |
| `OntoPaper/Core` | Placement, drafts, free limit, catalog, settings |
| `OntoPaper/Store` | The one payment |
| `design` | Approved design. `docs/PICTURES.md` lists where every picture comes from |

Needs iOS 17. Only Apple's own frameworks. The Xcode project is made from `project.yml` with `xcodegen generate`.

## Checking
Actions, then Check, then Run workflow. Started by hand only, because free Mac minutes are shared by all the apps.
Logs and screenshots land on the `check-results` branch.
The simulator has no camera, so it shows `Tests/paper.jpg` instead.

## Only a real iPhone can tell
Close focus and which lens is used, the light, how often Line up finds the page, the bump sensor, and how good cut-outs of real photos are.

## Before launch
Apple developer account, contact email (`AppInfo.contactEmail`), public privacy page, trademark check on the name.
