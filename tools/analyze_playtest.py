#!/usr/bin/env python3
"""Analyze xinmolu playtest JSONL against docs/PLAYTEST_ANALYTICS.md thresholds.

Usage:
  python tools/analyze_playtest.py path/to/playtest_events.jsonl [more.jsonl ...]
"""

from __future__ import annotations

import json
import sys
from collections import Counter, defaultdict
from pathlib import Path
from statistics import median
from typing import Any


# Thresholds from docs/PLAYTEST_ANALYTICS.md
SACRIFICE_USE_LO, SACRIFICE_USE_HI = 0.25, 0.70
NO_SAC_CLEAR_MIN = 0.20
WIPE_LO, WIPE_HI = 0.15, 0.40
SKILL_HOT = 0.55
SKILL_COLD = 0.10
VICTIM_DAO_HOT = 0.60
RITE_MIN = 0.25
BREATHE_MEDIAN_MIN = 1.0


def load_events(paths: list[Path]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for path in paths:
        text = path.read_text(encoding="utf-8")
        for i, line in enumerate(text.splitlines(), 1):
            line = line.strip()
            if not line:
                continue
            try:
                rows.append(json.loads(line))
            except json.JSONDecodeError as exc:
                print(f"WARN skip {path}:{i}: {exc}")
    return rows


def verdict(ok: bool, warn: bool = False) -> str:
    if ok:
        return "PASS"
    if warn:
        return "WARN"
    return "FAIL"


def analyze(events: list[dict[str, Any]]) -> int:
    if not events:
        print("FAIL no events")
        return 1

    runs = [e for e in events if e.get("event") == "run_end"]
    clears = [r for r in runs if r.get("outcome") == "clear"]
    wipes = [r for r in runs if r.get("outcome") == "wipe"]
    resets = [r for r in runs if r.get("outcome") == "reset"]
    finished = clears + wipes  # exclude mid resets from difficulty base

    print("=== Runs ===")
    print(f"run_end total={len(runs)} clear={len(clears)} wipe={len(wipes)} reset={len(resets)}")

    exit_code = 0

    # --- Sacrifice not only path ---
    print("\n=== Hypothesis: sacrifice not sole path ===")
    if not clears:
        print("WARN no clear runs yet — skip sacrifice-on-clear rates")
        exit_code = max(exit_code, 0)
    else:
        sac_clears = sum(1 for r in clears if bool(r.get("sacrifice_used")))
        sac_rate = sac_clears / len(clears)
        no_sac_rate = 1.0 - sac_rate
        ok_band = SACRIFICE_USE_LO <= sac_rate <= SACRIFICE_USE_HI
        ok_alt = no_sac_rate >= NO_SAC_CLEAR_MIN
        v1 = verdict(ok_band, warn=not ok_band)
        v2 = verdict(ok_alt, warn=not ok_alt)
        print(f"{v1} sacrifice_used among clears: {sac_rate:.0%} ({sac_clears}/{len(clears)}) band={SACRIFICE_USE_LO:.0%}-{SACRIFICE_USE_HI:.0%}")
        print(f"{v2} no-sacrifice clear rate: {no_sac_rate:.0%} (min {NO_SAC_CLEAR_MIN:.0%})")
        if v1 == "FAIL" or v2 == "FAIL":
            exit_code = 1

    # --- Wipe rate ---
    print("\n=== Hypothesis: wipe chance not too low ===")
    if len(finished) < 3:
        print(f"WARN finished runs={len(finished)} (<3) — treat wipe rate cautiously")
    if not finished:
        print("WARN no clear/wipe runs")
    else:
        wipe_rate = len(wipes) / len(finished)
        in_band = WIPE_LO <= wipe_rate <= WIPE_HI
        too_low = wipe_rate < WIPE_LO
        v = "PASS" if in_band else ("FAIL" if too_low else "WARN")
        print(f"{v} wipe_rate={wipe_rate:.0%} ({len(wipes)}/{len(finished)}) band={WIPE_LO:.0%}-{WIPE_HI:.0%}")
        if v == "FAIL":
            exit_code = 1
        # fail stage distribution
        wipe_stages = Counter()
        for e in events:
            if e.get("event") != "stage_end":
                continue
            if e.get("winner") == "ally":
                continue
            wipe_stages[str(e.get("stage_id", "?"))] += 1
        if wipe_stages:
            print("  wipe stage_end counts:", dict(wipe_stages))

    # --- Skill heat ---
    print("\n=== Hypothesis: skills not too hot/cold ===")
    by_dao: dict[str, Counter[str]] = defaultdict(Counter)
    for e in events:
        if e.get("event") != "action_skill":
            continue
        dao = str(e.get("dao") or "?")
        sid = str(e.get("skill_id") or "?")
        by_dao[dao][sid] += 1
    if not by_dao:
        print("WARN no action_skill events")
    else:
        for dao, ctr in sorted(by_dao.items()):
            total = sum(ctr.values())
            print(f"  dao={dao} n={total}")
            for sid, n in ctr.most_common():
                share = n / total if total else 0.0
                tag = ""
                if share >= SKILL_HOT:
                    tag = " HOT"
                    exit_code = 1
                elif share < SKILL_COLD:
                    tag = " COLD"
                status = "FAIL" if tag == " HOT" else ("WARN" if tag == " COLD" else "PASS")
                print(f"    {status} {sid}: {share:.0%} ({n}){tag}")

    # --- Sacrifice victim x rite ---
    print("\n=== Hypothesis: sacrifice victim/rite balance ===")
    succ = [e for e in events if e.get("event") == "sacrifice_success"]
    if not succ:
        print("WARN no sacrifice_success events")
    else:
        dao_c = Counter(str(e.get("victim_dao") or "?") for e in succ)
        rite_c = Counter(str(e.get("rite") or "?") for e in succ)
        n = len(succ)
        print(f"  sacrifice_success n={n}")
        for dao, c in dao_c.most_common():
            share = c / n
            ok = share < VICTIM_DAO_HOT
            print(f"    {verdict(ok)} victim_dao={dao}: {share:.0%} (max <{VICTIM_DAO_HOT:.0%})")
            if not ok:
                exit_code = 1
        for rite, c in rite_c.most_common():
            share = c / n
            ok = share >= RITE_MIN
            # single rite monopoly also bad if other is near 0
            print(f"    {verdict(ok, warn=not ok)} rite={rite}: {share:.0%} (min ≥{RITE_MIN:.0%})")
            if not ok:
                exit_code = 1
        attempts = [e for e in events if e.get("event") == "sacrifice_attempt" and not e.get("self")]
        if attempts:
            fails = sum(1 for e in attempts if not e.get("success"))
            print(f"  force attempt fail rate: {fails}/{len(attempts)} = {fails/len(attempts):.0%}")

    # --- Breathe / collapse ---
    print("\n=== Hypothesis: breathe & collapse presence ===")
    breathe_per_run: dict[str, int] = defaultdict(int)
    collapse_per_run: dict[str, int] = defaultdict(int)
    for e in events:
        rid = str(e.get("run_id") or "")
        if not rid:
            continue
        if e.get("event") == "action_breathe":
            breathe_per_run[rid] += 1
        elif e.get("event") == "collapse":
            collapse_per_run[rid] += 1
    clear_ids = {str(r.get("run_id")) for r in clears}
    breathe_vals = [breathe_per_run.get(rid, 0) for rid in clear_ids] if clear_ids else list(breathe_per_run.values())
    collapse_vals = [collapse_per_run.get(rid, 0) for rid in clear_ids] if clear_ids else list(collapse_per_run.values())
    if not breathe_vals and not collapse_vals:
        print("WARN no breathe/collapse tied to runs")
    else:
        if breathe_vals:
            med = float(median(breathe_vals))
            ok = med >= BREATHE_MEDIAN_MIN
            print(f"{verdict(ok, warn=not ok)} breathe median per clear-run={med:.1f} (min {BREATHE_MEDIAN_MIN})")
            if not ok:
                exit_code = 1
        if collapse_vals:
            total_c = sum(collapse_vals)
            avg = total_c / len(collapse_vals)
            # not ~0 and not every turn (~>15 as rough WARN)
            if total_c == 0:
                print("WARN collapse count=0 on sample")
            elif avg > 15:
                print(f"WARN collapse avg per run={avg:.1f} (very high)")
            else:
                print(f"PASS collapse total={total_c} avg/run={avg:.1f}")
        pills = sum(1 for e in events if e.get("event") == "blood_pill")
        moves = [e for e in events if e.get("event") == "action_move"]
        col_moves = sum(1 for e in moves if e.get("column_changed"))
        print(f"  aux blood_pill={pills} moves={len(moves)} column_changed={col_moves}")

    print("\n=== Done ===")
    print("Overall:", "FAIL" if exit_code else "OK (check WARN lines)")
    return exit_code


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    paths = [Path(a) for a in argv[1:]]
    missing = [p for p in paths if not p.is_file()]
    if missing:
        print("Missing:", ", ".join(str(p) for p in missing))
        return 2
    return analyze(load_events(paths))


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
