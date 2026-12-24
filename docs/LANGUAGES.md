# Spanish, Portuguese and Japanese

Everything the app shows is translated in `Translations/`: 180 texts, 180 picture names and the two permission questions, for Spanish as spoken in Mexico (`es`), Portuguese as spoken in Brazil (`pt-BR`) and Japanese (`ja`). The app's name stays the same everywhere.

**They are not in version 1.0.** `project.yml` leaves them out, and `tools/look-inside.sh` fails if one gets into the finished app. They go out with the first update after four weeks of English results, if the English page gets downloads.

## Switching them on
1. A fluent reader has checked the payment texts below, in each language.
2. The search words are checked again in each country's App Store.
3. The terms, privacy and help pages exist in each language.
4. Move `Translations` from `project-languages.yml` into the sources in `project.yml`, and delete `project-languages.yml`.
5. Remove the check for "only English" from `tools/look-inside.sh`, and let `LanguageTests` run with the others.
6. In App Store Connect, add each language to the app, to the plan and to the store page, with its own screenshots.

## Checks
- `tools/words.py` compares the code with the translations. A new or changed English text fails it until all three languages have it.
- `LanguageTests` walks past every screen in each language, on a build that has them.
- Bird, butterfly, sea life and mushroom names come from the names listed for each species in Wikidata, where there is one. The others were translated by hand.

## Who has read them
| Step | By | Date |
|---|---|---|
| Translated | Claude | December 24, 2026 |
| Read back into English in a second pass and compared. Changed: "Coming March 1" and "New this month" read badly before a plural in Portuguese and Spanish, the Japanese headline on the paid screen sounded as if a locked picture were already open, and seven picture names | Claude | December 24, 2026 |
| Fluent reader, payment texts | nobody yet | |

## Payment texts that need a fluent reader
Everything on the paid screen (`UnlockScreen.swift`), the messages in `Unlock.swift`, the plan rows in Settings, and these help answers: What is in Full Shelf, How do I cancel, What happens when my plan ends, My payment didn't work, How do free photos count.
