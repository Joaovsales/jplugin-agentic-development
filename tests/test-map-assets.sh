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
BUILD="$(under_test scripts/build-map.py)"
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
m["assets"]["mars-base-1k"]["transformations"] = ["From /home/example/AssetsLibrary/local.jpg"]
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_PRIV"
git -C "$FX_PRIV" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_PRIV"
assert_exit 1 "private path in manifest fails"

# 12. Prohibited EXIF/text metadata embedded in binary image (pure stdlib PNG tEXt chunk)
FX_EXIF="$(make_fixture)"
"$TEST_PYTHON" -c 'import pathlib, struct, sys, zlib
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/jupiter/detail-1k.png"
raw = p.read_bytes()
payload = b"Source\x00/home/example/private"
chunk = struct.pack(">I", len(payload)) + b"tEXt" + payload + struct.pack(">I", zlib.crc32(b"tEXt" + payload) & 0xFFFFFFFF)
p.write_bytes(raw[:-12] + chunk + raw[-12:])' "$FX_EXIF"
git -C "$FX_EXIF" add docs/map/assets/jupiter/detail-1k.png
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_EXIF"
assert_exit 1 "prohibited metadata inside image binary fails"

# 13. Swapped globe asset IDs or credits across planets fail validation
FX_SWAP="$(make_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["bodies"]["earth"]["overview"], m["bodies"]["mars"]["overview"] = m["bodies"]["mars"]["overview"], m["bodies"]["earth"]["overview"]
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_SWAP"
git -C "$FX_SWAP" add docs/map/assets/manifest.json
run "$TEST_PYTHON" "$MAP_ASSETS" --repo "$FX_SWAP"
assert_exit 1 "swapped Earth/Mars overview asset IDs fail nonzero"

# 14. Generator and validator run with python3 -S (zero site-packages / Pillow dependency)
STDLIB_OUT="$(fixture_dir)/stdlib-site"
run "$TEST_PYTHON" -S "$MAP_ASSETS" --repo "$REPO_ROOT"
assert_exit 0 "map_assets runs without site-packages (python3 -S)"
run "$TEST_PYTHON" -S "$BUILD" "$STDLIB_OUT" --repo "$REPO_ROOT"
assert_exit 0 "build-map.py runs without site-packages (python3 -S)"

make_site_fixture() {
  local dst
  dst="$(fixture_repo)"
  cp -R "$REPO_ROOT/docs" "$dst/docs"
  cp -R "$REPO_ROOT/.agents" "$dst/.agents"
  cp -R "$REPO_ROOT/.claude-plugin" "$dst/.claude-plugin"
  cp "$REPO_ROOT/AGENTS.md" "$dst/AGENTS.md"
  git -C "$dst" add -A
  git -C "$dst" commit -qm "full site fixture"
  printf '%s\n' "$dst"
}

# 15. Frame-less WebP VP8X fails validator and build-map -S before publishing
FX_NOFRAME="$(make_site_fixture)"
"$TEST_PYTHON" -c 'import pathlib, struct, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/earth/base-1k.webp"
vp8x = b"VP8X" + struct.pack("<I", 10) + b"\x00\x00\x00\x00" + (1023).to_bytes(3, "little") + (511).to_bytes(3, "little")
p.write_bytes(b"RIFF" + struct.pack("<I", 4 + len(vp8x)) + b"WEBP" + vp8x)' "$FX_NOFRAME"
git -C "$FX_NOFRAME" add docs/map/assets/earth/base-1k.webp
run "$TEST_PYTHON" -S "$MAP_ASSETS" --repo "$FX_NOFRAME"
assert_exit 1 "frame-less WebP VP8X fails validator"
assert_contains "$output" "missing image frame" "frame-less WebP names missing frame"
OUT_NOFRAME="$(fixture_dir)/out-noframe"
run "$TEST_PYTHON" -S "$BUILD" "$OUT_NOFRAME" --repo "$FX_NOFRAME"
assert_exit 1 "frame-less WebP fails build-map -S"
assert_file_absent "$OUT_NOFRAME/index.html" "frame-less WebP publishes nothing"

# 16. PNG with valid CRC but invalid IDAT zlib stream fails validator and build-map -S before publishing
FX_BADPNG="$(make_site_fixture)"
"$TEST_PYTHON" -c 'import pathlib, struct, sys, zlib
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/jupiter/detail-1k.png"
def chunk(ct, body):
    return struct.pack(">I", len(body)) + ct + body + struct.pack(">I", zlib.crc32(ct + body) & 0xFFFFFFFF)
ihdr = struct.pack(">IIBBBBB", 1024, 512, 8, 2, 0, 0, 0)
p.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", b"not-zlib") + chunk(b"IEND", b""))' "$FX_BADPNG"
git -C "$FX_BADPNG" add docs/map/assets/jupiter/detail-1k.png
run "$TEST_PYTHON" -S "$MAP_ASSETS" --repo "$FX_BADPNG"
assert_exit 1 "invalid PNG IDAT fails validator"
assert_contains "$output" "invalid PNG IDAT" "invalid PNG names IDAT decode failure"
OUT_BADPNG="$(fixture_dir)/out-badpng"
run "$TEST_PYTHON" -S "$BUILD" "$OUT_BADPNG" --repo "$FX_BADPNG"
assert_exit 1 "invalid PNG fails build-map -S"
assert_file_absent "$OUT_BADPNG/index.html" "invalid PNG publishes nothing"

# 17. Swapping genuine decoded Earth/Mars file bytes fails content digest check before publishing
FX_SWAPBYTES="$(make_site_fixture)"
cp "$FX_SWAPBYTES/docs/map/assets/earth/base-1k.webp" "$FX_SWAPBYTES/docs/map/assets/mars/base-1k.webp.tmp"
cp "$FX_SWAPBYTES/docs/map/assets/mars/base-1k.webp" "$FX_SWAPBYTES/docs/map/assets/earth/base-1k.webp"
mv "$FX_SWAPBYTES/docs/map/assets/mars/base-1k.webp.tmp" "$FX_SWAPBYTES/docs/map/assets/mars/base-1k.webp"
git -C "$FX_SWAPBYTES" add docs/map/assets/earth/base-1k.webp docs/map/assets/mars/base-1k.webp
run "$TEST_PYTHON" -S "$MAP_ASSETS" --repo "$FX_SWAPBYTES"
assert_exit 1 "swapped Earth/Mars binary bytes fail validator"
assert_contains "$output" "content digest" "swapped bytes error names content digest mismatch"
OUT_SWAPBYTES="$(fixture_dir)/out-swapbytes"
run "$TEST_PYTHON" -S "$BUILD" "$OUT_SWAPBYTES" --repo "$FX_SWAPBYTES"
assert_exit 1 "swapped Earth/Mars bytes fail build-map -S"
assert_file_absent "$OUT_SWAPBYTES/index.html" "swapped bytes publish nothing"

# 18. Spoofed source_url and spoofed credit with substring match fail before publishing
FX_BADURL="$(make_site_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["assets"]["earth-base-1k"]["source_url"] = "https://example.com/unrelated/2k_earth_daymap.jpg"
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_BADURL"
git -C "$FX_BADURL" add docs/map/assets/manifest.json
run "$TEST_PYTHON" -S "$MAP_ASSETS" --repo "$FX_BADURL"
assert_exit 1 "spoofed source_url fails validator"
OUT_BADURL="$(fixture_dir)/out-badurl"
run "$TEST_PYTHON" -S "$BUILD" "$OUT_BADURL" --repo "$FX_BADURL"
assert_exit 1 "spoofed source_url fails build-map -S"
assert_file_absent "$OUT_BADURL/index.html" "spoofed source_url publishes nothing"

FX_BADCREDIT="$(make_site_fixture)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/assets/manifest.json"
m = json.loads(p.read_text(encoding="utf-8"))
m["assets"]["earth-base-1k"]["credit"] = "Unrelated author, Solar System Scope / INOVE"
p.write_text(json.dumps(m, indent=2), encoding="utf-8")' "$FX_BADCREDIT"
git -C "$FX_BADCREDIT" add docs/map/assets/manifest.json
run "$TEST_PYTHON" -S "$MAP_ASSETS" --repo "$FX_BADCREDIT"
assert_exit 1 "spoofed credit fails validator"
OUT_BADCREDIT="$(fixture_dir)/out-badcredit"
run "$TEST_PYTHON" -S "$BUILD" "$OUT_BADCREDIT" --repo "$FX_BADCREDIT"
assert_exit 1 "spoofed credit fails build-map -S"
assert_file_absent "$OUT_BADCREDIT/index.html" "spoofed credit publishes nothing"

finish
