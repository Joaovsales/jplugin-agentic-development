#!/usr/bin/env bash
# Public release media contract (specs/solar-system-viewer.md AC1):
# scripts/map_assets.py validates docs/map/assets/manifest.json and all 24
# committed media derivatives offline, enforces dimensions, channels, projection,
# attribution, byte caps, and fails closed on missing, unlisted, symlinked,
# duplicated, private, or oversized assets.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MAP_ASSETS="$(under_test scripts/map_assets.py)"
ASSETS_DIR="$(under_test docs/map/assets)"

begin_case "public release pack: repository offline validation"
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$REPO_ROOT"
assert_exit 0 "repo manifest and all 24 derivatives validate offline"
assert_contains "$output" "24 assets" "validator reports 24 release assets"

run "$TEST_PYTHON" -c '
import json, pathlib, subprocess, sys
sys.path.insert(0, str(pathlib.Path(sys.argv[1]).parent))
import map_assets
repo = pathlib.Path(sys.argv[2])
tracked = {p for p in subprocess.run(["git", "-C", str(repo), "ls-files", "-z"], check=True, capture_output=True).stdout.decode("utf-8").split("\0") if p}
res = map_assets.validate_map_assets(repo, tracked)
proj = map_assets.build_pilot_assets(res)
assert proj["schema_version"] == 1
assert sorted(proj["bodies"]) == sorted(["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune", "europa"])
std = ["mercury", "venus", "earth", "mars", "uranus", "neptune"]
paths = [proj["bodies"][b]["overview"]["path"] for b in std]
assert len(set(paths)) == 6, paths
for b in std:
    body = proj["bodies"][b]
    assert body["profile"] == "standard_globe"
    assert body["inspection"] is None and body["ring"] is None
    assert body["overview"]["path"].startswith("assets/")
assert proj["bodies"]["jupiter"]["profile"] == "gas_giant" and proj["bodies"]["jupiter"]["ring"] is None
assert proj["bodies"]["saturn"]["profile"] == "gas_giant" and proj["bodies"]["saturn"]["ring"] is not None
assert proj["bodies"]["europa"]["profile"] == "icy_rock" and proj["bodies"]["europa"]["ring"] is None
assert len(proj["photos"]) == 4
for cid, card in proj["photos"].items():
    assert card["preview"]["path"].startswith("assets/")
    assert card["inspection"]["path"].startswith("assets/")
    assert card["alt"] and card["caption"]
print("projection ok")
' "$MAP_ASSETS" "$REPO_ROOT"
assert_exit 0 "pilotAssets projection expands bodies and photos with relative URLs"
assert_contains "$output" "projection ok" "projection assertions pass"

make_fixture() {
  local dst
  dst="$(fixture_repo)"
  mkdir -p "$dst/docs/map"
  cp -R "$ASSETS_DIR" "$dst/docs/map/assets"
  git -C "$dst" add -A
  git -C "$dst" commit -qm "seed assets"
  printf '%s\n' "$dst"
}

begin_case "fail closed: invalid media, missing coverage, budgets, paths, and metadata"

FX="$(make_fixture)"
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX"
assert_exit 0 "fixture baseline validates"

# 1. Missing declared binary
FX_MISS="$(make_fixture)"
rm "$FX_MISS/docs/map/assets/mars/base-1k.webp"
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_MISS"
assert_exit 1 "missing declared binary fails"

# 2. Untracked binary
FX_UNTRACKED="$(make_fixture)"
git -C "$FX_UNTRACKED" rm --cached -q "docs/map/assets/mercury/base-1k.webp"
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_UNTRACKED"
assert_exit 1 "untracked binary fails"

# 3. Symlinked binary
FX_SYM="$(make_fixture)"
rm "$FX_SYM/docs/map/assets/venus/base-1k.webp"
ln -s "$FX_SYM/docs/map/assets/earth/base-1k.webp" "$FX_SYM/docs/map/assets/venus/base-1k.webp"
git -C "$FX_SYM" add "docs/map/assets/venus/base-1k.webp"
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_SYM"
assert_exit 1 "symlinked asset fails"

# 4. Unexpected extra binary under docs/map/assets/
FX_EXTRA="$(make_fixture)"
cp "$FX_EXTRA/docs/map/assets/mars/base-1k.webp" "$FX_EXTRA/docs/map/assets/mars/extra.webp"
git -C "$FX_EXTRA" add "docs/map/assets/mars/extra.webp"
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_EXTRA"
assert_exit 1 "unexpected extra binary fails"

# 5. Dimension mismatch
FX_DIM="$(make_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["assets"]["mercury-base-1k"]["width"] = 512
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_DIM"
git -C "$FX_DIM" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_DIM"
assert_exit 1 "dimension mismatch fails"

# 6. Exceeded byte cap
FX_SIZE="$(make_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["assets"]["mars-base-1k"]["max_bytes"] = 100
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_SIZE"
git -C "$FX_SIZE" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_SIZE"
assert_exit 1 "exceeded max_bytes fails"

# 7. Duplicate globe file across two standard planets
FX_DUP="$(make_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["bodies"]["venus"]["overview"] = m["bodies"]["mercury"]["overview"]
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_DUP"
git -C "$FX_DUP" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_DUP"
assert_exit 1 "duplicate globe file across planets fails"

# 8. Missing planet coverage
FX_COV="$(make_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
del m["bodies"]["neptune"]
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_COV"
git -C "$FX_COV" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_COV"
assert_exit 1 "missing planet coverage fails"

# 9. Duplicate JSON keys
FX_DUPKEY="$(make_fixture)"
printf '{"schema_version":1,"schema_version":1,"assets":{},"bodies":{},"photos":{}}\n' > "$FX_DUPKEY/docs/map/assets/manifest.json"
git -C "$FX_DUPKEY" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_DUPKEY"
assert_exit 1 "duplicate JSON keys fail"

# 10. Unsafe path traversal / external URL
FX_PATH="$(make_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["assets"]["mars-base-1k"]["path"] = "../mars/base-1k.webp"
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_PATH"
git -C "$FX_PATH" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_PATH"
assert_exit 1 "traversal path fails"

# 11. Prohibited private metadata in manifest string
FX_PRIV="$(make_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["assets"]["mars-base-1k"]["transformations"] = ["From /home/joaosouto/AssetsLibrary/local.jpg"]
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_PRIV"
git -C "$FX_PRIV" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_PRIV"
assert_exit 1 "private path in manifest fails"

# 12. Prohibited EXIF/text metadata embedded in binary image
FX_EXIF="$(make_fixture)"
"$TEST_PYTHON" -c 'import sys
from PIL import Image, PngImagePlugin
p = sys.argv[1] + "/docs/map/assets/jupiter/detail-1k.png"
with Image.open(p) as im:
    info = PngImagePlugin.PngInfo()
    info.add_text("Source", "/home/joaosouto/private")
    im.save(p, format="PNG", pnginfo=info)' "$FX_EXIF"
git -C "$FX_EXIF" add docs/map/assets/jupiter/detail-1k.png
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_EXIF"
assert_exit 1 "prohibited metadata inside image binary fails"

finish
