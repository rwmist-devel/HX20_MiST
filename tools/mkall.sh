#!/bin/bash
# Writes the projects and the PLLs of the four boards (boards/<board>/)
set -e
cd "$(dirname "$0")/.."
python3 tools/mkboards.py . hx20 hx20_mist_top hx20.sdc "1/1|50/27" "1/2|25/27"
