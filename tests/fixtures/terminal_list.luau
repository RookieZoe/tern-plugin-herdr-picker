--!strict
-- Recorded by scripts/record-fixture-terminal-list.py (see it for the
-- scrubbing), plus the crafted records of terminal_list.crafted.json.
--   ls      `hc ls --json --all`
--   list    the terminal.list line `hc connect --json` answers
--   tern_ls `tern ls --json`: the recorded tab, then the crafted one
return {
	ls = [==[{"hidden_finished": 0, "terminals": [{"address": "t2c", "agent": "zsh", "cwd": "/Users/me/src/web-app", "state": "live", "turn": 25, "where": "web-app / 1"}, {"address": "t2q", "agent": "claude-code", "cwd": "/Users/me/src/docs", "state": "live", "status": "idle", "turn": 1, "where": "docs / 1"}, {"address": "t4s", "agent": "zsh", "cwd": "/Users/me/src/scratch", "exit_code": 0, "reason": "exited", "state": "finished", "turn": 33}, {"address": "t51", "agent": "antigravity", "cwd": "/Users/me/src/notes", "state": "live", "status": "done", "turn": 3, "where": "notes / 1"}, {"address": "t53", "agent": "claude-code", "cwd": "/Users/me/src/herdr-picker", "state": "live", "status": "working", "turn": 54, "where": "herdr-picker / 1"}, {"address": "t5j", "agent": "omp", "cwd": "/Users/me/src/herdr-picker", "state": "live", "status": "idle", "turn": 0}, {"address": "t60", "agent": "zsh", "cwd": "/Users/me/src/game", "state": "live", "turn": 0}, {"address": "t61", "agent": "zsh", "cwd": "/Users/me/src/game/assets", "state": "live", "turn": 0}, {"address": "t62", "agent": "zsh", "cwd": "/Users/me/src/game", "state": "live", "turn": 0}, {"address": "t63", "agent": "zsh", "cwd": "/Users/me/src/api", "state": "live", "turn": 0, "name": "hp-0123456789abcdef"}]}]==],
	list = [==[{"id": 1, "jsonrpc": "2.0", "result": {"hidden_finished": 0, "machines": [], "terminals": [{"address": "t2c", "argv": ["/bin/zsh", "-l"], "cols": 109, "created_ms": 1794583111683, "cwd": "/Users/me/src/web-app", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["/bin/zsh"], "cwd": "/Users/me/src/web-app", "name": "zsh", "pid": 1918}, "identity": "ghostty", "keep": true, "labels": {"herdr.seen": "25", "herdr.space": "spfc40c42eaf3c0dca36f252094fb039d5", "herdr.tab": "tb60aaf8bd84a42645d04030f3df203c44", "where": "web-app / 1"}, "name": null, "notify": true, "parent": null, "pid": 1918, "reason": null, "reported": true, "rm": false, "rows": 74, "screen": "exact", "signal": null, "state": "live", "status": null, "status_ms": 1796709071493, "template": null, "title": "", "turn": 25}, {"address": "t2q", "argv": ["/bin/zsh", "-l"], "cols": 200, "created_ms": 1795157437567, "cwd": "/Users/me/src/docs", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["claude"], "cwd": "/Users/me/src/docs", "name": "2.1.330", "pid": 48836}, "identity": "ghostty", "keep": true, "labels": {"herdr.seen": "1", "herdr.space": "spfff28d8374dcbb8a7d61da8afe5cc3d1", "where": "docs / 1"}, "name": null, "notify": true, "parent": null, "pid": 41978, "reason": null, "reported": true, "rm": false, "rows": 120, "screen": "exact", "signal": null, "state": "live", "status": {"app": "claude-code", "state": "idle"}, "status_ms": 1795433293722, "template": null, "title": "", "turn": 1}, {"address": "t51", "argv": ["/bin/zsh", "-l"], "cols": 107, "created_ms": 1796963255830, "cwd": "/Users/me/src/notes", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["agy"], "cwd": "/Users/me/src/notes", "name": "agy", "pid": 35327}, "identity": "ghostty", "keep": true, "labels": {"herdr.space": "sp88f70b78a38a4d4e61ce9c716a4f905d", "herdr.tab": "tb9ffa344c299d56ee3569f3892eb8b720", "where": "notes / 1"}, "name": null, "notify": true, "parent": null, "pid": 35246, "reason": null, "reported": true, "rm": false, "rows": 74, "screen": "exact", "signal": null, "state": "live", "status": {"app": "antigravity", "msg": "Reading the issue", "state": "done"}, "status_ms": 1796979005839, "template": null, "title": "", "turn": 3}, {"address": "t53", "argv": ["/bin/zsh", "-l"], "cols": 100, "created_ms": 1796963985220, "cwd": "/Users/me/src/herdr-picker", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["claude"], "cwd": "/Users/me/src/herdr-picker", "name": "2.1.345", "pid": 36987}, "identity": "ghostty", "keep": true, "labels": {"herdr.space": "sp3e5020dc01465483e21c2d2a9a64005d", "herdr.tab": "tbcf18583ce5fc4d96b460717e573b770b", "where": "herdr-picker / 1"}, "name": null, "notify": true, "parent": null, "pid": 36819, "reason": null, "reported": true, "rm": false, "rows": 74, "screen": "exact", "signal": null, "state": "live", "status": {"app": "claude-code", "msg": "Reading the issue", "state": "working"}, "status_ms": 1796980410916, "template": null, "title": "", "turn": 54}, {"address": "t5j", "argv": ["/bin/zsh", "-l"], "cols": 200, "created_ms": 1796970781608, "cwd": "/Users/me/src/herdr-picker", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["omp"], "cwd": "/Users/me/src/herdr-picker", "name": "19.4.11", "pid": 67665}, "identity": "ghostty", "keep": true, "labels": {"herdr.space": "sp3e5020dc01465483e21c2d2a9a64005d", "herdr.tab": "tb4e038f84b8d3e2696218e388493170b9"}, "name": null, "notify": true, "parent": null, "pid": 67532, "reason": null, "reported": true, "rm": false, "rows": 120, "screen": "exact", "signal": null, "state": "live", "status": {"app": "omp", "state": "idle"}, "status_ms": 1796970782991, "template": null, "title": "", "turn": 0}, {"address": "t60", "argv": ["/bin/zsh", "-l"], "cols": 109, "created_ms": 1794583111683, "cwd": "/Users/me/src/game", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["/bin/zsh", "-l"], "cwd": "/Users/me/src/game", "name": "zsh", "pid": 1918}, "identity": "ghostty", "keep": true, "labels": {"herdr.space": "sp44444444444444444444444444444444", "herdr.tab": "tbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}, "name": null, "notify": true, "parent": null, "pid": 1918, "reason": null, "reported": true, "rm": false, "rows": 74, "screen": "exact", "signal": null, "state": "live", "status": null, "status_ms": 1796709071493, "template": null, "title": "", "turn": 25}, {"address": "t61", "argv": ["/bin/zsh", "-l"], "cols": 109, "created_ms": 1794583111683, "cwd": "/Users/me/src/game/assets", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["nvim", "map.txt"], "cwd": "/Users/me/src/game/assets", "name": "nvim", "pid": 1918}, "identity": "ghostty", "keep": true, "labels": {"herdr.space": "sp44444444444444444444444444444444", "herdr.tab": "tbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}, "name": null, "notify": true, "parent": null, "pid": 1918, "reason": null, "reported": true, "rm": false, "rows": 74, "screen": "exact", "signal": null, "state": "live", "status": null, "status_ms": 1796709071493, "template": null, "title": "", "turn": 25}, {"address": "t62", "argv": ["/bin/zsh", "-l"], "cols": 109, "created_ms": 1794583111683, "cwd": "/Users/me/src/game", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["/bin/zsh", "-l"], "cwd": "/Users/me/src/game", "name": "zsh", "pid": 1918}, "identity": "ghostty", "keep": true, "labels": {"herdr.space": "sp44444444444444444444444444444444", "herdr.tab": "tbaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}, "name": null, "notify": true, "parent": null, "pid": 1918, "reason": null, "reported": true, "rm": false, "rows": 74, "screen": "exact", "signal": null, "state": "live", "status": null, "status_ms": 1796709071493, "template": null, "title": "", "turn": 25}, {"address": "t63", "argv": ["/bin/zsh", "-l"], "cols": 109, "created_ms": 1794583111683, "cwd": "/Users/me/src/api", "die_with_parent": false, "exit_code": null, "finished_ms": null, "foreground": {"argv": ["/opt/homebrew/bin/codex"], "cwd": "/Users/me/src/api", "name": "codex", "pid": 1918}, "identity": "ghostty", "keep": true, "labels": {"herdr.space": "sp55555555555555555555555555555555", "herdr.tab": "tb66666666666666666666666666666666"}, "name": "hp-0123456789abcdef", "notify": true, "parent": null, "pid": 1918, "reason": null, "reported": true, "rm": false, "rows": 74, "screen": "exact", "signal": null, "state": "live", "status": null, "status_ms": 1796709071493, "template": null, "title": "", "turn": 25}]}}
]==],
	tern_ls = [==[{
  "sessions": [
    {
      "id": 1,
      "name": "work",
      "shown": true,
      "tabs": [
        {
          "id": 2,
          "number": 1,
          "name": "recorded",
          "shown": true,
          "zoomed": false,
          "blocks": [
            {
              "id": 5265629904941,
              "title": "",
              "cwd": "/Users/me/src/notes",
              "program": "/bin/zsh",
              "args": [
                "-l",
                "-c",
                "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' '/Users/me/.local/bin/hc' t51"
              ],
              "command": "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' '/Users/me/.local/bin/hc' t51",
              "cols": 107,
              "rows": 74,
              "exited": null,
              "keep_open": false,
              "focused": true,
              "live": true
            },
            {
              "id": 5312874545153,
              "title": "",
              "cwd": "/Users/me/src/herdr-picker",
              "program": "/bin/zsh",
              "args": [
                "-c",
                "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' /Users/me/.local/bin/hc t53"
              ],
              "command": "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' /Users/me/.local/bin/hc t53",
              "cols": 100,
              "rows": 74,
              "exited": null,
              "keep_open": false,
              "focused": true,
              "live": true
            },
            {
              "id": 4758823763978,
              "title": "",
              "cwd": "/Users/me/src/web-app",
              "program": "/bin/zsh",
              "args": [
                "-l",
                "-c",
                "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' '/Users/me/.local/bin/hc' t2c"
              ],
              "command": "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' '/Users/me/.local/bin/hc' t2c",
              "cols": 109,
              "rows": 74,
              "exited": null,
              "keep_open": false,
              "focused": true,
              "live": true
            }
          ]
        },
        {
          "id": 3,
          "number": 2,
          "name": "crafted",
          "shown": true,
          "zoomed": false,
          "blocks": [
            {
              "id": 932007903237,
              "title": "",
              "cwd": "/Users/me/src/docs",
              "program": "",
              "args": [
                "-c",
                "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' /Users/me/.local/bin/hc t53"
              ],
              "command": "/bin/sh -c 'printf '\\''\\033]7501;state=idle\\007'\\''; exec \"$0\" attach \"$1\"' /Users/me/.local/bin/hc t53",
              "git": "/Users/me/src/docs",
              "cols": 0,
              "rows": 0,
              "exited": null,
              "keep_open": false,
              "focused": false,
              "live": false
            },
            {
              "id": 5265629904930,
              "title": "",
              "cwd": "/Users/me/src/scratch",
              "program": "/bin/zsh",
              "args": [
                "-l"
              ],
              "command": null,
              "cols": 300,
              "rows": 74,
              "exited": null,
              "keep_open": false,
              "focused": true,
              "live": true
            },
            {
              "id": 5312874545999,
              "title": "codex",
              "cwd": "/Users/me/src/api",
              "program": "/bin/zsh",
              "args": [
                "-l",
                "-c",
                "/bin/sh -c 'n=\"$1\"\n\"$0\" run --bg --keep --no-parent --name \"$n\" --cwd \"$2\" --label \"herdr.space=$3\" --label \"herdr.tab=$4\" >/dev/null || {\n\tprintf '\\''\\nhc run failed; press Enter to close. '\\''; read _; exit 1; }\n[ -z \"$5\" ] || \"$0\" send \"$n\" \"$5\" >/dev/null\nprintf '\\''\\033]7501;state=idle\\007'\\''\nexec \"$0\" attach \"$n\"' /Users/me/.local/bin/hc hp-0123456789abcdef /Users/me/src/api sp55555555555555555555555555555555 tb66666666666666666666666666666666 codex"
              ],
              "command": "/bin/sh -c 'n=\"$1\"\n\"$0\" run --bg --keep --no-parent --name \"$n\" --cwd \"$2\" --label \"herdr.space=$3\" --label \"herdr.tab=$4\" >/dev/null || {\n\tprintf '\\''\\nhc run failed; press Enter to close. '\\''; read _; exit 1; }\n[ -z \"$5\" ] || \"$0\" send \"$n\" \"$5\" >/dev/null\nprintf '\\''\\033]7501;state=idle\\007'\\''\nexec \"$0\" attach \"$n\"' /Users/me/.local/bin/hc hp-0123456789abcdef /Users/me/src/api sp55555555555555555555555555555555 tb66666666666666666666666666666666 codex",
              "cols": 107,
              "rows": 74,
              "exited": null,
              "keep_open": false,
              "focused": true,
              "live": true
            }
          ]
        }
      ]
    }
  ]
}]==],
}
