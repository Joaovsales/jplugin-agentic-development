"""The informative twin of uninformative.py: each return carries what the agent needs next."""
import difflib
import subprocess
import sys
import time

command, *args = sys.argv[1:]

if command == "edit":
    path, old, new = args
    with open(path, encoding="utf-8") as handle:
        before = handle.read()
    after = before.replace(old, new)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(after)
    print("\n".join(difflib.unified_diff(before.splitlines(), after.splitlines(), path, path, lineterm="")))
elif command == "log":
    with open(args[0], encoding="utf-8") as handle:
        lines = handle.read().splitlines()
    print(f"... first {len(lines) - 5} lines cut, all of them in {args[0]}")
    print("\n".join(lines[-5:]))
elif command == "serve":
    server = subprocess.Popen([sys.executable, *args])
    time.sleep(3)
    print(f"timed out after 3s; the server it started (pid {server.pid}) is still running")
    sys.exit(124)
elif command == "mode":
    if args[0] not in ("fast", "safe"):
        print(f"error: argument mode: got {args[0]!r}, expected one of: fast, safe", file=sys.stderr)
        sys.exit(2)
