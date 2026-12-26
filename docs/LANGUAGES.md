# Ten more languages

Everything the app shows is translated in `Translations/`: 186 texts, 130 picture names and the two permission questions. The names of later monthly pictures are in `next/`. The app's name stays the same everywhere.

| Update | Languages |
|---|---|
| First, after four weeks of English results | Spanish for Mexico and the rest of Latin America (`es-419`), Portuguese for Brazil (`pt-BR`), Japanese (`ja`), German (`de`) |
| The one after that | French (`fr`, also for Canada, which gets its own store page), Spanish for Spain (`es`), Italian (`it`), Korean (`ko`), Chinese in traditional characters (`zh-Hant`), Arabic (`ar`) |

**They are not in version 1.0.** `project.yml` leaves them out, and `tools/look-inside.sh` fails if one gets into the finished app. The first update only brings them if the English page gets downloads.

## Switching them on
1. A fluent reader has checked the payment texts below, in each language.
2. The search words are checked again in each country's App Store.
3. The terms, privacy and help pages exist in each language.
4. Add the folders of the languages that go out, such as `Translations/de.lproj`, to the app's sources in `project.yml`. Delete `project-languages.yml` when all of them are out.
5. Let the "only English" check in `tools/look-inside.sh` accept those languages, and let `LanguageTests` run with the others.
6. In App Store Connect, add each language to the app, to the plan and to the store page, with its own screenshots.

## Checks
- `tools/words.py` compares the code with the translations. A new or changed English text fails it until all ten languages have it. In Arabic it also looks for forgotten English and for a missing counting form.
- `LanguageTests` walks past every screen in each language, on a build that has them. Arabic has its own, `ArabicTests`: every screen as in Saudi Arabia (٠١٢٣) and in the Emirates (0123), the largest letters, the paid screen, and whether things sit on the other side.
- `Localizable.stringsdict` holds the six Arabic forms for counted things.
- Paper, pictures and the camera never turn around (`neverMirrored()`). Buttons, rows, arrows and sliders do.
- Bird, butterfly, sea life and mushroom names come from the names listed for each species in Wikidata, where there is one. The others were translated by hand, and so were all Arabic ones: they haven't been compared with any list yet.

- All nine languages of `LanguageTests` passed on an iPhone 17 with iOS 26.2 on December 25, 2026, and every picture was looked at: nothing cut off, no forgotten English. Two things to settle before they go out:
  - In French and Italian the words "Part by part" are long, so Lift to look shows only its hand. It is what sets the app apart, so shorten the first label until both fit.
  - The price page was photographed without a price, because that test has no test store. Photograph it with the price in each language.

## Who has read them
| Step | By | Date |
|---|---|---|
| Translated | Claude | December 24, 2026 |
| Read back into English in a second pass and compared. Changed: "Coming March 1" and "New this month" read badly before a plural in Portuguese and Spanish, the Japanese headline on the paid screen sounded as if a locked picture were already open, and seven picture names | Claude | December 24, 2026 |
| German, French, Spanish for Spain, Italian, Korean and Chinese translated | Claude | December 24, 2026 |
| The six new ones read back into English in a second pass, buttons compared with the help texts that name them. Changed: four picture names (morning glory in Italian, wolffish in Korean, hibiscus and red mullet in Chinese) | Claude | December 24, 2026 |
| Arabic translated, read back into English in a second pass. Changed: the slider "Fade" said transparency, which is the wrong way round. "Trace" on four screens read like "look" in Gulf Arabic and now says "draw". "The photo didn't work" and "What will you trace next?" were unclear | Claude | December 24, 2026 |
| Arabic read back into English by a separate Claude that saw only the Arabic: 412 lines. Changed: the word for the guide sounded like "form" or "sample" and is now "picture", "Write to us" read like "our correspondent", the store subtitle began like "look" in the Gulf, a drawing is called the same thing everywhere, and 22 picture names | Claude | December 24, 2026 |
| Fluent reader, payment texts, all ten languages | nobody yet | |

## Payment texts that need a fluent reader
Everything on the paid screen (`UnlockScreen.swift`), the messages in `Unlock.swift`, the plan rows in Settings, and these help answers: What is in Full Shelf, How do I cancel, What happens when my plan ends, My payment didn't work, How do free photos count.
