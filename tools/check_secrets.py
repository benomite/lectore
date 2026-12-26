#!/usr/bin/env python3
"""Gate: refuse any API key written in a tracked file (invariant 7).

Catches strings shaped like an Anthropic, OpenAI or ElevenLabs key. Prints the
file and line, never the value. Obvious placeholders (`sk-ant-…`, `sk-xxxx`,
`your-key`, `test-key`) are ignored.

Usage: check_secrets.py [<root>]   (default: the current repository)
Exit 0 = clean, 1 = a key shape was found.
"""
import re
import subprocess
import sys
from pathlib import Path

PATTERNS = [
    ("Anthropic", re.compile(r"sk-ant-[A-Za-z0-9_-]{20,}")),
    ("OpenAI", re.compile(r"sk-(?!ant-)[A-Za-z0-9_-]{20,}")),
    ("ElevenLabs", re.compile(r"\bsk_[a-f0-9]{40,}\b")),
    ("ElevenLabs", re.compile(
        r"xi-api-key[\"']?\s*[:=]\s*[\"']?[a-f0-9]{32}\b", re.IGNORECASE)),
]
PLACEHOLDER_WORDS = ("xxx", "your", "example", "placeholder", "dummy", "fake",
                     "test", "sample", "redacted", "changeme", "0000", "1234")


def looks_placeholder(token: str) -> bool:
    low = token.lower()
    if any(w in low for w in PLACEHOLDER_WORDS):
        return True
    return len(set(low)) < 8


def scan_text(text: str):
    """Yield (line number, provider) for each real-looking key."""
    for number, line in enumerate(text.splitlines(), 1):
        for provider, pattern in PATTERNS:
            for match in pattern.finditer(line):
                if not looks_placeholder(match.group(0)):
                    yield number, provider


def tracked_files(root: Path):
    out = subprocess.run(["git", "ls-files", "-z"], cwd=root, check=True,
                         capture_output=True).stdout
    return [p for p in out.decode("utf-8", "replace").split("\0") if p]


def main(argv) -> int:
    root = Path(argv[1] if len(argv) > 1 else ".").resolve()
    found = 0
    for rel in tracked_files(root):
        path = root / rel
        try:
            data = path.read_bytes()
        except OSError:
            continue
        if b"\0" in data[:4096]:
            continue
        for number, provider in scan_text(data.decode("utf-8", "replace")):
            print(f"{rel}:{number}: looks like a {provider} API key (value not shown)")
            found += 1
    if found:
        print(f"{found} key(s) found: remove them, keep keys outside the repository.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
