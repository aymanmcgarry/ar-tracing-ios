#!/usr/bin/env python3
"""The pictures for the next monthly updates wait in next/, one folder per set, outside the app.

    tools/next-pictures.py          checks that at least two sets are ready and complete
    tools/next-pictures.py --add    puts the next set into the app, with its translations

After adding one, raise the version in project.yml, change the set and the number of pictures in testNewEveryMonth,
move the set's heading in docs/PICTURES.md and draw a set to replace it.
"""
import json, pathlib, re, shutil, sys
import words

root = pathlib.Path(__file__).parent.parent
resources = root / "OntoPaper/Resources"
code = root / "OntoPaper/Choosing/Catalog.swift"

def waiting():
    folders = [f for f in (root / "next").glob("*-*") if f.is_dir()]
    return sorted(folders, key=lambda f: int(f.name.split("-")[0]))

def problems():
    shelf = json.loads((resources / "catalog.json").read_text())
    ids, names = {p["id"] for p in shelf}, {p["name"] for p in shelf}
    last = max(p.get("month", 0) for p in shelf)
    if len(waiting()) < 2: yield f"only {len(waiting())} sets are ready, and there have to be two"
    for number, folder in enumerate(waiting(), last + 1):
        new = json.loads((folder / "set.json").read_text())
        if not folder.name.startswith(f"{number}-"): yield f"{folder.name}: should be number {number}"
        if len(new["pictures"]) != 10: yield f"{folder.name}: {len(new['pictures'])} pictures"
        if {f.stem for f in folder.glob("*.webp")} != {p["id"] for p in new["pictures"]}: yield f"{folder.name}: files and list differ"
        for picture in new["pictures"]:
            if picture["id"] in ids or picture["name"] in names: yield f"{folder.name}: {picture['name']} is there twice"
            ids.add(picture["id"]); names.add(picture["name"])
        for language in words.languages:
            said = new["words"].get(language, {})
            for text in ["theme"] + [p["name"] for p in new["pictures"]]:
                if not said.get(text): yield f"{folder.name}: no {language} for {text}"

def add():
    folder = waiting()[0]
    number, new = int(folder.name.split("-")[0]), json.loads((folder / "set.json").read_text())
    catalog = resources / "catalog.json"
    lines = "".join(",\n  " + json.dumps(p | {"free": False, "month": number}, ensure_ascii=False) for p in new["pictures"])
    catalog.write_text(catalog.read_text().rstrip().removesuffix("]").rstrip() + lines + "\n]\n")
    text = code.read_text()
    code.write_text(re.sub(r"(themes: \[Words\] = \[.*?)\]\n", lambda m: f'{m[1]}, "{new["theme"]}"]\n', text, count=1))
    for language in words.languages:
        said = new["words"][language]
        folder_of = root / f"Translations/{language}.lproj"
        if new["theme"] not in words.table(folder_of / "Localizable.strings"):
            with open(folder_of / "Localizable.strings", "a") as file: file.write(f'"{new["theme"]}" = "{said["theme"]}";\n')
        with open(folder_of / "Pictures.strings", "a") as file:
            for picture in new["pictures"]: file.write(f'"{picture["name"]}" = "{said[picture["name"]]}";\n')
    for picture in new["pictures"]: shutil.move(folder / f"{picture['id']}.webp", resources / "Pictures")
    shutil.rmtree(folder)
    print(f"added: {new['theme']}")

if __name__ == "__main__":
    bad = list(problems())
    for problem in bad: print("NOT OK:", problem)
    if bad: sys.exit(1)
    if "--add" in sys.argv: add()
    else: print(f"ok: {len(waiting())} sets of new pictures are ready: {', '.join(f.name for f in waiting())}")
