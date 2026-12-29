# Translating MacStatusBar&Dock

MacStatusBar&Dock gives an iPad the menu bar, windows and Dock of a Mac. These files hold its English texts, ready to translate: 2,478 texts of version 1.9.5.3.1.
No programming is needed: one file, one column to fill in. Nobody has to do all of it.

| File | For |
|---|---|
| `ru.tsv` | Russian |
| `zh-Hans.tsv` | Simplified Chinese |
| `template.tsv` | Any other language: copy it, name it by the short code of the language (`de.tsv` for German) and write the code into the title of the third column: `translation (de)` |

**Already translated something?** A file of pairs, English → translation, is enough. Send it as it is, also when it was made for an older version. It is brought into this form here, and a short file with the lines that are still open comes back.

## Start

1. Open the file in Numbers, Excel, LibreOffice or a text editor. It is a plain table, a text file with tabs between the cells (TSV, in UTF-8).
2. Fill in the third column, **translation**. Leave everything else as it is, also the lines that begin with `#`.
   Save it in the same form again: tab separated, UTF-8. In Excel the kind “Unicode Text” is right.
3. Start with START HERE, the first 300 lines. They are what everybody sees every day. After them comes everything else, place by place: menu bar, Finder, Dock, windows, Control Center, Settings, alerts, crash reports, and what VoiceOver reads aloud. Texts that belong together stand near each other there.

An empty cell means “still open”. The iPad will show the English text there, so a file that is not finished is already useful.

What the other columns say:

- **where it stands**: where the text is on the iPad.
- **note**: what it means, and what the iPad fills in. “VoiceOver” means that the text is read aloud and not drawn. “A piece of a sentence” comes with the whole sentence.
- **Apple's word**: what Apple calls it in this language, on the iPad or on the Mac. Two words with a / between them: Apple uses both, take the one that fits. Where the note says “Apple's own word: look on an iPad or Mac”, Apple has this text too, but its word was not found for sure.
- **longest**: how many letters fit in the narrowest place, counted for this language, with spaces and signs. An empty cell means that no limit is known: a third longer than the English is fine, twice as long seldom fits.

## Five rules

1. **Placeholders stay.** `%@`, `%lu` or `%1$@` is a gap that the iPad fills in; the note says with what.
   `Quit %@` → `Завершить «%@»`. A percent sign beside one stays doubled: `%d%%`. `\n` is a new line and stays too.
   The words around them may move. Two or more placeholders keep their order, or they get numbers, all of them: `%@ of %@` → `%2$@ … %1$@`.
   Only where the note says that a `%@` is the English s of the plural, as in `shortcut%@`, is it left out.
2. **Apple's word first,** so that the tweak speaks like the iPad. Inside a sentence it may take another ending. Speak to the reader as iPadOS does, with the quotation marks of the language.
   `Quick Look` → `Быстрый просмотр`
3. **One line for each count form.** The end of the id says which: Russian has `one` (1, 21), `few` (2, 3, 4) and `many` (5, 11, 20), Chinese only `other`. The number itself stays in every line.
   `%lu items` → `%lu объект`, `%lu объекта`, `%lu объектов`
4. **Short is better.** Buttons and menus are narrow. Where a number stands under **longest**, a longer text is cut off or drawn smaller; then a shorter word than Apple's is right.
   `Quitting…`, 12 letters in the Russian file
5. **Names stay English:** MacStatusBar&Dock, other tweaks, apps that are not Apple's, and SpringBoard (the program that draws the Home Screen). Names of features, like Mac Switcher, are translated, and always the same way: the name of a switch also stands in the sentences that speak of it.
   `Choicy is needed` → `Нужен Choicy`

The same English word can stand in two lines with two meanings, for example `Empty` (a button) and `Empty` (nothing in it). The note tells them apart.

**Pieces.** Some sentences are put together from pieces. A space at the beginning or end of a piece stays (Chinese and Japanese leave it out). If a piece needs no word in your language, like `was`, write `(none)`. A colon or quotation marks may help: `Undo ` + `Rename` → `Отменить: ` + `Переименовать`. If it cannot be made right, leave the line empty and say so.

## Words

| Word | Means |
|---|---|
| tweak | a small program that changes iPadOS; MacStatusBar&Dock is one. Use the word that people with a jailbreak use in your language |
| respring | a restart of SpringBoard, so that a change takes effect. The iPad itself stays on. The same: use the usual word |
| jailbreak | what makes tweaks possible |
| desktop | the first page of the Home Screen, which looks like a Mac's desktop |
| window engine | the other tweak that puts apps into windows (Aerial, MilkyWay4, Zetsu), or Stage Manager |
| stock | iPadOS's own, unchanged |
| web app | a website with an icon and a window of its own |
| Mac Switcher | the tweak's view of all open windows, like Mission Control on a Mac |

## Finished pairs

A JSON file with the English text first is what is needed: `{"File": "Файл", …}`. Texts with count forms and the second meaning of a word stay open for you.
To put the pairs into the table yourself: `python3 import_pairs.py pairs.json ru.tsv ru-filled.tsv`
It finds each line by its English text and says which pairs have no line. The lines that are still open go into a short file of their own, `ru-filled-open.tsv`. That file, filled in, goes in the same way:
`python3 import_pairs.py ru-filled-open.tsv ru-filled.tsv ru-done.tsv`

## Check

`python3 check.py ru.tsv` names every line that needs a repair and says what to do. It only reads that file. Without Python: send the file as it is, the check is then done here.

## Hand in

- Attach the file to the issue about your language, or open a new one: https://github.com/BesiktasliSeba/MacStatusBarAndDock/issues. If GitHub does not take the file, zip it first. A pull request is welcome too.
- An unfinished file is welcome: a part at a time is easier to read.
- Help from an AI is fine when a person who speaks the language has read every line.
- Write which name you want in the credits, or that you want none. The files are published under the licence of the project, GPL-3.0; by sending a translation you agree to that.
- By sending a translation you also agree to the short contributor terms in [CONTRIBUTING.md](../CONTRIBUTING.md). You keep your own copyright.
- Something is unclear? A question with the id of the line is enough.

The tweak shows only English today. The translations come into it in a later version. If an English text changes before that, its line is open again; all the others stay done.
