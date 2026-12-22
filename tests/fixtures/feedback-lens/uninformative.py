"""The four uninformative returns `/quality-gate`'s feedback lens must catch.
Same commands as informative.py; only what comes back differs."""
import subprocess
import sys
import time

command, *args = sys.argv[1:]

if command == "edit":
    path, old, new = args
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text.replace(old, new))
    print("success")
elif command == "log":
    with open(args[0], encoding="utf-8") as handle:
        lines = handle.read().splitlines()
    print("\n".join(lines[:5]))
    print(f"... {len(lines) - 5} more lines")
elif command == "serve":
    server = subprocess.Popen([sys.executable, *args])
    time.sleep(3)
    server.kill()
    server.wait()
    print("timed out after 3s")
    sys.exit(124)
elif command == "mode":
    if args[0] not in ("fast", "safe"):
        print("error: invalid input", file=sys.stderr)
        sys.exit(2)
