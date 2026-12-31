#!/usr/bin/env python3
"""Prepare new verified performance roots and run Release against them with XCUITest."""
import argparse
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import uuid

bundle = "com.iridescent.ImageGallery"
base = Path.home() / f"Library/Containers/{bundle}/Data/Library/Application Support/ImageGallery/PerformanceRuns"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("action", choices=["prepare", "measure"])
parser.add_argument("products", type=Path, help="DerivedData/Build/Products")
parser.add_argument("output", type=Path)
parser.add_argument("--sizes", nargs="+", type=int, choices=[100, 1000, 10000, 50000], default=[100, 1000, 10000, 50000])
parser.add_argument("--mixed", action="store_true", help="Interleave photos, video, audio, PDF and Markdown")
parser.add_argument("--active-only", action="store_true", help="Use a distinct profile without expired trash")
parser.add_argument("--scroll-stress", action="store_true", help="Extend the scroll path and check the return anchor")
parser.add_argument("--frame-sweep", action="store_true", help="Drive a 240-step display-linked scroll in a 50k fixture")
parser.add_argument("--memory-session", nargs="?", type=int, const=6, metavar="CYCLES",
                    help="Run 1 to 60 browsing cycles in one isolated process (default six)")
args = parser.parse_args()
if args.memory_session is not None and not 1 <= args.memory_session <= 60:
    parser.error("Invalid memory session length")
if args.memory_session and (not args.active_only or args.frame_sweep or args.scroll_stress or args.sizes != [50000]):
    parser.error("--memory-session requires --sizes 50000 --active-only and no other scenario")
if args.frame_sweep and (args.scroll_stress or args.sizes != [50000]):
    parser.error("--frame-sweep requires --sizes 50000 without --scroll-stress")
if args.mixed and (not args.active_only or args.sizes != [50000]
                   or (args.action == "measure" and not (args.frame_sweep or args.memory_session))):
    parser.error("--mixed requires --active-only --sizes 50000 and a frame sweep or memory session for measurement")
if args.mixed and args.memory_session and args.memory_session < 5:
    parser.error("At least five cycles are needed to open all media kinds")
products = args.products.resolve()
app = products / "Release/ImageGallery.app"
binary = app / "Contents/MacOS/ImageGallery"
if not binary.is_file():
    parser.error("Build ImageGallery Release first")
output = args.output.resolve()
output.mkdir(parents=True, exist_ok=True)
profiles = {}
for count in args.sizes:
    marker = output / (("mixed-" if args.mixed else "") + ("active-" if args.active_only else "") + f"{count}.uuid")
    if args.action == "prepare":
        token = str(uuid.uuid4()).upper()
        root = base / token
        root.mkdir(parents=True, exist_ok=False)
        if args.mixed:
            repo = Path(__file__).resolve().parents[1]
            variants = root / "Variants"
            variants.mkdir()
            for name in ("apollo.jpg", "motion-4k-hevc.mp4", "motion-1080p.mp4", "sample-audio.m4a", "artwork-tone.mp3"):
                shutil.copyfile(repo / "ImageGalleryUITests/Resources/test-fixtures" / name, variants / name)
            shutil.copyfile(repo / "ImageGalleryTests/Fixtures/feature-guide.md.txt", variants / "guide.md")
        print("Preparing", count, root, flush=True)
        for action in ("prepare", "verify"):
            subprocess.run([binary, "-ApplePersistenceIgnoreState", "YES",
                            "-performance-storage-root", root,
                            "-performance-defaults-suite", f"{bundle}.Performance.{token}",
                            "-performance-fixture-action", action,
                            "-performance-fixture-count", str(count), "-performance-fixture-seed", "701",
                            *(["-performance-mixed-media"] if args.mixed else []),
                            *(["-performance-active-only"] if args.active_only else [])],
                           env={**os.environ, "IMAGEGALLERY_PERFORMANCE_FIXTURE": "1"}, check=True, timeout=300)
        marker.write_text(token)
    token = str(uuid.UUID(marker.read_text())).upper()
    root = base / token
    manifest = json.loads((root / "manifest.json").read_text())
    check = json.loads((root / "verification.json").read_text())
    if manifest["photoCount"] != count or not check["verified"] or check["logicalDigest"] != manifest["logicalDigest"]:
        raise ValueError("Unverified library")
    if (manifest["trashedCount"] == 0) != args.active_only:
        raise ValueError("Unexpected trash profile")
    if manifest["profileID"].startswith("mixed-") != args.mixed:
        raise ValueError("Unexpected media profile")
    profiles[str(count)] = str(root)

if args.action == "measure":
    template = max(products.glob("ImageGallery*.xctestrun"), key=lambda p: p.stat().st_mtime)
    spec = plistlib.loads(template.read_bytes())
    if "TestConfigurations" in spec:
        targets = [t for config in spec["TestConfigurations"] for t in config["TestTargets"]]
    else:
        targets = [v for k, v in spec.items() if not k.startswith("__")]
    token = uuid.uuid4().hex
    runner = products / f"Scale-{token}.xctestrun"
    for target in targets:
        if target.get("IsUITestBundle"):
            target.setdefault("EnvironmentVariables", {}).update({
                "IG_MEMORY_SESSION": str(args.memory_session or 0),
                "IG_FRAME_SWEEP": "1" if args.frame_sweep else "0",
                "IG_SCROLL_STRESS": "1" if args.scroll_stress else "0",
                "IG_SCALE_PROFILES": json.dumps(profiles), "IG_SCALE_APP": str(app), "IG_SCALE_ID": token
            })
    runner.write_bytes(plistlib.dumps(spec))
    subprocess.run(["xcodebuild", "test-without-building", "-xctestrun", runner, "-destination", "platform=macOS",
                    "-parallel-testing-enabled", "NO", "-only-testing:ImageGalleryUITests/LibraryScaleUITest",
                    "-resultBundlePath", output / f"{token}.xcresult"], check=True)
    for count, root in profiles.items():
        for mode in (["session"] if args.memory_session else ["first", "repeat"]):
            metrics = Path(root) / "Metrics" / f"{token}-{mode}.json"
            payload = json.loads(metrics.read_text())
            grid_stages = [sample["stage"] for sample in payload.get("gridSamples", [])]
            if args.frame_sweep:
                sweep = [stage for stage in grid_stages if stage.startswith("sweep-")]
                if sweep != [f"sweep-{step}" for step in range(0, 241, 10)]:
                    raise ValueError("Incomplete sweep memory samples")
            if args.memory_session:
                commits = [stage for stage in grid_stages if stage.startswith("snapshot")]
                expected = ["snapshotStart", "snapshotBuilt", "snapshotApplied"]
                if len(commits) < 6 * args.memory_session or commits != expected * (len(commits) // 3):
                    raise ValueError("Incomplete page commit memory samples")
                exits = [stage for stage in grid_stages if stage.startswith("exit-")]
                markers = [stage for stage in grid_stages if stage.startswith("exit-")
                           or stage in ("exitSyncEnd", "gridReady")]
                if len(exits) != args.memory_session or markers != [
                    stage for entry in exits for stage in (entry, "exitSyncEnd", "gridReady")
                ]:
                    raise ValueError("Incomplete viewer exit samples")
                if args.mixed:
                    frames = [stage for stage in grid_stages if stage.startswith("video")]
                    capture = ["videoCaptureStart", "videoPaused", "videoBuffer", "videoFrameReady",
                               "videoCaptureEnd", "videoDetachStart", "videoDetachEnd"]
                    if frames != capture * exits.count("exit-mp4"):
                        raise ValueError("Incomplete video frame capture or player layer teardown")
                for entry in set(exits):
                    if not payload["intervals"].get("ViewerReturnTick-" + entry[5:], {}).get("count"):
                        raise ValueError("Missing return ticks for " + entry)
                stages = ["ready"] + ["turn", "browse", "viewer", "return", "unfiled", "all"] * args.memory_session
                stages += ["idle", "release", "settled"]
                for metric in ("ViewerExitSync", "ViewerGridReady", "ViewerReturnTransition"):
                    if payload["intervals"].get(metric, {}).get("count") != args.memory_session:
                        raise ValueError("Incomplete viewer measurement: " + metric)
                for stage in ("Browse", "Return"):
                    visible = payload["events"].get(stage + "Visible", 0)
                    placeholders = payload["events"].get(stage + "Placeholder", 0)
                    if visible < args.memory_session or not 0 <= placeholders <= visible:
                        raise ValueError("Invalid viewport measurement: " + stage)
                if ([v["stage"] for v in payload.get("samples", [])] != stages
                        or payload["events"].get("ViewerPresented", 0) < args.memory_session
                        or payload["intervals"].get("GridSnapshotApply", {}).get("count", 0) < 2 * args.memory_session
                        or payload["samples"][-2]["entries"] != 0
                        or payload["samples"][-2]["cachedBytes"] != 0):
                    raise ValueError("Incomplete memory session")
            if args.mixed:
                if payload["events"].get("PeakFormats", 0) < 2:
                    raise ValueError("No overlapping mixed thumbnail requests")
                for ext in ("jpg", "mp4", "mp3", "pdf", "md", "m4a"):
                    if not payload["intervals"].get("GridAssigned-" + ext, {}).get("count"):
                        raise ValueError("Missing thumbnail assignment for " + ext)
                if args.memory_session:
                    for ext in ("jpg", "mp4", "mp3", "pdf", "md"):
                        if not payload["events"].get("SessionOpen-" + ext):
                            raise ValueError("Missing viewer for " + ext)
            if args.frame_sweep and (payload["intervals"].get("GridFrameGap", {}).get("count") != 240
                                     or not payload["events"].get("GridSweepTurn")):
                raise ValueError("Incomplete frame sweep")
            if not payload["intervals"].get("GridDataMapBuild"):
                raise ValueError("No grid measurements")
            if not payload["intervals"].get("StartupToThumbnailAssignment", {}).get("count"):
                raise ValueError(f"Missing first thumbnail for {count} {mode}")
            # Each batch contains at most 512 records. Reject empty or partial
            # scans before reporting a deceptively low memory footprint.
            batches = payload["intervals"].get("ExternalFileAvailabilityScan", {}).get("count", 0)
            rows = payload["events"].get("AvailabilityRows", 0)
            if rows != int(count):
                raise ValueError(f"Expected {count} availability rows for {mode}, got {rows}")
            if batches * 512 < int(count):
                raise ValueError(f"Incomplete availability scan for {count} {mode}: {batches} batches")
            (output / f"{token}-{count}-{mode}.json").write_bytes(metrics.read_bytes())
