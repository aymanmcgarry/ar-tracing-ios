#!/usr/bin/env python3
"""Breaks the app in one small place at a time, and lists what no test notices. Runs on GitHub's Mac.

    tools/break-lines.py --list Desk Unlock        only print the breaks, works anywhere
    tools/break-lines.py Desk Unlock --part 1/2     break and test them

Works on a copy, so the app itself never holds any of this. Every break is built in at once and sleeps until its number
is called, which saves a build for each. A break: a condition turned around, a line left out, or a number doubled.
"""
import collections, concurrent.futures, os, pathlib, re, shutil, subprocess, sys, threading, time

root = pathlib.Path(__file__).resolve().parent.parent
copy = pathlib.Path(os.environ.get("RUNNER_TEMP", "/tmp")) / "broken"
# Which tests look after which file. The first list is quick, the second presses the buttons.
unit = lambda *names: ["OntoPaperTests/" + name for name in names]
story = lambda *names: ["OntoPaperUITests/TracingStoryTests/" + name for name in names]
plan = unit("PlanTests", "UnlockTests")
# Not testAFailedCardClosesThePlan: Apple's own message about the failed card then lies over the next test, which counts as a noticed break.
settings = story("testEveryPageSaysAllOfIt", "testSettingsAndLockedPicture", "testACancelledPlanSaysUntilWhen", "testTheOtherButtons", "testThePageToCancelDoesNotCome", "testOwnPhotosAndPaying") + ["OntoPaperUITests/EveryScreenTests/testLargestTextGoesBelow"]
keepers = {
    "Desk": unit("DeskTests", "PlanTests/testWhenTheMonthIsNotPaid", "PlanTests/testWhileItRenews", "AppTests/testTheFinishedPageTellsHowLongTheyDrew"),
    "Unlock": plan,
    "Drafts": unit("AppTests", "HardDayTests", "DeskTests"),
    "PhotoAllowance": unit("AppTests", "DeskTests"),
    "TimeLapse": unit("AppTests", "HardDayTests"),
    "Choices": unit("DeskTests"),
    "Placement": unit("PlacementTests", "AppTests"),
    "ChoicesScreen": settings,
    "Stage": story("testFirstDrawing", "testDoubleTaps", "testSavingRefused", "testNewEveryMonth", "testWithoutTheCamera") + settings[:1],
    "OntoPaperApp": story("testAwayAndBack", "testOwnPhotosAndPaying"),
    "FinishedScreen": story("testEveryPageSaysAllOfIt", "testFirstDrawing", "testTimeLapse", "testTheOtherButtons", "testSavingRefused", "testDoubleTaps"),
    "UnlockScreen": story("testEveryPageSaysAllOfIt", "testPayingTheHardWay", "testFirstDrawing", "testOwnPhotosAndPaying", "testSettingsAndLockedPicture"),
}
# Breaks no test can notice, or that nobody would. Looked at one by one. The first word is the file, the rest is part of the line.
accepted = """
Desk withAnimation(.smooth(duration: | how fast screens fade
Desk Facts.isTest("-freshStart") | the screen tests open the app again and find everything
Desk Task.sleep(for: .seconds(0.4)) | how long a double tap can take
Desk motion.stop() | needs a real motion sensor
Desk checkForMove(turned: 90) | any large turn
Desk compressionQuality: | how sharp a photo is kept
Desk min(1, 360 | how large a small picture is
Desk var corner | the edge of a corner's color
Desk canvas.draw(self | the edge of a corner's color
Desk canvas.clear( | the edge of a corner's color
Desk corner[3] < 10 | the edge of a corner's color
Desk UIAccessibility.post( | needs VoiceOver to be on
Desk visits += 1 | only has to change
Desk FeedbackGenerator( | the simulator doesn't shake
Desk endBackgroundTask(hold) | needs a real iPhone
Desk Task.sleep(for: .seconds(1)) | how soon it looks at the page, 1 second or 2
Desk Task.sleep(for: .milliseconds(300)) | needs a real motion sensor
Desk bitmapInfo: | the edge of a corner's color
Unlock await old.finish() | only iOS 27 hands out an old month, the screen tests buy again there
Unlock Status.updates | Apple's other news arrives as well
Unlock looking = mine | two looks at the very same moment
Unlock alarm?.cancel() | a second alarm only looks once more
Unlock Task.sleep(for: .seconds(pause)) | how soon after the end it looks
Unlock end.timeIntervalSinceNow | how soon after the end it looks
Unlock for wait in | how long it waits for a slow App Store
Unlock Task.sleep(for: .seconds(wait)) | how long it waits for a slow App Store
Unlock if isOpen { break } | how long it waits for a slow App Store
Unlock AppStore.sync() | asks for a real Apple account
Drafts compressionQuality: | how sharp a photo is kept
Placement from.count > 1 | one point or two, the next line catches it
TimeLapse expectsMediaDataInRealTime | a hint to Apple's film writer
TimeLapse markAsFinished() | Apple's film writer does it when it closes
FinishedScreen lineLimit( | how large letters wrap
FinishedScreen play.fill | a picture beside the words
FinishedScreen isSaving = true | the second save of a double tap, too quick to see
FinishedScreen if !hasLeft | only for the question about stars, which the simulator never asks
ChoicesScreen if item == choices.guideColor { Circle() | the ring around the color, the test reads which one is picked
OntoPaperApp if presence == .active | the moment before counts as well, and does the same
UnlockScreen checkmark | a picture beside the words
UnlockScreen isPaying = true | the second tap on the price, too quick to see
Desk DrawingSaver( | the screen tests save to Photos
"""
accepted = [(row.split(" ", 1)[0], row.split(" ", 1)[1].split(" | ")[0]) for row in accepted.strip().splitlines()]

# Mistakes someone else once hid in the app and no test noticed. In the new words, OLD is what stood there and ID the number of the break.
planted = [
    ("Unlock", "end.timeIntervalSinceNow + 1", "(Broken.now != ID ? OLD : end.timeIntervalSinceNow + 86400)", "looks a day after the end"),
    ("ChoicesScreen", "desk.unlock.standing != .none", "(Broken.now != ID ? OLD : desk.unlock.isOpen)", "only while the plan is open"),
    ("Drafts", "record.started, clips", "Broken.now != ID ? record.started : .now, clips", "forgets the day it was started"),
    ("Stage", "Bubble(words: note)", "OLD.lineLimit(Broken.now != ID ? nil : 2)", "two lines at most"),
]

switch = """
import Foundation
enum Broken {
    static let now = Int(ProcessInfo.processInfo.environment["DEMO_BROKEN"] ?? "") ?? -1
    static func flip(_ place: Int, _ value: Bool) -> Bool { now == place ? !value : value }
    static func twice<T: Numeric>(_ place: Int, _ value: T) -> T { now == place ? value + value : value }
}
"""

def parts(text, marks):
    """Cuts at the marks that aren't inside brackets or quotes. Gives (start, end) of each piece."""
    found, depth, start, at, quoted = [], 0, 0, 0, False
    while at < len(text):
        letter = text[at]
        if letter == '"' and text[at - 1:at] != "\\": quoted = not quoted
        elif not quoted:
            if letter in "([{": depth += 1
            elif letter in ")]}": depth -= 1
            else:
                mark = next((m for m in marks if depth == 0 and text.startswith(m, at)), None)
                if mark: found.append((start, at)); start = at = at + len(mark); continue
        at += 1
    return found + [(start, len(text))] if depth == 0 and not quoted else []

def unquoted(line):
    """The line with everything between quotes blanked out."""
    return re.sub(r'"(?:[^"\\]|\\.)*"', lambda hit: "~" * len(hit[0]), line)

def conditions(line, offset, text):
    """Start and end of every plain true-or-false piece."""
    for a, b in parts(text, [", "]):
        piece = text[a:b]
        if re.match(r"\s*(let|var|case|#)", piece) or re.search(r"\b(await|try)\b", piece) or not piece.strip(): continue
        for c, d in parts(piece, [" && ", " || "]):
            bare = piece[c:d]
            c += len(bare) - len(bare.lstrip()); d -= len(bare) - len(bare.rstrip())
            # What has no type of its own can't be turned around.
            if d > c and not re.match(r"!?\$0|\.\w|true$|false$", piece[c:d]): yield offset + a + c, offset + a + d

def breaks(name, lines):
    is_screen = any(line.strip().startswith("var body: some") for line in lines)
    in_init = 0
    pretends = False
    for number, line in enumerate(lines):
        bare = line.strip()
        # What only the simulator runs isn't in the app people download.
        if bare.startswith("#"): pretends = bare == "#if targetEnvironment(simulator)"
        if pretends or bare == "Spacer()": continue
        if bare.startswith(("//", "import", "#", "@", "case ", "enum", "struct", "private struct", "final class")): continue
        if re.search(r"\binit\(", line) and line.rstrip().endswith("{"): in_init = len(line) - len(line.lstrip()) + 1
        elif in_init and line.startswith(" " * (in_init - 1) + "}"): in_init = 0
        spots = set()
        clean = unquoted(line)
        head = re.search(r"\b(?:guard|if|while)\s+(.*?)(?:\s+else\b|\s*\{)", clean)
        if head and "#available" not in clean and "= if" not in clean:
            spots |= {(a, b, "turned around") for a, b in conditions(line, head.start(1), line[head.start(1):head.end(1)])}
        for hit in re.finditer(r"(?:isOpen: |\.disabled\(|: Bool \{ |\breturn |isPresented: )([^,{}]+?)(?= \}|, |\)\.|\)$|$)", clean):
            if re.search(r" (&&|\|\||==|!=|<|>|<=|>=) ", hit[1]) and "?" not in hit[1] and hit[1].count("(") == hit[1].count(")"):
                spots |= {(a, b, "turned around") for a, b in conditions(line, hit.start(1), line[hit.start(1):hit.end(1)])}
        for hit in re.finditer(r"(?:(?<=\()|(?<== )|(?<=: )|(?<=return )|(?<=\{ ))(!?[\w.]+(?: (?:==|!=|<|>|<=|>=) [\w.]+)?) \? ", clean):
            if not hit[1].startswith(("$0", "!$0", ".")): spots.add((hit.start(1), hit.end(1), "turned around"))
        if not is_screen or "lineLimit" in clean:
            for hit in re.finditer(r"(?<![\w.$~])(?<!\de-)(\d+(?:\.\d+)?)(?![\w~]|\.\d)", clean):
                if float(hit[1]) and (not is_screen or clean[:hit.start()].endswith("lineLimit(")): spots.add((hit.start(1), hit.end(1), "doubled"))
        following = lines[number + 1].strip() if number + 1 < len(lines) else ""
        call = r"(?:_ = )?(?:try\?? |await )*[a-zA-Z_][\w.?!]*(?:\[[^\]]*\])?(?:\([^{}]*\)|\s[-+*]?= [^{}]+)"
        if not in_init and re.fullmatch(call, clean.strip()) and clean.count("(") == clean.count(")") and not following.startswith((".", "&&", "||", "?", ":")) and not re.match(r"(let|var|return|throw|super)\b", bare):
            start = len(line) - len(line.lstrip())
            # A constant without a value yet needs this line.
            name = clean.strip().split(" = ")[0]
            if not any(re.search(rf"\blet (\w+: [^=]+, )?{re.escape(name)}: [^=]+$", other) for other in lines): spots.add((start, len(line.rstrip()), "left out"))
        short = re.search(r"\{ (" + call + r") \}$", clean)
        if short and not re.search(r"->|: \w+ \{|=|\bin\b", clean[:short.start()]) and "func " in clean:
            spots.add((short.start(1), short.end(1), "left out"))
        # One at a time is woken, but all are built in, so pieces may not overlap halfway.
        yield from ((number, a, b, kind) for a, b, kind in sorted(spots))

def build_in(line, spots):
    """Inner pieces first, then the ones around them."""
    for index, (a, b, kind, place) in enumerate(sorted(spots, key=lambda s: (s[1] - s[0], s[0]))):
        old = line[a:b]
        new = {"turned around": f"Broken.flip({place}, {old})", "doubled": f"Broken.twice({place}, {old})", "left out": f"if Broken.now != {place} {{ {old} }}"}.get(kind) or kind.replace("OLD", old).replace("ID", str(place))
        line = line[:a] + new + line[b:]
        grown = len(new) - len(old)
        shift = max(new.find(old), 0)
        for other in spots:
            if other[3] == place: continue
            if other[0] >= b: other[0] += grown; other[1] += grown
            elif other[0] <= a and other[1] >= b: other[1] += grown
            elif other[0] >= a and other[1] <= b: other[0] += shift; other[1] += shift
    return line

def plan_breaks(names):
    found = []
    for name in names:
        file = next((root / "OntoPaper").rglob(name + ".swift"))
        lines = file.read_text().splitlines()
        for number, a, b, kind in breaks(name, lines):
            if any(name == of and words in lines[number] for of, words in accepted): continue
            found.append({"id": len(found), "name": name, "file": file.relative_to(root), "line": number, "a": a, "b": b, "kind": kind, "words": lines[number][a:b].strip()})
    for name, old, new, kind in planted:
        if name not in names: continue
        file = next((root / "OntoPaper").rglob(name + ".swift"))
        (number, line), = [(n, line) for n, line in enumerate(file.read_text().splitlines()) if old in line]
        a = line.index(old)
        found.append({"id": len(found), "name": name, "file": file.relative_to(root), "line": number, "a": a, "b": a + len(old), "kind": kind, "words": old, "new": new})
    return found

def write(found):
    for file in {one["file"] for one in found}:
        lines = (root / file).read_text().splitlines()
        for number in {one["line"] for one in found if one["file"] == file}:
            spots = [[one["a"], one["b"], one.get("new", one["kind"]), one["id"]] for one in found if one["file"] == file and one["line"] == number and not one.get("bad")]
            lines[number] = build_in(lines[number], spots)
        (copy / file).write_text("\n".join(lines) + "\n")

def make_copy():
    shutil.rmtree(copy, ignore_errors=True)
    shutil.copytree(root, copy, ignore=shutil.ignore_patterns(".git", "next"))
    (copy / "OntoPaper/Start/Broken.swift").write_text(switch)
    # The first failure is enough. Nobody waits minutes for a payment that a break has made impossible.
    (copy / "Tests/Quick.swift").write_text("""
import XCTest
final class Quick: NSObject, XCTestObservation {
    static let one: Quick = { let one = Quick(); XCTestObservationCenter.shared.addTestObserver(one); return one }()
    func testCase(_ test: XCTestCase, didRecord issue: XCTIssue) { print("NOTICED \\(test.name): \\(issue.compactDescription.prefix(120))"); fflush(stdout); exit(9) }
}
""")
    for file in (copy / "Tests").glob("*Tests.swift"):
        text = file.read_text().replace("Date.now + 180", "Date.now + 25").replace("0..<8 where", "0..<3 where")
        text = re.sub(r"(override func setUp\(\)[^{]*\{)", r"\1 _ = Quick.one;", text, count=1)
        file.write_text(text)

def run(words, **more): return subprocess.run(words, cwd=copy, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, **more)

def main():
    words = [word for word in sys.argv[1:] if not word.startswith("--") or word == "--ids"]
    part = (1, 1)
    # Only these, by the number that --list shows.
    chosen = {int(n) for n in words.pop(words.index("--ids") + 1).split(",") if n} if "--ids" in words else set()
    words = [word for word in words if word != "--ids"]
    if "--part" in sys.argv: part = tuple(int(n) for n in words.pop().split("/"))
    found = plan_breaks(words)
    say = lambda one: f'{one["name"]}:{one["line"] + 1} {one["kind"]}: {one["words"]}'
    if "--list" in sys.argv:
        for one in found: print(one["id"], say(one))
        return
    make_copy()
    if "--write" in sys.argv: return write(found)
    made = copy / "made"
    subprocess.run(["xcodegen", "generate"], cwd=copy, check=True)
    common = ["-project", "OntoPaper.xcodeproj", "-scheme", "OntoPaper", "-derivedDataPath", str(made)]
    for turn in range(15):
        write(found)
        build = run(["xcodebuild", "build-for-testing", *common, "-destination", "generic/platform=iOS Simulator", "ARCHS=arm64", "CODE_SIGNING_ALLOWED=NO"])
        wrong = set(re.findall(r"/(OntoPaper/\S+\.swift):(\d+):\d+: error: (.*)", build.stdout))
        if not wrong: break
        dropped = 0
        for file, number, reason in wrong:
            for one in found:
                if str(one["file"]) == file and one["line"] + 1 == int(number) and not one.get("bad"): one["bad"] = reason; dropped += 1
        # The compiler can point at a later line than the one that caused it.
        if not dropped:
            for file, number, reason in wrong:
                for one in found:
                    if str(one["file"]) == file and 0 < int(number) - one["line"] - 1 < 6 and not one.get("bad"): one["bad"] = reason; dropped += 1
        print(f"build {turn + 1}: {len(wrong)} errors, {dropped} breaks dropped", flush=True)
        if not dropped: sys.exit("\n".join(map(str, wrong)))
    if build.returncode: sys.exit(build.stdout[-3000:])
    # The screen tests pay in Apple's test store, which stops answering when two phones share this Mac.
    quick = not any("UITests" in test for name in words for test in keepers[name])
    phones = [subprocess.check_output(["xcrun", "simctl", "create", f"b{n}", "iPhone 17", "com.apple.CoreSimulator.SimRuntime.iOS-26-2"], text=True).strip() for n in range(2 if quick else 1)]
    app = next(made.glob("Build/Products/*simulator/OntoPaper.app"))
    def wake(phone):
        subprocess.run(["xcrun", "simctl", "bootstatus", phone, "-b"], stdout=subprocess.DEVNULL)
        subprocess.run(["xcrun", "simctl", "install", phone, app])
        # Just after its start, a phone still loses taps. One test that doesn't count gets it going.
        if quick: return
        time.sleep(20)
        try: run(["xcodebuild", "test-without-building", *common, "-destination", f"id={phone}", "-only-testing:" + story("testSettingsAndLockedPicture")[0]], timeout=300)
        except subprocess.TimeoutExpired: pass
    for phone in phones: wake(phone)

    def test(phone, place, tests):
        for _ in range(3):
            trouble = test_once(phone, place, tests)
            # Xcode keeps a thick report of every run, and together they fill the Mac.
            if quick is False: shutil.rmtree(made / "Logs/Test", ignore_errors=True)
            # A screen test that is stopped halfway leaves a phone on which nothing starts any more, or that loses taps. An empty one doesn't.
            if trouble and not quick: subprocess.run(["xcrun", "simctl", "shutdown", phone], stderr=subprocess.DEVNULL); subprocess.run(["xcrun", "simctl", "erase", phone]); wake(phone)
            if not (trouble or "").startswith("no answer"): return trouble
        return trouble

    def test_once(phone, place, tests):
        mine = {**os.environ, "TEST_RUNNER_DEMO_BROKEN": str(place)}
        job = subprocess.Popen(["xcodebuild", "test-without-building", *common, "-destination", f"id={phone}", *("-only-testing:" + name for name in tests)],
                               cwd=copy, env=mine, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        clock = threading.Timer(600 if quick else 900, job.kill)
        clock.start()
        last, trouble, recent = "", None, collections.deque(maxlen=40)
        # The first failure is enough, so nothing after it has to run.
        for line in job.stdout:
            last = line.strip() or last
            recent.append(line.rstrip()[:200])
            hit = re.search(r"NOTICED (.*)", line) or re.search(r"(\w+\.swift:\d+: error: -\[.*)", line) or re.search(r"(Restarting after .*)", line)
            if hit and place < 0: print("\n".join(recent), flush=True)
            if hit: trouble = ("no answer to a tap: " if "can't see Pictures" in line and "HandsOnTests" in line else "") + hit[1].strip(); job.terminate(); break
        job.stdout.close()
        code = job.wait()
        clock.cancel()
        return trouble and trouble[:160] or (None if code == 0 else f"no answer, ended with {code}, {shutil.disk_usage(copy).free >> 30} GB free: {last[:120]}")

    good = [one for one in found if not one.get("bad") and (not chosen or one["id"] in chosen)]
    mine = good[part[0] - 1::part[1]]
    print(f"{len(found)} breaks, {sum("bad" in one for one in found)} don't build, {len(mine)} in this part", flush=True)
    for one in found:
        if one.get("bad"): print("  not built:", say(one), "|", one["bad"][:90])
    for name in words:
        for phone in phones:
            # The first try also wakes Apple's test store.
            for _ in range(4):
                trouble = test(phone, -1, keepers[name])
                if not trouble: break
                print(f"{name}, unbroken, once more: {trouble}", flush=True)
            if trouble: sys.exit(f"{name}: the unbroken app fails, so nothing can be learned: {trouble}")
    print("the unbroken app passes", flush=True)
    free = list(phones)
    def one_break(one):
        phone = free.pop()
        try:
            trouble = test(phone, one["id"], keepers[one["name"]])
            # On a busy Mac a test can fail by itself. Only the same failure twice counts, or everything runs once more.
            name = re.search(r"-\[(\w+)\.(\w+) (\w+)\]", trouble or "")
            if trouble and not (name and test(phone, one["id"], ["/".join(name.groups())])): trouble = test(phone, one["id"], keepers[one["name"]])
            return one, trouble
        finally: free.append(phone)
    missed = []
    with concurrent.futures.ThreadPoolExecutor(len(phones)) as crew:
        for one, trouble in crew.map(one_break, mine):
            print("UNKNOWN" if trouble and trouble.startswith("no answer") else "ok     " if trouble else "MISSED ", say(one), "|", trouble or "", flush=True)
            if not trouble: missed.append(one)
    print(f"\n{len(missed)} of {len(mine)} went unnoticed")
    for one in missed: print("  ", say(one))

main()
