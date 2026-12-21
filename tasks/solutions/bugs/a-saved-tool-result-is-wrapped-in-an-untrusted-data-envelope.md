---
title: A saved tool result is wrapped in an untrusted-data envelope
date: 2026-12-21
problem_type: bug
module: .agents/skills/session-recap/scripts/session_recap.py
tags: [session-recap, event-pages, tool-results, fixtures, cloud]
symptoms: The first live recap run's `deep` refused every event page the harness had saved, with "cannot parse event page ... Expecting value: line 1 column 1".
root_cause: The harness saves a large list_events result inside an `<other-session nonce="...">` envelope (opening tag, a note line, the JSON indented, closing tag with the same nonce), sometimes also as a JSON list of content blocks; the tests built bare `{"ccr": ...}` pages, so nothing caught it before a real run.
resolution: `unwrap_envelope` strips the envelope, ending only at the closing tag that carries the opening nonce, before `page_events` parses the page; tests cover both saved forms, a forged closing tag and a non-UTF-8 page.
---

Found by the first manual recap run (PR fixing it follows #597). The page
shape recorded in project memory, `{"ccr":{"data":[...]}}`, is what the tool
returns, not what the harness writes to the saved file.

- `.agents/skills/session-recap/scripts/session_recap.py` `unwrap_envelope`
  and `page_events` hold the unwrap; a closing tag with another nonce is refused.
- `tests/test-session-recap.sh` case "AC4 deep" builds the envelope from a page
  fixture in both forms.

Before trusting a fixture for a saved tool result, compare it with one real saved
file (`head -c 400` of a file under the session's `tool-results/`).
