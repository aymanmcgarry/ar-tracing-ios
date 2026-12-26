# Draft for the App Store

Nothing here has been sent to Apple. Every line has to match a promise that a test proves.

## Listing
- **Name:** Trace Any Photo: Onto Paper (27 of 30). The name under the icon is Onto Paper
- **Subtitle:** Tracing app to draw by hand
- **Keywords (96 of 100):** drawing,sketch,camera,picture,stencil,art,outline,pencil,lines,copy,flowers,birds,beginner,craft
  Left out: lucida (a rival's name) and learn (there are no lessons). Checked again December 26, 2026 after gate 3: no word changes.
  Searches to aim for: tracing paper (6 of the first 10 apps are small in the US, 8 of 10 in the UK), photo to line drawing (5 of 8 in the US, 6 of 9 in the UK; the words are already in the name and the list), trace photo (5 of 9 on December 24). Not tracing light box, although 8 of 10 are small there: people who search that want a screen that glows under the paper. Not ar drawing, tracing app or camera lucida, which are full of big apps.
- **Screenshots and captions:** what sets it apart, how it works, then the rest. Picture 1 has to come from a real iPhone. If Lift to look fails on real paper, it goes, and picture 2 comes first. Bold text, with the key word larger.
  1. A half-drawn flower with the hand away and no guide on it: Lift your hand, **see your drawing**
  2. The same flower with the guide and the hand: Rest your phone, **follow the lines**
  3. The amaryllis with one part lit up: One step at a time, **part by part**
  4. An own photo as lines: Your photos, **turned into lines**
  5. The Line up panel: Bumped the phone? **Line it up**
  6. The page New every month: Every month **10 new pictures**
  `StorePicturesTests` makes the screens in the right size on an iPhone 17 and an iPhone 18 Pro Max.
- **Languages:** separate US, UK, Australian and Canadian pages at launch, below. Nine more languages are drafted in `STORE-LANGUAGES.md` and wait for the first two updates after launch.
- **Description:**

  Pick a picture, rest your iPhone above a sheet of paper, and follow the lines you see on the screen.

  Start with one of the old flower, fruit, bird and sea life plates, or with your own photo. Onto Paper removes the background and turns it into clean lines or shading. Lay it over your page, lock it and draw. If the phone gets bumped, tap Line up and the picture goes back over your page. At the end you get a clean picture of your drawing, and a time-lapse if you turned it on.

  Lift to look: take your hand off the paper and the guide fades for a moment, so you see only your own lines. Your phone stays untouched on its stand. Switch it off whenever you like.

  Draw part by part: choose your drawing hand, and Onto Paper splits the picture into six parts, in an order that keeps your hand off finished lines.

  Free, with every tool: 24 pictures and 3 of your own photos.

  Full Shelf is a monthly plan. It opens every picture, brings 10 new ones every month in an app update, and lets you trace as many of your own photos as you like. It renews every month until you cancel, which you can do at any time in the app or in your iPhone's settings. When it ends, you can still finish every drawing you have started.

  No account, no ads and no tracking. Your photos and drawings stay on your phone.

  Terms: https://jobcatcherapp.com/terms
  Privacy: https://jobcatcherapp.com/privacy/onto-paper

### UK, Australia and Canada
Same name, subtitle, pictures and captions. The searches were checked in each country's App Store on December 24, 2026.

| | UK | Australia | Canada |
|---|---|---|---|
| Aim for | tracing paper (8 of the first 10 are small) | tracing paper (9 of 10), copy drawing (6 of 9) | tracing paper (9 of 10), trace photo (7 of 9) |
| Keywords | drawing,sketch,copy,camera,picture,stencil,art,outline,pencil,lines,flowers,birds,craft,hobby,colour | drawing,sketch,copy,camera,picture,stencil,art,outline,pencil,lines,flowers,birds,craft,hobby,colour | drawing,sketch,copy,camera,picture,stencil,art,outline,pencil,lines,flowers,birds,beginner,craft |
| Description | As in the US | As in the US | As in the US |

## Why someone comes back next week
One unfinished drawing waits at the top of the Pictures screen, exactly where it was left, and there is always another photo of their own they want to draw.

## Plan in App Store Connect
| Field | Value |
|---|---|
| Group and name | Full Shelf |
| Product ID | ontopaper.fullshelf.monthly |
| Length and price | 1 month, $4.99 in the US, no trial |
| Description | All pictures, 10 new a month, all your photos (45 of 45 characters) |
| Billing grace period | On, 16 days |

## Notes for the reviewer
- The app lays a picture over the live camera, so it needs a real iPhone, resting about 8 inches above a sheet of paper. A recording from a real iPhone goes with the submission.
- To try it for free: Choose a picture, Amaryllis, Put it on my paper, Continue, Lock it here, Finish.
- **What sets it apart, Lift to look:** after Lock it here, keep a hand in view over the paper for about five seconds, then take it away. The guide fades for three seconds, so the person sees only their own lines, and comes back by itself. The button Lift to look switches it off. The app compares very small copies of the camera frames in memory. It doesn't look for a person and keeps nothing. None of the apps we compared on December 24, 2026 states this.
- **Part by part:** after Lock it here, tap Part by part above the panel, choose Right hand or Left hand, then Next part. It works with every picture and every photo, and it is free.
- To see the plan: scroll down to a picture with a lock and tap it, or Settings, Full Shelf. The camera, the tracing and every tool are free. The plan is for pictures and for more of your own photos.
- **The page with the price comes up by itself once.** That is after someone's first finished drawing, when they tap Done. It can be closed at once, and closing leads back to the drawing. It never comes up by itself again, and not at all for someone who has the plan, has seen the page before, or while the price can't be loaded. It also opens when someone taps a locked picture or Full Shelf in Settings.
- **What subscribers get every month:** an app update with 10 new pictures on one theme. The page New every month, right on the Pictures screen, shows every set that is in this version, and version 1.0 has the first, Hummingbirds. Nothing is hidden, locked by date or switched on from outside, and there is no server.
- **The button on that page** says Subscribe for the price a month. The price, the renewal, Restore, Terms and Privacy are on the same page.
- The pictures are scans of public domain books from 1797 to 1904, shared by the Biodiversity Heritage Library. `PICTURES.md` lists the book and page of each one.
- It uses only Apple's own frameworks and sends nothing anywhere.
