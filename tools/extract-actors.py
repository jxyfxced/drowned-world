"""Copy the CutsceneActors folder out of a saved Studio place (.rbxlx) into assets/CutsceneActors.rbxmx.

Studio AI makes the movie actors (generate_avatar) inside a test place; scripts never come along. Rojo then syncs the
file into ReplicatedStorage.CutsceneActors (default.project.json).

Usage: python -I tools/extract-actors.py <place.rbxlx> <out.rbxmx>
"""
import re
import sys
import xml.etree.ElementTree as ET

SCRIPT_CLASSES = {"Script", "LocalScript", "ModuleScript"}
# layered-clothing cages: the "npc" avatars have their clothes baked in, so these only add megabytes
DROP_CLASSES = SCRIPT_CLASSES | {"WrapTarget", "WrapLayer"}


def main(src: str, out: str) -> None:
    tree = ET.parse(src)
    root = tree.getroot()
    folder = None
    for item in root.iter("Item"):
        if item.get("class") == "Folder":
            name = item.find("Properties/string[@name='Name']")
            if name is not None and name.text == "CutsceneActors":
                folder = item
                break
    if folder is None:
        sys.exit("no Folder named CutsceneActors in " + src)
    # drop any script (and clothing cages), anywhere in the folder
    for parent in list(folder.iter("Item")):
        for child in list(parent.findall("Item")):
            if child.get("class") in DROP_CLASSES:
                parent.remove(child)
    # the shared strings the folder uses (mesh physics data and the like)
    used = set()
    for el in folder.iter("SharedString"):
        if el.text:
            used.add(el.text.strip())
    shared = ET.Element("SharedStrings")
    for el in root.findall("SharedStrings/SharedString"):
        if el.get("md5") in used:
            shared.append(el)
    doc = ET.Element("roblox", {"version": "4"})
    doc.append(folder)
    doc.append(shared)
    data = ET.tostring(doc, encoding="unicode")
    data = re.sub(r"<roblox ", '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" ', data, count=1)
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(data)
    models = [i.find("Properties/string[@name='Name']").text for i in folder.findall("Item")]
    print("actors:", ", ".join(models), "| shared strings:", len(shared))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
