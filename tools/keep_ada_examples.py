#!/usr/bin/env python3
"""Fill a local folder with short Ada examples that compile.

The Ada text is downloaded from AdaCore Learn. It is not written into the
Pocket Mind repository, and it is not offered under the MIT license.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request

LEARN = "https://raw.githubusercontent.com/AdaCore/learn/main/content/courses/intro-to-ada/chapters/"
CHAPTERS = (
    "introduction.rst",
    "imperative_language.rst",
    "strongly_typed_language.rst",
    "subprograms.rst",
    "records.rst",
    "more_about_types.rst",
    "more_about_records.rst",
)
TRAINING = (
    "https://raw.githubusercontent.com/AdaCore/training_material/master/courses/advanced_exception_analysis/examples/main.adb",
)
KEEP = 8
MAX_LINES = 40


def is_hello(name, text):
    low_name = name.lower()
    low = text.lower()
    if "hello" in low_name:
        return True
    if "hello, world" in low or "hello world" in low or 'hello"' in low:
        return True
    if re.search(r"procedure\s+hello\b", low):
        return True
    return False


def unit_name(text):
    match = re.search(r"(?m)^\s*procedure\s+([A-Za-z][A-Za-z0-9_]*)\s+is\b", text)
    if not match:
        return ""
    return match.group(1)


def standalone(text):
    if text.count("\n") + 1 > MAX_LINES:
        return False
    if "begin" not in text.lower() or not unit_name(text):
        return False
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped.lower().startswith("with "):
            continue
        lib = stripped.split()[1].rstrip(";")
        if not (lib.startswith("Ada") or lib.startswith("Interfaces") or lib.startswith("System")):
            return False
    return True


def blocks_from_rst(text, source):
    found = []
    lines = text.splitlines()
    i = 0
    while i < len(lines):
        if re.match(r"\.\. code(?::-block)?::\s+ada\b", lines[i].strip()):
            i += 1
            body = []
            while i < len(lines) and lines[i].strip() == "":
                i += 1
            while i < len(lines):
                line = lines[i]
                if line.strip() == "":
                    body.append("")
                    i += 1
                    continue
                if line.startswith(" ") or line.startswith("\t"):
                    body.append(line[4:] if line.startswith("    ") else line.lstrip())
                    i += 1
                    continue
                break
            while body and body[-1] == "":
                body.pop()
            code = "\n".join(body).strip() + "\n"
            if code.strip():
                found.append((code, source))
            continue
        i += 1
    return found


def write_notice(dest, kept):
    notice = """These files were downloaded onto this computer by tools/fetch-ada-examples.sh.
They are not part of Pocket Mind and they are not under the MIT license.

AdaCore Learn course text
https://github.com/AdaCore/learn
The Learn repository is published under Creative Commons Attribution 4.0
(CC BY 4.0): https://creativecommons.org/licenses/by/4.0/

This folder keeps that course text as CC BY-SA 4.0 as well, so it is not
relicensed as MIT:
https://creativecommons.org/licenses/by-sa/4.0/
AdaCore is the creator. Each .gpr file in verified/ was generated on this
computer so gprbuild could check the body. The .adb text is the course text.

Rosetta Code is not downloaded. A full dump is a separate large archive.
"""
    if not kept:
        notice += "\nNo example compiled. Auto can still run, without these shapes.\n"
    with open(os.path.join(dest, "NOTICE.txt"), "w", encoding="utf-8") as handle:
        handle.write(notice)


def compile_one(work, unit, code):
    filename = unit.lower() + ".adb"
    os.makedirs(work, exist_ok=True)
    with open(os.path.join(work, filename), "w", encoding="utf-8") as handle:
        handle.write(code if code.endswith("\n") else code + "\n")
    gpr = (
        "project Ex is\n"
        '   for Main use ("%s");\n'
        '   for Source_Dirs use (".");\n'
        "end Ex;\n" % filename
    )
    with open(os.path.join(work, "ex.gpr"), "w", encoding="utf-8") as handle:
        handle.write(gpr)
    try:
        subprocess.run(
            ["gprbuild", "-p", "-P", "ex.gpr", "--relocate-build-tree=build"],
            cwd=work,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=30,
            check=True,
        )
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired, FileNotFoundError):
        return False
    return True


def download(url, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    try:
        with urllib.request.urlopen(url, timeout=40) as response:
            data = response.read()
    except Exception as err:
        print("download failed: %s (%s)" % (url, err))
        return False
    with open(path, "wb") as handle:
        handle.write(data)
    return True


def self_test():
    hello = "procedure Hello is\nbegin\n   null;\nend Hello;\n"
    other = "procedure Range_Demo is\n   type Small is range 1 .. 3;\nbegin\n   null;\nend Range_Demo;\n"
    assert is_hello("Hello", hello)
    assert not is_hello("Range_Demo", other)
    assert standalone(other)
    assert not standalone("begin\n   null;\nend;\n")
    sample = ".. code:: ada\n\n    procedure Range_Demo is\n    begin\n       null;\n    end Range_Demo;\n\nNext\n"
    got = blocks_from_rst(sample, "sample")
    assert len(got) == 1 and "procedure Range_Demo" in got[0][0]
    print("keep-ada self-test ok")


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--self-test":
        self_test()
        return 0
    dest = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Desktop/ada-corpus")
    os.makedirs(dest, exist_ok=True)
    source_dir = os.path.join(dest, "sources")
    verified = os.path.join(dest, "verified")
    if os.path.isdir(verified):
        shutil.rmtree(verified)
    os.makedirs(verified, exist_ok=True)
    os.makedirs(source_dir, exist_ok=True)
    candidates = []
    for chapter in CHAPTERS:
        path = os.path.join(source_dir, "learn", chapter)
        url = LEARN + chapter
        if download(url, path):
            text = open(path, encoding="utf-8", errors="replace").read()
            candidates.extend(blocks_from_rst(text, url))
    for url in TRAINING:
        path = os.path.join(source_dir, "training_material", os.path.basename(url))
        if download(url, path):
            text = open(path, encoding="utf-8", errors="replace").read()
            candidates.append((text if text.endswith("\n") else text + "\n", url))
    seen = set()
    kept = []
    ordered = sorted(candidates, key=lambda item: (unit_name(item[0]) == "Main", len(item[0])))
    for code, source in ordered:
        if len(kept) >= KEEP:
            break
        name = unit_name(code)
        if not name or not standalone(code) or is_hello(name, code):
            continue
        key = re.sub(r"\s+", " ", code).strip()
        if key in seen or name in {item[0] for item in kept}:
            continue
        seen.add(key)
        work = tempfile.mkdtemp(prefix="ada-ex-")
        try:
            if not compile_one(work, name, code):
                continue
        finally:
            shutil.rmtree(work, ignore_errors=True)
        slot = "ex%02d_%s" % (len(kept) + 1, name.lower())
        folder = os.path.join(verified, slot)
        os.makedirs(folder, exist_ok=True)
        filename = name.lower() + ".adb"
        with open(os.path.join(folder, filename), "w", encoding="utf-8") as handle:
            handle.write(code if code.endswith("\n") else code + "\n")
        gpr_name = "ex.gpr"
        with open(os.path.join(folder, gpr_name), "w", encoding="utf-8") as handle:
            handle.write(
                "project Ex is\n   for Main use (\"%s\");\n   for Source_Dirs use (\".\");\nend Ex;\n" % filename
            )
        with open(os.path.join(folder, "SOURCE.txt"), "w", encoding="utf-8") as handle:
            handle.write(source + "\nCC BY 4.0 upstream, kept here as CC BY-SA 4.0, not MIT.\n")
        kept.append((name, filename, source))
    write_notice(dest, kept)
    with open(os.path.join(dest, "INDEX.txt"), "w", encoding="utf-8") as handle:
        handle.write("count %d\n" % len(kept))
        for name, filename, source in kept:
            handle.write("%s %s %s\n" % (name, filename, source))
    print("ada examples: %d verified in %s" % (len(kept), dest))
    if not kept:
        print("no example compiled. Auto continues without them.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
