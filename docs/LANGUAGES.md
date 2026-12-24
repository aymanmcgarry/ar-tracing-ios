# Nine more languages

Everything the app shows is translated in `Translations/`: 186 texts, 130 picture names and the two permission questions. The names of later monthly pictures are in `next/`. The app's name stays the same everywhere.

| Update | Languages |
|---|---|
| First, after four weeks of English results | Spanish for Mexico and the rest of Latin America (`es-419`), Portuguese for Brazil (`pt-BR`), Japanese (`ja`), German (`de`) |
| The one after that | French (`fr`, also for Canada, which gets its own store page), Spanish for Spain (`es`), Italian (`it`), Korean (`ko`), Chinese in traditional characters (`zh-Hant`) |

**They are not in version 1.0.** `project.yml` leaves them out, and `tools/look-inside.sh` fails if one gets into the finished app. The first update only brings them if the English page gets downloads.

## Switching them on
1. A fluent reader has checked the payment texts below, in each language.
2. The search words are checked again in each country's App Store.
3. The terms, privacy and help pages exist in each language.
4. Add the folders of the languages that go out, such as `Translations/de.lproj`, to the app's sources in `project.yml`. Delete `project-languages.yml` when all of them are out.
5. Let the "only English" check in `tools/look-inside.sh` accept those languages, and let `LanguageTests` run with the others.
6. In App Store Connect, add each language to the app, to the plan and to the store page, with its own screenshots.

## Checks
- `tools/words.py` compares the code with the translations. A new or changed English text fails it until all nine languages have it.
- `LanguageTests` walks past every screen in each language, on a build that has them.
- Bird, butterfly, sea life and mushroom names come from the names listed for each species in Wikidata, where there is one. The others were translated by hand.

## Who has read them
| Step | By | Date |
|---|---|---|
| Translated | Claude | December 24, 2026 |
| Read back into English in a second pass and compared. Changed: "Coming March 1" and "New this month" read badly before a plural in Portuguese and Spanish, the Japanese headline on the paid screen sounded as if a locked picture were already open, and seven picture names | Claude | December 24, 2026 |
| German, French, Spanish for Spain, Italian, Korean and Chinese translated | Claude | December 24, 2026 |
| The six new ones read back into English in a second pass, buttons compared with the help texts that name them. Changed: four picture names (morning glory in Italian, wolffish in Korean, hibiscus and red mullet in Chinese) | Claude | December 24, 2026 |
| Fluent reader, payment texts, all nine languages | nobody yet | |

## Payment texts that need a fluent reader
Everything on the paid screen (`UnlockScreen.swift`), the messages in `Unlock.swift`, the plan rows in Settings, and these help answers: What is in Full Shelf, How do I cancel, What happens when my plan ends, My payment didn't work, How do free photos count.
