#!/usr/bin/env python3
"""Lists every remotely editable text: each `_t('key', 'default')` call in
lib/ becomes an entry the supervisor panel offers, with the built-in text as
its default. Run after adding texts; fails when one key has two defaults.

    python3 tool/text_catalog.py
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "backend" / "static" / "admin" / "texts.json"

# _t('key', 'part' 'part' ...) with Dart single-quoted literals, any spacing.
LITERAL = r"'(?:[^'\\]|\\.)*'"
CALL = re.compile(
    r"_t\(\s*'([a-z0-9_.]+)'\s*,\s*((?:" + LITERAL + r"\s*)+)\)", re.S
)


def unquote(literals: str) -> str:
    parts = re.findall(LITERAL, literals)
    text = "".join(part[1:-1] for part in parts)
    return text.replace("\\'", "'").replace("\\$", "$").replace("\\n", "\n")


def main() -> int:
    entries: dict[str, dict] = {}
    errors = []
    for path in sorted((ROOT / "lib").glob("*.dart")):
        source = path.read_text(encoding="utf-8")
        for match in CALL.finditer(source):
            key, default = match.group(1), unquote(match.group(2))
            line = source.count("\n", 0, match.start()) + 1
            where = f"{path.name}:{line}"
            if key in entries and entries[key]["default"] != default:
                errors.append(
                    f"{key}: {entries[key]['default']!r} ({entries[key]['where']})"
                    f" vs {default!r} ({where})"
                )
                continue
            entries.setdefault(key, {"default": default, "where": where})
    if errors:
        print("Keys with different defaults:\n  " + "\n  ".join(errors))
        return 1
    catalog = [
        {
            "key": key,
            "default": value["default"],
            "group": key.split(".")[0],
            "placeholders": sorted(set(re.findall(r"\{(\w+)\}", value["default"]))),
        }
        for key, value in sorted(entries.items())
    ]
    OUT.write_text(
        json.dumps(catalog, ensure_ascii=False, indent=1) + "\n", encoding="utf-8"
    )
    print(f"{len(catalog)} texts -> {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
