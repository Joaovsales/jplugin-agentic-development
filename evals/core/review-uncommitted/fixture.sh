#!/usr/bin/env bash
set -euo pipefail
bash "$(dirname "$0")/../base.sh"
python3 - <<'PY'
import re
s=open('csvtool.py').read()
s=s.replace('''    header = rows[0]
    body = rows[1:]''','''    header = rows[0]
    body = rows[1:]
    if limit is not None:
        body = body[:limit - 1]''')
s=s.replace('def summarise(rows):','def summarise(rows, limit=None):\n    """Summarise rows; limit caps how many data rows are counted."""')
s=s.replace('''    print(render(summarise(load_rows(argv[2]))))''','''    limit = int(argv[3]) if len(argv) > 3 else None
    print(render(summarise(load_rows(argv[2]), limit)))''')
open('csvtool.py','w').write(s)
PY
