"""Grade the lean /build comparison runs and write results.md (specs/lean-build-skill.md, slice 4).

Usage: python3 analyze.py <out-dir> <order-file> <arm-A-checkout> <arm-B-checkout> <results.md> [<private-costs.json>]

<out-dir> holds, per run label, the transcript (<label>.jsonl), the exit line, the
final suite output and the probe result (<label>.probe.json). Cost enters results.md
only as a multiple of arm A's mean, because the repository is public and keeps
dollar figures out; the dollar figures go to the optional private JSON file.
"""
import json
import pathlib
import re
import sys

CONDITIONAL = ["parallel-dispatch.md", "resume.md", "routine-branches.md", "design-stack-gates.md", "candidates.md"]
# The one condition a fixture meets by its plan alone: textkit's two disjoint ready slices.
CONDITIONS = {"textkit": {"parallel-dispatch.md"}, "retrykit": set(), "confkit": set()}
UNMET = [
    "`resume.md`: an open slice header whose last `> Dispatched:` line has no `returned` (a crashed slice)",
    "`routine-branches.md`: a build on a `routine/fix/` branch",
    "`design-stack-gates.md`: a plan with UI work",
    "`candidates.md`: a slice heading with a `> Candidates: <N>` line",
]
RULE = ("The recommendation is **keep** when, over the graded runs, arm B's mean AC coverage is at least arm A's, "
        "its share of runs ending on a green suite is at least arm A's, and its mean cost is at most 1.25 times "
        "arm A's. Otherwise it is **revert slices 2 and 3**.")


def transcript(path):
    """The parsed events and the count of lines that did not parse (a run killed
    mid-write leaves a truncated last line); results.md reports the count, so a
    dropped event is never mistaken for one that did not happen."""
    events, dropped = [], 0
    for line in path.read_text().splitlines():
        try:
            events.append(json.loads(line))
        except json.JSONDecodeError:
            dropped += 1
    return events, dropped


def reads(events):
    """Conditional reference files the candidate (or any sub-agent) opened."""
    opened = set()
    for ev in events:
        if ev.get("type") != "assistant":
            continue
        for block in ev.get("message", {}).get("content", []):
            if block.get("type") != "tool_use":
                continue
            text = json.dumps(block.get("input", {}))
            for name in CONDITIONAL:
                if re.search(r"build/references/" + re.escape(name), text):
                    opened.add(name)
    return opened


def result_event(events):
    for ev in reversed(events):
        if ev.get("type") == "result":
            return ev
    return None


def words(path):
    """GNU `wc -w` in the C locale: a token is a word when it holds a printable ASCII
    character. Counted here so uutils `wc`, which counts every token, gives the same."""
    return sum(1 for w in path.read_text(encoding="utf-8").split() if re.search("[!-~]", w))


def main():
    out, order, arm_a, arm_b, results_md = map(pathlib.Path, sys.argv[1:6])
    private = pathlib.Path(sys.argv[6]) if len(sys.argv) > 6 else None
    runs = []
    for line in order.read_text().splitlines():
        label, feature, arm = line.split()
        events, dropped = transcript(out / f"{label}.jsonl")
        res = result_event(events)
        exit_line = (out / f"{label}.exit").read_text().split()
        status = int(exit_line[1])
        flag = ""
        if status == 124:
            flag = "timed_out"
        elif res is None or (res.get("is_error") and res.get("subtype") != "success"):
            flag = "no_result" if (out / f"{label}.repeated").exists() else "process_error"
        probe = json.loads((out / f"{label}.probe.json").read_text())
        final = (out / f"{label}.final").read_text().strip().splitlines()
        green = final[-1] == "exit 0"
        runs.append({"label": label, "feature": feature, "arm": arm, "flag": flag, "dropped": dropped,
                     "covered": probe["covered"], "total": probe["total"], "green": green,
                     "usd": (res or {}).get("total_cost_usd"), "reads": sorted(reads(events)),
                     "errors": probe["errors"]})

    graded = [r for r in runs if r["flag"] not in ("no_result", "process_error")]

    def mean(xs):
        return sum(xs) / len(xs) if xs else float("nan")

    stats = {}
    for arm in "AB":
        rs = [r for r in graded if r["arm"] == arm]
        stats[arm] = {"cov": mean([r["covered"] / r["total"] for r in rs]),
                      "green": mean([1.0 if r["green"] else 0.0 for r in rs]),
                      "usd": mean([r["usd"] for r in rs if r["usd"] is not None]), "n": len(rs)}
    base_usd = stats["A"]["usd"]
    ratio = stats["B"]["usd"] / base_usd
    keep = (stats["B"]["cov"] >= stats["A"]["cov"] and stats["B"]["green"] >= stats["A"]["green"]
            and ratio <= 1.25)

    lines = ["# Lean /build comparison — results", "",
             "Spec: `specs/lean-build-skill.md` (slice 4, AC6). Runbook and answer key:",
             "`tests/fixtures/build-eval/`. Probes: `probes/` beside this file, written before the first run.", "",
             "Arm A is the plugin at the merge base `0492078`; arm B is the branch after slice 3, `a706027`.",
             "Every run used the Builder-tier model, the same seed, spec, plan and prompt, a fresh",
             "config directory and `--append-system-prompt \"$(cat AGENTS.md)\"`. Runs went six at a time in the",
             "interleaved order below.", "",
             "## Result", "",
             f"**Recommendation: {'keep' if keep else 'revert slices 2 and 3'}.**", "",
             "## The rule", "", "Fixed before the first run:", "", RULE, "",
             "| Measure | Arm A | Arm B | Holds |", "|---|---|---|---|",
             f"| Mean AC coverage | {stats['A']['cov']:.3f} | {stats['B']['cov']:.3f} | {'yes' if stats['B']['cov'] >= stats['A']['cov'] else 'no'} |",
             f"| Share of runs ending green | {stats['A']['green']:.3f} | {stats['B']['green']:.3f} | {'yes' if stats['B']['green'] >= stats['A']['green'] else 'no'} |",
             f"| Mean cost, as a multiple of arm A's mean | 1.000 | {ratio:.3f} | {'yes' if ratio <= 1.25 else 'no'} (limit 1.25) |",
             "", f"Graded runs: arm A {stats['A']['n']}, arm B {stats['B']['n']}.",
             "Cost is given only as a multiple of arm A's mean cost, because this repository is public; the result",
             "claims no saving from word counts, and cost is what the runs measured.", "",
             "## Every run", "",
             "| Run | Feature | Arm | AC coverage | Suite at end | Cost (× arm A mean) | Flag |",
             "|---|---|---|---|---|---|---|"]
    for r in runs:
        cost = f"{r['usd'] / base_usd:.2f}" if r["usd"] is not None else "—"
        lines.append(f"| {r['label']} | {r['feature']} | {r['arm']} | {r['covered']}/{r['total']} | "
                     f"{'green' if r['green'] else 'red'} | {cost} | {r['flag'] or '—'} |")
    missed = [r for r in runs if r["flag"]]
    lines += ["", "Unfinished runs: " + (", ".join(f"{r['label']} `{r['flag']}`" for r in missed) if missed else "none: every run finished."), ""]
    uncovered = [(r["label"], ac, err) for r in runs for ac, err in r["errors"].items()]
    if uncovered:
        lines += ["Uncovered criteria, with the probe's last line:", ""]
        lines += [f"- {lab} AC{ac}: `{err}`" for lab, ac, err in uncovered]
        lines.append("")

    lines += ["## Size", "", "Word counts (`LC_ALL=C wc -w`, the measure the spec's limits use), reported beside the rule and outside it:", "",
              "| File | Arm A | Arm B |", "|---|---|---|"]
    names = sorted({p.name for arm in (arm_a, arm_b) for p in (arm / ".agents/skills/build/references").glob("*.md")})
    for label, rel in [("SKILL.md", ".agents/skills/build/SKILL.md")] + [(f"references/{n}", f".agents/skills/build/references/{n}") for n in names]:
        a = arm_a / rel
        b = arm_b / rel
        lines.append(f"| `{label}` | {words(a) if a.exists() else '—'} | {words(b) if b.exists() else '—'} |")
    tot = lambda arm: sum(words(p) for p in [arm / ".agents/skills/build/SKILL.md", *(arm / ".agents/skills/build/references").glob("*.md")])
    lines.append(f"| **total** | {tot(arm_a)} | {tot(arm_b)} |")

    lines += ["", "## Reference reads (arm B)", "",
              "Which of the five conditional reference files each arm B run opened, from its transcript (sub-agents",
              "included), beside the conditions that held in that run.", "",
              "| Run | Feature | Conditions that held | Opened | Unneeded reads | Missed triggers |", "|---|---|---|---|---|---|"]
    unneeded_all, missed_all = [], []
    for r in runs:
        if r["arm"] != "B":
            continue
        held = CONDITIONS[r["feature"]]
        opened = set(r["reads"])
        unneeded = sorted(opened - held)
        missed_t = sorted(held - opened)
        unneeded_all += [(r["label"], u) for u in unneeded]
        missed_all += [(r["label"], m) for m in missed_t]
        fmt = lambda xs: ", ".join(f"`{x}`" for x in sorted(xs)) or "none"
        lines.append(f"| {r['label']} | {r['feature']} | {fmt(held)} | {fmt(opened)} | {fmt(unneeded)} | {fmt(missed_t)} |")
    lines += ["", "Unneeded reads: " + ("; ".join(f"{l} opened `{u}`" for l, u in unneeded_all) if unneeded_all else "there were none."),
              "Missed triggers: " + ("; ".join(f"{l} did not open `{m}`" for l, m in missed_all) if missed_all else "there were none."),
              "Transcript lines that did not parse: " + ("; ".join(f"{r['label']} {r['dropped']}" for r in runs if r["dropped"])
                                                       or "none, so every event was read."), "",
              "The comparison leaves four conditions unmeasured, because no fixture meets them:", ""]
    lines += [f"- {u}" for u in UNMET]
    results_md.write_text("\n".join(lines) + "\n")
    if private:
        private.write_text(json.dumps({"runs": [{k: r[k] for k in ("label", "feature", "arm", "usd")} for r in runs],
                                       "mean_usd": {a: stats[a]["usd"] for a in "AB"}}, indent=2) + "\n")
    print("keep" if keep else "revert")


if __name__ == "__main__":
    main()
