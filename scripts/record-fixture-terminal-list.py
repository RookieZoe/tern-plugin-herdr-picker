#!/usr/bin/env python3
"""Records tests/fixtures/terminal_list.luau: this machine's `hc ls --json
--all`, terminal.list line (`hc connect --json`) and `tern ls --json`, cut to
the Terminals you name and scrubbed, plus the crafted records in
tests/fixtures/terminal_list.crafted.json.

  scripts/record-fixture-terminal-list.py --keep t2c,t2q,t4s --rename my-app=web-app

--keep     the addresses to keep (live and finished ones); every other
           Terminal, and every block not attached to a kept one, is dropped
--rename   OLD=NEW, repeatable: a Space or folder name to replace everywhere
           (Space names and folders are project names; the repo is public)
--from     a folder holding ls.json, list.json and tern.json to read instead
           of running hc and tern

Scrubbing: the home folder becomes /Users/me, the user and host names `me`
and `mac`, titles are emptied, Agent status messages replaced, a
foreground's argv cut to argv[0]. tests/check.sh fails on a home folder or
machine name left in a fixture; project names are --rename's job. The
luau CLI has no file IO, so the fixture is a Luau file of string literals.
After recording, tests/terminal_list.test.luau's expectations (addresses,
block ids, statuses) follow the new recording.
"""
import argparse, copy, getpass, json, os, re, socket, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CRAFTED = os.path.join(ROOT, "tests/fixtures/terminal_list.crafted.json")
OUT = os.path.join(ROOT, "tests/fixtures/terminal_list.luau")
RPC = '{"jsonrpc":"2.0","id":1,"method":"terminal.list","params":{}}\n'


def record(src):
    if src:
        read = lambda f: open(os.path.join(src, f), encoding="utf-8").read()
        return read("ls.json"), read("list.json"), read("tern.json")
    run = lambda argv, stdin=None: subprocess.run(argv, input=stdin, capture_output=True, text=True, check=True).stdout
    return run(["hc", "ls", "--json", "--all"]), run(["hc", "connect", "--json"], RPC), run(["tern", "ls", "--json"])


def attached_to(block):
    """The address a block's command attaches to (the shapes split_command.attached reads)."""
    line = block.get("command") or " ".join(a for a in block.get("args") or [] if isinstance(a, str))
    m = re.search(r"attach\s+\"?\$1\"?'?\s+\S+\s+'?([\w-]+)'?\s*$", line) or re.search(r"hc\S*\s+attach\s+['\"]?([\w-]+)", line)
    return m.group(1) if m else None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--keep", required=True)
    ap.add_argument("--rename", action="append", default=[])
    ap.add_argument("--from", dest="src")
    a = ap.parse_args()
    keep = set(a.keep.split(","))
    ls_txt, list_txt, tern_txt = record(a.src)
    ls, rpc, tern = json.loads(ls_txt), json.loads(list_txt.splitlines()[0]), json.loads(tern_txt)
    crafted = json.load(open(CRAFTED, encoding="utf-8"))

    ls_rows = [r for r in ls["terminals"] if r["address"] in keep]
    list_rows = []
    for r in rpc["result"]["terminals"]:
        if r["address"] not in keep:
            continue
        r = copy.deepcopy(r)
        r["title"] = ""
        if isinstance(r.get("foreground"), dict) and r["foreground"].get("argv"):
            r["foreground"]["argv"] = r["foreground"]["argv"][:1]
        if isinstance(r.get("status"), dict) and "msg" in r["status"]:
            r["status"]["msg"] = "Reading the issue"
        list_rows.append(r)
    blocks = []
    for s in tern["sessions"]:
        for t in s["tabs"]:
            for b in t["blocks"]:
                if b.get("live") and attached_to(b) in keep:
                    blocks.append(dict(b, title=""))
    missing = keep - {r["address"] for r in ls_rows}
    if missing:
        sys.exit("not in hc ls --all: " + ", ".join(sorted(missing)))

    def scrub(o):
        s = json.dumps(o, ensure_ascii=False)
        pairs = [(os.path.expanduser("~"), "/Users/me")]
        pairs += [tuple(p.split("=", 1)) for p in a.rename]
        pairs += [(getpass.getuser() + "@" + socket.gethostname().split(".")[0], "me@mac"),
                  (socket.gethostname().split(".")[0], "mac")]
        for old, new in pairs:
            s = s.replace(old, new)
        return json.loads(s)

    hc_ls = scrub({"hidden_finished": 0, "terminals": ls_rows + crafted["ls"]})
    term_list = scrub({"id": 1, "jsonrpc": "2.0", "result": {"hidden_finished": 0, "machines": [], "terminals": list_rows + crafted["list"]}})
    tern_ls = scrub({"sessions": [{"id": 1, "name": "work", "shown": True, "tabs": [
        {"id": 2, "number": 1, "name": "recorded", "shown": True, "zoomed": False, "blocks": blocks},
        {"id": 3, "number": 2, "name": "crafted", "shown": True, "zoomed": False, "blocks": crafted["blocks"]},
    ]}]})

    def lit(s):
        assert "]==]" not in s
        return "[==[" + s + "]==]"

    with open(OUT, "w", encoding="utf-8") as f:
        f.write(f"""--!strict
-- Recorded by scripts/record-fixture-terminal-list.py (see it for the
-- scrubbing), plus the crafted records of terminal_list.crafted.json.
--   ls      `hc ls --json --all`
--   list    the terminal.list line `hc connect --json` answers
--   tern_ls `tern ls --json`: the recorded tab, then the crafted one
return {{
	ls = {lit(json.dumps(hc_ls, ensure_ascii=False))},
	list = {lit(json.dumps(term_list, ensure_ascii=False) + chr(10))},
	tern_ls = {lit(json.dumps(tern_ls, ensure_ascii=False, indent=2))},
}}
""")
    print("wrote", os.path.relpath(OUT, ROOT), f"({len(ls_rows)} recorded, {len(crafted['ls'])} crafted Terminals, {len(blocks)} recorded blocks)")


main()
