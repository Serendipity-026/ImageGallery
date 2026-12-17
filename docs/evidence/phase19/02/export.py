"""Keep only privacy-safe inspector and return windows from a successful run."""
from pathlib import Path
import json
import shutil
import sys

source = Path(sys.argv[1])
dest = Path(__file__).resolve().parent
names = {f"design-02-{size}-{theme}-before-{stage}" for size in ("wide", "narrow")
         for theme in ("light", "dark") for stage in ("open", "return")}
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
    filename = name.removeprefix("design-").replace("-wide-", "-").replace("-before-", "-")
    shutil.copyfile(image, dest / (filename + ".png"))
