"""Writes ForeverRaidTools/Core/BossTimes.lua: each raid boss's ability times, built into the addon.

    python Tools/boss-times/boss_times.py [--recordings FILE]...

--recordings  a ForeverRaidTools.lua SavedVariables file from a raider who had /frt record on.
              Kills are used first; wipes only when a boss has no kill.

Only bosses in Core/RaidData.lua with an encounter ID and recorded pulls are written. Phase 2 and
later need a phase change the pull shows: a line in phases.json beside this script
({"1084": [{"phase": 2, "yell": "from above"}]}).
"""
import argparse
import json
import pathlib
import re
import statistics

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
RAID_DATA = ROOT / "ForeverRaidTools" / "Core" / "RaidData.lua"
OUT = ROOT / "ForeverRaidTools" / "Core" / "BossTimes.lua"
PHASES = HERE / "phases.json"
HEADER = ("-- BossTimes.lua: each raid boss's ability times (spell ID, phase, seconds into the phase), "
          "written by Tools/boss-times/boss_times.py; run it again rather than editing this file.\r\n"
          "local _, RT = ...\r\n\r\nRT.BossTimes = {\r\n")

BOSS = re.compile(r'name = "((?:[^"\\]|\\.)*)", npc = [^,]+, model = [^,]+, encounter = (\d+), abilities = \{ ([\d, ]*) \}')


def raid_bosses():
    text = RAID_DATA.read_text(encoding="utf-8")
    bosses = {}
    for name, encounter, abilities in BOSS.findall(text):
        if int(encounter) > 0:
            bosses[int(encounter)] = {"name": name, "abilities": [int(x) for x in abilities.split(",") if x.strip()]}
    return bosses


TOKEN = re.compile(r'"((?:[^"\\]|\\.)*)"|(-?\d+(?:\.\d+)?(?:e[-+]?\d+)?)|(true|false|nil)|([{}\[\]=,])|(\w+)', re.S)


def lua_table(text, start):
    """Reads the Lua table literal that begins at text[start] ('{'), as SavedVariables write them."""
    tokens = TOKEN.finditer(text, start)

    def value(tok):
        s, n, word, punct, _ = tok.groups()
        if s is not None:
            return re.sub(r'\\(.)', lambda m: "\n" if m.group(1) == "n" else m.group(1), s)
        if n is not None:
            return float(n) if "." in n or "e" in n else int(n)
        if word is not None:
            return {"true": True, "false": False, "nil": None}[word]
        if punct == "{":
            return table()
        raise ValueError("unexpected " + tok.group(0))

    def table():
        out, index = {}, 1
        for tok in tokens:
            punct = tok.group(4)
            if punct == "}":
                return out
            if punct == ",":
                continue
            if punct == "[":
                key = value(next(tokens))
                next(tokens)
                next(tokens)
                out[key] = value(next(tokens))
            else:
                out[index] = value(tok)
                index += 1
        return out

    next(tokens)
    return table()


def read_pulls(files):
    pulls = []
    for path in files:
        text = pathlib.Path(path).read_text(encoding="utf-8", errors="replace")
        match = re.search(r'\["recordings"\] = \{', text)
        if not match:
            continue
        recordings = lua_table(text, match.end() - 1)
        for _, pull in sorted(recordings.items()):
            lines = [line for _, line in sorted(pull.get("lines", {}).items())]
            pulls.append({"enc": pull.get("enc"), "success": pull.get("success") == 1, "lines": lines})
    return pulls


def recorded_boss(pulls, yells):
    kills = [p for p in pulls if p["success"]]
    use = kills or pulls
    by_key = {}
    for pull in use:
        starts, phase, casts = {1: 0.0}, 1, {}
        timeline = {}
        for line in pull["lines"]:
            parts = line.split("|")
            at, kind = float(parts[0]), parts[1]
            if kind == "yell":
                for change in yells:
                    if change["yell"] in parts[3] and change["phase"] > phase:
                        phase = change["phase"]
                        starts[phase] = at
            elif kind in ("cast", "channel") and parts[3].isdigit():
                casts.setdefault((int(parts[3]), phase), []).append(round(at - starts[phase], 1))
            elif kind == "timeline" and parts[3].isdigit() and re.fullmatch(r"\d+(\.\d+)?", parts[5]):
                fires = at + float(parts[5])
                timeline.setdefault((int(parts[3]), phase), []).append(round(fires - starts[phase], 1))
        for key, times in timeline.items():
            if not any(k[0] == key[0] for k in casts):
                casts[key] = times
        for key, times in casts.items():
            by_key.setdefault(key, []).append(sorted(times))
    out = []
    for (spell, phase), runs in by_key.items():
        for k in range(max(len(r) for r in runs)):
            nth = [r[k] for r in runs if len(r) > k]
            if len(nth) * 2 >= len(runs):
                out.append((spell, phase, round(statistics.median(nth), 1)))
    return sorted(out, key=lambda c: (c[1], c[2], c[0])), len(use), bool(kills)


def lua_number(n):
    return str(int(n)) if float(n).is_integer() else str(n)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--recordings", action="append", default=[])
    args = parser.parse_args()

    bosses = raid_bosses()
    manual = json.loads(PHASES.read_text(encoding="utf-8")) if PHASES.exists() else {}
    pulls = read_pulls(args.recordings)

    out = [HEADER]
    for encounter in sorted(bosses):
        boss = bosses[encounter]
        mine = [p for p in pulls if p["enc"] == encounter]
        if not mine:
            continue
        casts, count, kills = recorded_boss(mine, manual.get(str(encounter), []))
        note = "recorded, %d %s" % (count, "kills" if kills else "wipes")
        if not casts:
            continue
        out.append("    [%d] = { -- %s: %s\r\n" % (encounter, boss["name"], note))
        for spell, phase, at in casts:
            out.append("        { %d, %d, %s },\r\n" % (spell, phase, lua_number(at)))
        out.append("    },\r\n")
        print("%s: %d times (%s)" % (boss["name"], len(casts), note))
    out.append("}\r\n")
    OUT.write_bytes("".join(out).encode("utf-8"))
    print("wrote", OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
