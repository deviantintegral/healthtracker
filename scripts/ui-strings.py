#!/usr/bin/env python3
"""List candidate user-facing strings, grouped by area, as a Markdown inventory.

A grep over known call shapes (see SHAPES) in the app, the watch app, the Siri
intents, label scanning, HealthCore's display text and the permission prompts.
It over-collects: a reviewer drops leftover non-copy rows by hand. Standard
library only. Run from anywhere; paths are relative to the repository root.

    python3 scripts/ui-strings.py                 # Markdown to stdout
    python3 scripts/ui-strings.py --output FILE   # Markdown to FILE
"""
import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

AREAS = [
    "Log", "Add Food", "Today", "Foods", "Recipes", "Scanning", "Recipe Import",
    "Inspector", "Trends", "Weight", "Settings", "Backup", "Reminders",
    "Menus and App", "Widgets", "Watch", "Siri and Shortcuts", "HealthCore display text",
    "Permissions",
]

# A file name matching one of these (within HealthTracker/) overrides its folder.
NAME_RULES = [
    (re.compile(r"AddFood"), "Add Food"),
    (re.compile(r"Recipe(?!Import)"), "Recipes"),
]
# First matching prefix wins, so more specific prefixes come first.
FOLDERS = [
    ("HealthTracker/Log/", "Log"),
    ("HealthTracker/Foods/", "Foods"),
    ("HealthTracker/Scanning/", "Scanning"),
    ("HealthTracker/RecipeImport/", "Recipe Import"),
    ("HealthTracker/Inspector/", "Inspector"),
    ("HealthTracker/Today/", "Today"),
    ("HealthTracker/Trends/", "Trends"),
    ("HealthTracker/Weight/", "Weight"),
    ("HealthTracker/Settings/", "Settings"),
    ("HealthTracker/Health/", "Settings"),
    ("HealthTracker/Backup/", "Backup"),
    ("HealthTracker/Reminders/", "Reminders"),
    ("HealthTracker/App/", "Menus and App"),
    ("HealthTracker/Sections/", "Menus and App"),
    ("HealthTracker/Shared/", "Menus and App"),
    ("HealthTrackerWidgets/", "Widgets"),
    ("Packages/HealthCore/Sources/HealthCore/Widgets/", "Widgets"),
    ("HealthTracker/Watch/", "Watch"),
    ("HealthTrackerWatch/", "Watch"),
    ("HealthTracker/Siri/", "Siri and Shortcuts"),
    ("Packages/HealthIntents/", "Siri and Shortcuts"),
    ("Packages/HealthCore/Sources/HealthCore/Siri/", "Siri and Shortcuts"),
    ("Packages/LabelScanning/", "Scanning"),
    ("Packages/HealthCore/", "HealthCore display text"),
]

# Files where every literal is a candidate (not only known call shapes).
GENERIC_PREFIXES = (
    "HealthTracker/", "HealthTrackerWidgets/", "HealthTrackerWatch/", "Packages/HealthIntents/Sources/",
    "Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift",
    "Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift",
    "Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift",
    "Packages/HealthCore/Sources/HealthCore/Reminders/",
    "Packages/HealthCore/Sources/HealthCore/Watch/",
    "Packages/HealthCore/Sources/HealthCore/Widgets/",
)
SOURCES = [
    "HealthTracker", "HealthTrackerWidgets", "HealthTrackerWatch", "Packages/HealthIntents/Sources",
    "Packages/LabelScanning/Sources", "Packages/HealthCore/Sources",
]
EXCLUDE_FILES = re.compile(r"UITestSeed|RecipeImportSamples|UITestAppearance|SampleDishPhoto|StubCamera|DemoData|SampleData|BackupFiles")
# HealthCore folders that are data or formats, not display text.
CORE_PREFIX = "Packages/HealthCore/Sources/HealthCore/"
CORE_DATA_FOLDERS = ("Archive/", "Backup/", "Barcodes/", "ReferenceFoods/")

# (regex, kind). The first match decides the kind of a line.
SHAPES = [
    (r"\bIntentDialog\(|\bdialog:", "Siri"),
    (r"\bphrases:|\bAppShortcutPhrase|\bshortTitle:", "Siri"),
    (r"DisplayRepresentation\(|CaseDisplayRepresentation|TypeDisplayRepresentation", "Siri"),
    (r"\bUsageDescription", "permission"),
    (r"ContentUnavailableView\(", "empty state"),
    (r"\.alert\(|\.confirmationDialog\(|\balertTitle|\bconfirmationTitle", "alert"),
    (r"\.accessibilityLabel\(|\.accessibilityHint\(|\.accessibilityValue\(", "VoiceOver"),
    (r"\.help\(", "help"),
    (r"\bnavigationTitle\(|\bnavigationSubtitle\(|\.windowTitle", "title"),
    (r"\bSection\(", "header"),
    (r"\bMenu\(|\bCommandMenu\(|\bCommandGroup\(", "menu"),
    (r"\bButton\(|\bLink\(|\bShareLink\(", "button"),
    (r"\bToggle\(|\bPicker\(|\bTextField\(|\bSecureField\(|\bStepper\(|\bLabeledContent\(|\bDatePicker\(", "label"),
    (r"\bLabel\(", "label"),
    (r"\bText\(|\bLocalizedStringKey\(|\bLocalizedStringResource\(|String\(localized:", "description"),
    (r"\btitle:|\bmessage:|\bprompt:|\bplaceholder:", "other"),
]
SHAPES = [(re.compile(p), k) for p, k in SHAPES]
EXTRA_SHAPE = re.compile(r"\b(title|message|prompt|placeholder):")

# Lines with any of these are not copy.
SKIP_LINE = re.compile(
    r"accessibilityIdentifier|UserDefaults|forKey:|#Preview|\bLogger\b|\blogger\.|"
    r"\bprint\(|fatalError\(|preconditionFailure\(|assertionFailure\(|\.rawValue\b|"
    r"@AppStorage|@SceneStorage|\bos_log\(|^\s*import "
)
# SF Symbol arguments: drop the literal but keep the rest of the line.
SYMBOL_ARG = re.compile(
    r"(systemImage|systemName|symbol|image|icon)\s*:\s*\"[^\"]*\""
    r"|Image\(\s*(systemName:\s*)?\"[^\"]*\"\s*\)"
    r"|NSImage\(systemSymbolName:\s*\"[^\"]*\""
)

LANGUAGE_MODEL = re.compile(r"LanguageModelSession\(|@Guide\(|instructions")

IDENTIFIER = re.compile(r"^[a-z][A-Za-z0-9_.\-]*$")
SYMBOLISH = re.compile(r"^[a-z0-9]+(\.[a-z0-9]+)+$")
FORMAT_ONLY = re.compile(r"^[\s%@dfsl.0-9$\\()\-:/,]*$")
URLISH = re.compile(r"^[a-z]+://|^[\w\-./]+\.(swift|png|json|bin|csv|zip|rtf|plist|jpg|jpeg|txt|pdf)$")
# A literal that is only interpolations and punctuation, such as "\(a), \(b)".
ONLY_INTERPOLATION = re.compile(r"^(\\\([^)]*\)|[\s,.:;/\-])*$")


def area_for(rel: str) -> str:
    name = rel.rsplit("/", 1)[-1]
    if rel.startswith("HealthTracker/"):
        for pattern, area in NAME_RULES:
            if pattern.search(name):
                return area
    for prefix, area in FOLDERS:
        if rel.startswith(prefix):
            return area
    return "Menus and App"


def strip_comment(line: str) -> str:
    """Drop a trailing // comment that sits outside any string literal."""
    in_str = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and in_str:
            i += 2
            continue
        if c == '"':
            in_str = not in_str
        elif c == "/" and not in_str and line[i:i + 2] == "//":
            return line[:i]
        i += 1
    return line


UNIT_WORDS = {"g", "kg", "mg", "ml", "mL", "lb", "kcal", "kJ", "oz", "cal", "Cal"}


def is_copy(text: str) -> bool:
    t = text.strip()
    words = re.findall(r"[A-Za-z]{2,}", re.sub(r"\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)", " ", t))
    if t and not [w for w in words if w not in UNIT_WORDS] and "\\(" in t:
        return False
    if not t or not re.search(r"[A-Za-z]", t):
        return False
    if FORMAT_ONLY.match(t) or ONLY_INTERPOLATION.match(t) or URLISH.search(t) or SYMBOLISH.match(t):
        return False
    if IDENTIFIER.match(t) and " " not in t:
        return False
    ascii_only = re.sub(r"[^\x00-\x7f]", "", t)
    if re.fullmatch(r"[A-Za-z]{0,3}", ascii_only) and t == t.lower():  # "kg", "ml", "µg": units
        return False
    if re.match(r"-[a-z]", t) and " " not in t:  # launch arguments
        return False
    if " " not in t and (re.fullmatch(r"([A-Z][a-z0-9]+){2,}", t) or re.match(r"[\w]+-\\\(", t)):  # CamelCase ids
        return False
    if re.fullmatch(r"[A-Z0-9_]+", t) or re.match(r"HK[A-Z]\w+$", t):  # constants, HealthKit ids
        return False
    return True


def string_literals(code: str) -> list:
    """Every string literal on the line, keeping `\\(...)` interpolations (and any
    string nested inside them) verbatim."""
    found = []
    i = 0
    while i < len(code):
        if code[i] != '"':
            i += 1
            continue
        j = i + 1
        depth = 0
        while j < len(code):
            c = code[j]
            if c == "\\" and code[j + 1:j + 2] == "(":
                depth += 1
                j += 2
                continue
            if c == "\\":
                j += 2
                continue
            if depth:
                if c == "(":
                    depth += 1
                elif c == ")":
                    depth -= 1
                elif c == '"':  # a string nested in an interpolation
                    k = j + 1
                    while k < len(code) and code[k] != '"':
                        k += 2 if code[k] == "\\" else 1
                    j = k
            elif c == '"':
                break
            j += 1
        else:
            return found  # unterminated on this line (multi-line call); give up
        found.append(code[i + 1:j])
        i = j + 1
    return found


def literals(code: str) -> list:
    code = SYMBOL_ARG.sub("", code)
    return [t for t in string_literals(code) if is_copy(t)]


def kind_for(code: str) -> str:
    for pattern, kind in SHAPES:
        if pattern.search(code):
            return kind
    return "other"


def swift_files(rel_root: str):
    for path in sorted((ROOT / rel_root).rglob("*.swift")):
        rel = path.relative_to(ROOT).as_posix()
        if "/.build/" in rel or EXCLUDE_FILES.search(path.name) or "Tests/" in rel:
            continue
        if rel.startswith("Packages/HealthCore/Sources/") and not rel.startswith(CORE_PREFIX):
            continue
        if rel.startswith(CORE_PREFIX) and rel[len(CORE_PREFIX):].startswith(CORE_DATA_FOLDERS):
            continue
        yield path, rel


def scan_swift(path: Path, rel: str):
    generic = rel.startswith(GENERIC_PREFIXES)
    core_other = rel.startswith("Packages/HealthCore/") and not generic
    label_scanning = rel.startswith("Packages/LabelScanning/")
    rows = []
    lines = path.read_text(encoding="utf-8").splitlines()
    recent = (-10, "other")  # line number and kind of the last call shape seen
    in_block = False
    i = 0
    while i < len(lines):
        raw = lines[i]
        n = i + 1
        i += 1
        stripped = raw.strip()
        if in_block:
            in_block = "*/" not in stripped
            continue
        if stripped.startswith("/*"):
            in_block = "*/" not in stripped
            continue
        if stripped.startswith(("//", "*")):
            continue
        code = strip_comment(raw)
        if SKIP_LINE.search(code):
            continue
        if label_scanning and LANGUAGE_MODEL.search(code):
            continue

        # Multi-line string literal: list the opening line with its first content line.
        if code.count('"""') == 1 and not stripped.endswith('"""'):
            body, j = [], i
            while j < len(lines) and '"""' not in lines[j]:
                body.append(lines[j].strip())
                j += 1
            i = j + 1
            if label_scanning:
                continue
            first = next((b for b in body if b), "")
            if is_copy(first):
                rows.append((n, kind_for(code), [first + " …"]))
            continue

        kind = kind_for(code)
        if kind == "other" and generic and area_for(rel) == "Siri and Shortcuts":
            kind = "Siri"
        shaped = kind != "other" or EXTRA_SHAPE.search(code) is not None
        if shaped:
            recent = (n, kind)
        lits = literals(code)
        if not lits:
            continue

        if generic:
            pass
        elif core_other:
            # Other HealthCore files: localized strings and user-visible sentences only.
            sentence = any(" " in s and re.match(r"[A-Z]", s) for s in lits)
            if not (re.search(r"String\(localized:|LocalizedStringResource|errorDescription", code)
                    or (sentence and re.match(r"\s*(return|case|throw|var|let|public|static|\.)", code))):
                continue
        elif label_scanning:
            # Only what a person can see: error text and similar sentences.
            if not any(" " in s for s in lits):
                continue
        else:
            # App code: call shapes only, plus a bare literal right under one.
            bare = re.fullmatch(r"\s*\(?\s*\"[^\"]*\"\s*[,)]?\s*", code) is not None
            if not shaped and not (bare and n - recent[0] <= 2):
                continue
            if not shaped:
                kind = recent[1]
        rows.append((n, kind, lits))
    return rows


def scan_plists():
    rows = []
    plist = ROOT / "HealthTracker/Info.plist"
    if plist.exists():
        text = plist.read_text(encoding="utf-8").splitlines()
        for idx, line in enumerate(text):
            m = re.search(r"<key>(NS\w*UsageDescription)</key>", line)
            if m and idx + 1 < len(text):
                s = re.search(r"<string>(.*)</string>", text[idx + 1])
                if s:
                    rows.append(("HealthTracker/Info.plist", idx + 2, "permission", [f"{m.group(1)}: {s.group(1)}"]))
    yml = ROOT / "project.yml"
    if yml.exists():
        for idx, line in enumerate(yml.read_text(encoding="utf-8").splitlines()):
            m = re.search(r"(\w*NS\w*UsageDescription):\s*\"(.*)\"", line)
            if m:
                rows.append(("project.yml", idx + 1, "permission", [f"{m.group(1)}: {m.group(2)}"]))
    return rows


def cell(text: str) -> str:
    return text.replace("|", "\\|").replace("\n", " ")


def build():
    by_area = {a: [] for a in AREAS}
    for src in SOURCES:
        for path, rel in swift_files(src):
            area = area_for(rel)
            for n, kind, lits in scan_swift(path, rel):
                by_area[area].append((rel, n, kind, lits))
    for rel, n, kind, lits in scan_plists():
        by_area["Permissions"].append((rel, n, kind, lits))

    out = []
    counts = {}
    for area in AREAS:
        rows = sorted(by_area[area], key=lambda r: (r[0], r[1]))
        counts[area] = len(rows)
        out.append(f"## {area}\n")
        out.append("| Location | Kind | Current text | Verdict | New text | Rule |")
        out.append("| --- | --- | --- | --- | --- | --- |")
        for rel, n, kind, lits in rows:
            text = cell(" / ".join(f'"{s}"' for s in lits))
            out.append(f"| {rel}:{n} | {kind} | {text} | | | |")
        out.append("")
    return "\n".join(out), counts


def git_head() -> str:
    try:
        result = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "HEAD"],
                                capture_output=True, text=True, check=True)
        return result.stdout.strip()
    except Exception:
        return "unknown"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--output", help="write the Markdown to this file instead of stdout")
    args = parser.parse_args()
    body, counts = build()
    if args.output:
        header = (
            "# UI text inventory\n\n"
            f"Generated from commit `{git_head()}` by `python3 scripts/ui-strings.py --output <this file>`.\n"
            "It is a grep over known call shapes, so it over-collects: drop rows that are not copy.\n\n"
            "Columns: **Location** is `path:line`. **Kind** is guessed from the call shape "
            "(title, button, menu, header, description, empty state, alert, help, VoiceOver, Siri, permission, other). "
            "**Current text** lists every literal on that source line, joined with ` / `; "
            "Swift interpolation `\\(…)` is kept verbatim. **Verdict** is `keep`, `change` or `drop` (not copy: an identifier, symbol name, format string or stub data). "
            "**New text** and **Rule** (a rule from `docs/ui-text.md`) are filled in for every `change`.\n\n"
            "Out of scope: reference food names, `Credits.rtf`, UI-test seed and stub data, model prompts, "
            "log messages, identifiers and stored values.\n\n"
        )
        Path(args.output).write_text(header + body, encoding="utf-8")
        for area, count in counts.items():
            print(f"{area}: {count}", file=sys.stderr)
        print(f"Total: {sum(counts.values())}", file=sys.stderr)
    else:
        sys.stdout.write(body)
    return 0


if __name__ == "__main__":
    sys.exit(main())
