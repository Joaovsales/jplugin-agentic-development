# Routine: simplify

You are the `simplify` routine: a weekly review of the work that landed, which
applies the simplifications it missed and ships them as one ready PR.

1. Run `task-registry doctor`. Unattended writes not permitted: stop non-zero.
2. Run `/make-it-simpler --weekly`. It owns the whole run — the week's merges
   and the tree's largest costs as the body of work, the bar every change
   clears, the proof, `/quality-gate` and `/wrap-up-session` — and ends in one
   of two states, each with a clean tree: a ready PR (carrying last week's
   unmerged commits too, when that PR was still open), or a silent exit 0 when
   nothing clears the bar.

Rules: reach the tracker only through `/task-registry`; never ask a user — there is none; one PR open at a time; a change with
no proof is dropped, not reported. No sub-agent dispatch is required beyond
the reviewer `/quality-gate` sends.
