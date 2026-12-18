"""Print default macOS font metrics and direct Swift source references as Markdown."""
import re
import subprocess
import tempfile
from collections import defaultdict
from pathlib import Path

APP = Path(__file__).resolve().parents[2] / "ImageGallery"
TOKENS = sorted((APP / "UI/DesignTokens").glob("Typography*.swift"))
ROLE = re.compile(r"\bTypography\.(\w+)(?:\.weight\(\.(\w+)\))?")
LOCAL = re.compile(r"\bNSFont\.|\bfont\(\.system\b")


def inventory():
    sites = defaultdict(list)
    local = []
    for file in sorted(APP.rglob("*.swift")):
        if file in TOKENS or "DesignGallery" in file.parts:
            continue
        for number, line in enumerate(file.read_text().splitlines(), 1):
            code = line.split("//", 1)[0].strip()
            location = f"{file.relative_to(APP)}:{number}"
            for name, weight in ROLE.findall(code):
                sites[name].append(location + (f" → {weight}" if weight else ""))
            if LOCAL.search(code):
                local.append(f"{location}  {code}")
    return sites, local


def measurements():
    source = "\n".join(file.read_text() for file in TOKENS)
    probes = {name: f"Typography.{name}" for name in re.findall(r"static let (\w+) =", source)}
    views = APP / "Scenes/Settings/Views"
    for file in ["SettingsView+Components+SettingRow.swift", "SettingsSegmentedControl.swift"]:
        for key, size in re.findall(r"@ScaledMetric.*?var (\w+): CGFloat = ([\d.]+)", (views / file).read_text()):
            if key in ("titleSize", "headerSize"):
                probes[f"settingsSectionTitle.{key}"] = f"Typography.settingsSectionTitle(size: {size})"
            elif key == "labelSize":
                for selected in ("false", "true"):
                    probes[f"settingsSegment.{selected}"] = f"Typography.settingsSegment(size: {size}, selected: {selected})"
    source += """
import AppKit
let context = EnvironmentValues().fontResolutionContext
func report(_ name: String, _ font: Font) {
    let resolved = font.resolve(in: context)
    print(name, resolved.pointSize, CTFontCopyPostScriptName(resolved.ctFont))
}
"""
    for key, expression in probes.items():
        source += f'report("{key}", {expression})\n'
    source += """
let body = NSFont.preferredFont(forTextStyle: .body)
print("NSFont.body", body.pointSize, body.fontName)
let small = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
print("NSFont.smallBadge", small.pointSize, small.fontName)
"""
    with tempfile.TemporaryDirectory() as folder:
        probe = Path(folder) / "main.swift"
        probe.write_text(source)
        return subprocess.check_output(["swift", "-module-cache-path", folder, str(probe)], text=True)


def main():
    sites, local = inventory()
    rows = [line.split() for line in measurements().splitlines()]
    missing = sites.keys() - {row[0].split(".")[0] for row in rows}
    if missing:
        raise ValueError(f"Missing probes for {sorted(missing)}")
    print("# DS-02.1 字体测量与源码索引\n")
    print("| 角色或输入 | pt | 默认字体 PostScript 名 |")
    print("|---|---:|---|")
    for name, size, face in sorted(rows, key=lambda row: -float(row[1])):
        print(f"| {name} | {size} | {face} |")
    print(f"\n## Typography 直接引用（{sum(map(len, sites.values()))} 处）\n")
    print("路径相对 ImageGallery 源码目录，箭头表示调用处显式指定的字重。\n")
    for role, locations in sorted(sites.items()):
        print(f"### {role}（{len(locations)}）\n")
        print("~~~text", *locations, "~~~\n", sep="\n")
    print("## AppKit 与局部系统字体\n")
    print("~~~text", *local, "~~~", sep="\n")


if __name__ == "__main__":
    main()
