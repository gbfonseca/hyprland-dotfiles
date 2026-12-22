#!/usr/bin/env bash
# Toggle MangoHud / mangoapp visibility by commenting/uncommenting `no_display`
# in Goverlay's MangoHud.conf.

set -euo pipefail

CONF="${MANGOHUD_CONFIGFILE:-$HOME/.config/MangoHud/MangoHud.conf}"

if [[ ! -f "$CONF" ]]; then
    exit 0
fi

python3 - "$CONF" <<'EOF'
import pathlib, re, sys

p = pathlib.Path(sys.argv[1])
lines = p.read_text(encoding="utf-8").splitlines(keepends=True)

found = False
for i, line in enumerate(lines):
    if re.match(r"^\s*no_display\s*$", line):
        lines[i] = "#no_display\n" if line.endswith("\n") else "#no_display"
        found = True
        break
    if re.match(r"^\s*#\s*no_display\s*$", line):
        lines[i] = "no_display\n" if line.endswith("\n") else "no_display"
        found = True
        break

if not found:
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append("no_display\n")

p.write_text("".join(lines), encoding="utf-8")
EOF
