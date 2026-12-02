"""Copies Naowh Forever's settings kit into the addon's Kit folder.

    python sync-kit.py [path to the NaowhForever checkout]

The files are Naowh Forever's own, unchanged apart from the one place that finds the addon's table:
Naowh Forever reads its global, this addon reads its private table. Kit/Kit.lua is this addon's
own and is never touched. Run it again after the kit changes in Naowh Forever.
"""
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
KIT = HERE / "ForeverRaidTools" / "Kit"
FILES = [
    "View/View.lua",
    "View/Kinds.lua",
    "Settings/Settings.lua",
    "Settings/Style.lua",
    "Settings/Controls.lua",
    "Settings/Rows.lua",
    "Settings/Page.lua",
]
MEDIA = ["chevron.tga", "cog.tga", "toggle_track.tga", "toggle_knob.tga", "check.tga", "cross.tga"]
NF_TABLE = b"_G.NaowhForever"
OWN_TABLE = b"select(2, ...)"


def main():
    checkout = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "NaowhForever-public"
    shared = checkout / "Shared"
    for name in FILES:
        text = (shared / name).read_bytes()
        if text.count(NF_TABLE) != 1:
            raise SystemExit("%s no longer finds Naowh Forever's table in one place" % name)
        target = KIT / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(text.replace(NF_TABLE, OWN_TABLE))
    media = HERE / "ForeverRaidTools" / "Media" / "Kit"
    media.mkdir(parents=True, exist_ok=True)
    for name in MEDIA:
        (media / name).write_bytes((checkout / "Core" / "Media" / name).read_bytes())
    print("copied %d files and %d textures from %s" % (len(FILES), len(MEDIA), checkout))


if __name__ == "__main__":
    main()
