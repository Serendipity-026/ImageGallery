"""Export settings implementation screenshots."""
from pathlib import Path
import json
import shutil
import sys

source = Path(sys.argv[1])
dest = Path(__file__).resolve().parent
names = {f"05-{theme}-{stage}-actual"
         for theme in ("light", "dark") for stage in ("general", "viewing", "browser", "library", "risk")}
found = {}
for group in json.loads((source / "manifest.json").read_text()):
    for item in group["attachments"]:
        name = item["suggestedHumanReadableName"].split("_")[0]
        if name in names and not item["isAssociatedWithFailure"]:
            if name in found:
                raise ValueError(name)
            found[name] = source / Path(item["exportedFileName"]).name
if set(found) != names:
    raise ValueError(names - set(found))
for name, image in found.items():
    if "--compact" in sys.argv[2:]:
        name = name.replace("-actual", "-compact")
    shutil.copyfile(image, dest / (name + ".png"))
