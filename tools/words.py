#!/usr/bin/env python3
"""Checks that every text in the app has a translation, and that no translation is left over.

    tools/words.py            check all languages
    tools/words.py --list     print every text the app shows

A string in the code counts as text when it has a letter in it and isn't on the short list of names below.
"""
import json, pathlib, plistlib, re, sys

root = pathlib.Path(__file__).parent.parent
# The first four go out together, the others one update later.
languages = ["es-419", "pt-BR", "ja", "de", "fr", "es", "it", "ko", "zh-Hant", "ar"]

# Strings that nobody reads: names of icons, files, settings, fonts, filters, links and test switches.
def is_name(before, text):
    plain = re.sub(r"\\\(.*?\)+", "", text)
    if not re.search(r"[A-Za-z]{2}", plain) and "\\(" not in text: return True
    if re.match(r"[-a-z]\S*$", plain) or re.match(r"(CI|CF)[A-Z]\S+$", plain): return True
    if re.match(r"\w+-(Regular|Medium|SemiBold|Semibold|Bold|W6)$", text): return True
    if text.endswith((".webp", ".mov")) or text.startswith(("http", "mailto")): return True
    return bool(re.search(r"(appending\(path:|custom\(.*|environment\[|table:|verbatim: .*|identifier:|static let name =)\s*$", before))

# What Swift makes of a value inside a text: %lld for a whole number, %@ for anything else.
def key(text):
    out, at = "", 0
    while at < len(text):
        if text.startswith("\\(", at):
            depth, end = 1, at + 2
            while depth: depth += {"(": 1, ")": -1}.get(text[end], 0); end += 1
            inside = text[at + 2:end - 1]
            out += "%lld" if re.search(r"count$|number$|\.left$|seconds$|minutes$|^Int\(", inside) else "%@"
            at = end
        else: out += text[at]; at += 1
    return out

def shown():
    found = {}
    for file in sorted((root / "OntoPaper").rglob("*.swift")):
        if file.name == "PretendPaper.swift": continue
        for number, line in enumerate(file.read_text().splitlines(), 1):
            if line.strip().startswith(("//", "import", "#", "case nothing")): continue
            for hit in re.finditer(r'"((?:[^"\\]|\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)|\\.)*)"', line):
                text = hit[1]
                if text and not is_name(line[:hit.start()], text): found.setdefault(key(text), f"{file.name}:{number}")
    return found

def table(path):
    pairs = re.findall(r'^"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";$', path.read_text(), re.M)
    if len(pairs) != len(dict(pairs)): sys.exit(f"{path}: the same text twice")
    return dict(pairs)

# Latin letters that belong in an Arabic sentence. The rest was forgotten.
def foreign(said): return re.search(r"[A-Za-z]{2}", re.sub(r"\\U20..|%\S*lld|App Store|Apple|iPhone", "", said))

# Arabic has six forms for counted things. "Part 2 of 6" counts nothing.
def counting(texts):
    forms = {"zero", "one", "two", "few", "many", "other"}
    have = plistlib.loads((root / "Translations/ar.lproj/Localizable.stringsdict").read_bytes())
    wanted = {text for text in texts if text.count("%lld") == 1}
    for text in sorted(wanted ^ set(have)): yield f"in the code or in the forms, but not in both: {text}"
    for text, rule in have.items():
        for form in sorted(forms - set(rule["count"])): yield f"no form '{form}' for {text}"
        for form in forms & set(rule["count"]):
            said = rule["count"][form]
            if foreign(said) or (form in ("few", "many", "other") and "%lld" not in said): yield f"look at '{form}' of {text}"

def main():
    texts = shown()
    if "--list" in sys.argv:
        for text, place in texts.items(): print(f"{place}\t{text}")
        return 0
    names = {picture["name"] for picture in json.loads((root / "OntoPaper/Resources/catalog.json").read_text())}
    permissions = set(re.findall(r"(NS\w+UsageDescription):", (root / "project.yml").read_text()))
    bad = 0
    for language in languages:
        folder = root / f"Translations/{language}.lproj"
        for name, wanted in [("Localizable", set(texts)), ("Pictures", names), ("InfoPlist", permissions)]:
            have = table(folder / f"{name}.strings")
            for text in sorted(wanted - set(have)): print(f"{language} {name}: missing: {text}"); bad += 1
            for text in sorted(set(have) - wanted): print(f"{language} {name}: not in the app any more: {text}"); bad += 1
            for text, said in have.items():
                if sorted(re.findall(r"%(?:\d\$)?(@|lld)", text)) != sorted(re.findall(r"%(?:\d\$)?(@|lld)", said)): print(f"{language} {name}: values differ: {text}"); bad += 1
                if language == "ar" and foreign(said): print(f"ar {name}: not Arabic: {said}"); bad += 1
                if not said.strip(): print(f"{language} {name}: empty: {text}"); bad += 1
    for problem in counting(texts): print("ar counting:", problem); bad += 1
    print("NOT OK" if bad else f"ok: {len(texts)} texts, {len(names)} picture names and {len(permissions)} questions in {len(languages)} languages")
    return bool(bad)

if __name__ == "__main__": sys.exit(main())
