#!/bin/bash
# Checks the String Catalogs against the code and against each other, after a build:
#
#   ./Tools/dev.sh build && ./Tools/check-strings.sh
#
# - every string the last build extracted from Swift (Scopa/ and the widget), and every key
#   Scopa/Content names (taglines, table lines, What's new pages), is in
#   Scopa/Localizable.xcstrings;
# - every key there, and every prompt in Scopa/InfoPlist.xcstrings, has all the app's
#   languages (LANGUAGES below: the same as `Language` and the project's knownRegions);
# - each translation keeps the key's %lld and %@, in number and kind (positional %1$@ is fine).
#
# Keys no longer in the code are counted, not failed: Xcode marks those stale itself.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
derived="$("$root/Tools/dev.sh" derived)"
python3 -I - "$derived" "$root" <<'PY'
import collections, glob, json, re, sys
derived, root = sys.argv[1], sys.argv[2]
LANGUAGES = ["fr", "it", "es", "de", "pt-BR"]

paths = glob.glob(f"{derived}/Build/Intermediates.noindex/Scopa.build/Debug-iphonesimulator/*.build/Objects-normal/*/*.stringsdata")
if not paths: sys.exit("no extracted strings: run ./Tools/dev.sh build first")
code = set()
for path in paths:
    for table, entries in json.load(open(path)).get("tables", {}).items():
        if table == "Localizable":
            code |= {entry["key"] for entry in entries if entry["key"]}

# The content files name catalog keys rather than Swift literals (Scopa/Content/README.md).
content = set()
def walk(node, field=None):
    if isinstance(node, dict):
        for key, value in node.items(): walk(value, key)
    elif isinstance(node, list):
        for value in node: walk(value, field)
    elif isinstance(node, str) and field in ("tagline", "line", "title", "body"):
        content.add(node)
for name in ("campaign.json", "releases.json"):
    walk(json.load(open(f"{root}/Scopa/Content/{name}")))
# Region titles and place names are shown as they are, in every language.
places = set()
for region in json.load(open(f"{root}/Scopa/Content/campaign.json"))["regions"]:
    places.add(region["title"])
content -= places

catalog = json.load(open(f"{root}/Scopa/Localizable.xcstrings"))["strings"]
spec = re.compile(r"%(?:\d+\$)?(lld|ld|d|@)")
def kinds(text): return collections.Counter(spec.findall(text))
def units(localization):
    if "stringUnit" in localization: yield localization["stringUnit"]["value"]
    for forms in localization.get("variations", {}).values():
        for form in forms.values(): yield from units(form)

failed = False
for key in sorted((code | content) - set(catalog)):
    print(f"not in the catalog: {key!r}"); failed = True

def check(strings, label):
    global failed
    counts = collections.Counter()
    for key, entry in strings.items():
        if entry.get("shouldTranslate") is False: continue
        localizations = entry.get("localizations", {})
        source = localizations.get("en")
        want = kinds(next(units(source)) if source else key)
        for language in LANGUAGES:
            if language not in localizations:
                print(f"missing {language} ({label}): {key!r}"); failed = True; continue
            counts[language] += 1
            plural = "variations" in localizations[language]
            for value in units(localizations[language]):
                got = kinds(value)
                # A plural's "one" may spell the number out, as the French does.
                if got != want and not (plural and got + collections.Counter({"lld": 1}) == want):
                    print(f"specifiers {language} ({label}): {key!r} -> {value!r}"); failed = True
    return counts

counts = check(catalog, "Localizable")
check(json.load(open(f"{root}/Scopa/InfoPlist.xcstrings"))["strings"], "InfoPlist")
stale = [key for key, entry in catalog.items() if entry.get("extractionState") == "stale"]
print(f"{len(code)} keys in the code, {len(content)} from Scopa/Content, {len(catalog)} in the catalog "
      f"({len(stale)} stale); translated: " + ", ".join(f"{counts[l]} {l}" for l in LANGUAGES))
sys.exit(1 if failed else 0)
PY
