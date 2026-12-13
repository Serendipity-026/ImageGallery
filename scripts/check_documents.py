"""Validate the controlled Markdown headers without a YAML dependency."""
from datetime import date
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
TYPES = "design architecture audit review plan test acceptance decision".split()
FIELDS = set("id title type status version created updated scope".split())
REQUIRED = {
    "ARCHITECTURE.md", "TESTING.md", "docs/design/product-design.md",
    "docs/design/design-system.md", "docs/plans/master-plan.md",
    "docs/design/PHASE18-DESIGN-LANGUAGE-2026-12-13.md",
    "docs/design/PHASE19-POLISH-2026-12-13.md", "docs/quality/engineering-health.md",
    "docs/reviews/ENGINEERING-GOVERNANCE-2026-12-13.md", "docs/reviews/PHASE18-2026-12-13.md",
    *(f"docs/templates/{kind}.md" for kind in TYPES),
    *(f"docs/standards/{name}.md" for name in (
        "code-style", "architecture-rules", "documentation", "naming", "quality-gates")),
}


def validate(text, path, seen):
    lines = text.splitlines()
    if not lines or lines[0] != "---" or "---" not in lines[1:]:
        raise ValueError("missing header")
    end = lines.index("---", 1)
    fields = {}
    for line in lines[1:end]:
        key, _, value = line.partition(": ")
        if key in fields or not value.strip():
            raise ValueError(f"duplicate or empty field {key}")
        fields[key] = value.strip()
    if fields.keys() != FIELDS:
        raise ValueError(f"invalid fields {sorted(FIELDS ^ fields.keys())}")
    kind, identifier = fields["type"], fields["id"]
    if kind not in [*TYPES, "standard"] or not re.fullmatch(kind.upper() + r"(?:-[A-Z0-9]+)+", identifier):
        raise ValueError("invalid type or id")
    if identifier in seen:
        raise ValueError(f"duplicate id {identifier} in {seen[identifier]}")
    if not re.fullmatch(r"\d+\.\d+", fields["version"]):
        raise ValueError("invalid version")
    dates = [date.fromisoformat(fields[key]) for key in ("created", "updated")]
    if dates[0] > dates[1] or any(d.isoformat() != fields[k] for d, k in zip(dates, ("created", "updated"))):
        raise ValueError("invalid dates")
    status = fields["status"]
    if path.startswith("docs/templates/"):
        if status != "template" or path != f"docs/templates/{kind}.md":
            raise ValueError("invalid template")
    elif status not in ("draft", "active", "candidate", "accepted", "archived"):
        raise ValueError("invalid status")
    if next((line for line in lines[end+1:] if line.strip()), "") != "# " + fields["title"]:
        raise ValueError("title mismatch")
    seen[identifier] = path


def main():
    names = subprocess.check_output(
        ["git", "ls-files", "-co", "--exclude-standard", "-z", "*.md"], cwd=ROOT
    ).decode().split("\0")
    seen = {}
    errors = []
    for name in sorted(set(names) | REQUIRED):
        path = ROOT / name
        if not path.is_file() and name not in REQUIRED:
            continue
        try:
            text = path.read_text(encoding="utf-8")
            if (name in REQUIRED or name.startswith(("docs/standards/", "docs/plans/", "docs/quality/"))
                    or text.startswith("---\nid: ")):
                validate(text, name, seen)
        except (ValueError, OSError) as exc:
            errors.append(f"{name} — {exc}")
    print(f"Document headers checked: {len(seen)}")
    for message in errors:
        print(message, file=sys.stderr)
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
