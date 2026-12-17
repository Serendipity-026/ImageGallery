"""Copy only named window attachments from an xcresulttool export."""
import json
from pathlib import Path
import shutil
import sys

source = Path(sys.argv[1])
folder = Path(__file__).resolve().parent
names = {f"design-01-{size}-{theme}-before" for size in ("wide", "narrow") for theme in ("light", "dark")}
found = {}
for group in json.loads((source / "manifest.json").read_text()):
    for item in group["attachments"]:
        name = item["suggestedHumanReadableName"].split("_")[0]
        if name in names and not item["isAssociatedWithFailure"]:
            if name in found:
                raise ValueError(f"Duplicate attachment {name}")
            found[name] = source / Path(item["exportedFileName"]).name
if set(found) != names:
    raise ValueError(f"Missing window captures {names - set(found)}")
for name, image in found.items():
    shutil.copyfile(image, folder / (name.removeprefix("design-").replace("-wide-", "-") + ".png"))
