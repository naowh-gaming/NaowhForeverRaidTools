"""Writes ForeverRaidTools/Core/BossTimes.lua: each raid boss's ability times, built into the addon.

    python Tools/boss-times/boss_times.py [--bigwigs DIR]... [--recordings FILE]... [--cap SECONDS]

--bigwigs     a BigWigs boss-module checkout (for example BigWigs_Classic). Its modules are read as
              text, never run: a boss's first timers from OnEngage, the cooldown a cast handler
              restarts, and the yells that change the stage.
--recordings  a ForeverRaidTools.lua SavedVariables file from a raider who had /frt record on.
              Kills are used first; wipes only when a boss has no kill.
--cap         how far into a phase a BigWigs cooldown is repeated (default 90 seconds).

Only bosses in Core/RaidData.lua with an encounter ID are written. A boss with recorded pulls
uses them; BigWigs fills in the rest as an estimate. Phase 2 and later need a phase change the
pull shows: a BigWigs stage yell, or a line in phases.json beside this script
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
ENCOUNTER = re.compile(r'SetEncounterID\((\d+)\)')
FUNCTION = re.compile(r'^\s*function mod:(\w+)\(', re.M)
LOG = re.compile(r'self:Log\("SPELL_\w+", "(\w+)", ([\d, ]+)\)')
BAR = re.compile(r'self:(?:CD)?Bar\((\d+|args\.spellId), ([\d.]+)')
STAGE = re.compile(r'SetStage\((\d+)\)')
YELL = re.compile(r'L\.stage(\d+)_yell_trigger = "((?:[^"\\]|\\.)*)"')
SEASON = re.compile(r'\bif\b.*GetSeason\(\)')


def raid_bosses():
    text = RAID_DATA.read_text(encoding="utf-8")
    bosses = {}
    for name, encounter, abilities in BOSS.findall(text):
        if int(encounter) > 0:
            bosses[int(encounter)] = {"name": name, "abilities": [int(x) for x in abilities.split(",") if x.strip()]}
    return bosses


def plain_lines(body):
    """Drops lines inside `if ... GetSeason() ...` blocks: those timers belong to Season of Discovery."""
    out, skip_below = [], None
    for line in body.splitlines():
        indent = len(line) - len(line.lstrip("\t "))
        if skip_below is not None:
            if indent > skip_below or not line.strip():
                continue
            skip_below = None
            if line.strip().startswith(("end", "else")):
                continue
        if SEASON.search(line):
            skip_below = indent
            continue
        out.append(line)
    return out


def bigwigs_boss(text, cap):
    functions = {}
    marks = list(FUNCTION.finditer(text))
    for i, mark in enumerate(marks):
        end = marks[i + 1].start() if i + 1 < len(marks) else len(text)
        functions.setdefault(mark.group(1), text[mark.end():end])
    handlers = {}
    for handler, ids in LOG.findall(text):
        handlers.setdefault(handler, int(ids.split(",")[0]))

    firsts, repeats = {}, {}
    for name, body in functions.items():
        stage = 1 if name == "OnEngage" else None
        for line in plain_lines(body):
            found = STAGE.search(line)
            if found:
                stage = int(found.group(1))
            for spell, seconds in BAR.findall(line):
                if spell == "args.spellId":
                    if name in handlers:
                        repeats[handlers[name]] = float(seconds)
                elif stage is not None:
                    firsts.setdefault((int(spell), stage), float(seconds))

    casts = []
    for (spell, phase), first in firsts.items():
        every, at = repeats.get(spell), first
        while at <= cap:
            casts.append((spell, phase, round(at, 1)))
            if not every:
                break
            at += every
    yells = [{"phase": int(p), "yell": y} for p, y in YELL.findall(text)]
    return sorted(casts, key=lambda c: (c[1], c[2], c[0])), yells


def read_bigwigs(folders, bosses, cap):
    found = {}
    for folder in folders:
        for path in pathlib.Path(folder).rglob("*.lua"):
            text = path.read_text(encoding="utf-8", errors="replace")
            match = ENCOUNTER.search(text)
            if match and int(match.group(1)) in bosses:
                found[int(match.group(1))] = bigwigs_boss(text, cap)
    return found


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
    parser.add_argument("--bigwigs", action="append", default=[])
    parser.add_argument("--recordings", action="append", default=[])
    parser.add_argument("--cap", type=float, default=90)
    args = parser.parse_args()

    bosses = raid_bosses()
    manual = json.loads(PHASES.read_text(encoding="utf-8")) if PHASES.exists() else {}
    bigwigs = read_bigwigs(args.bigwigs, bosses, args.cap)
    pulls = read_pulls(args.recordings)

    out = [HEADER]
    for encounter in sorted(bosses):
        boss = bosses[encounter]
        estimate, yells = bigwigs.get(encounter, ([], []))
        yells = manual.get(str(encounter), yells)
        mine = [p for p in pulls if p["enc"] == encounter]
        casts, note = [], None
        if mine:
            casts, count, kills = recorded_boss(mine, yells)
            note = "recorded, %d %s" % (count, "kills" if kills else "wipes")
        if not casts and estimate:
            casts, note = estimate, "estimated from BigWigs timers"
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
