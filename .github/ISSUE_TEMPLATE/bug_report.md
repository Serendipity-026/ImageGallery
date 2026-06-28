---
name: Bug report
about: Report a reproducible bug in ImageGallery
title: "[Bug] <one-line summary>"
labels: ["bug", "needs-triage"]
assignees: []
---

## Summary

<!-- One sentence: what's broken, where, and what you expected. -->

## Environment

<!-- Run these commands and paste the output. -->

```text
macOS:        <e.g. 15.5 (24F74)>
Xcode:        <e.g. 16.4 / 26.0>
ImageGallery: <e.g. 1.0 (1) — see ImageGallery > About ImageGallery>
Build:        <Debug / Release, App Store / standalone .dmg>
```

## Steps to reproduce

<!-- Numbered, minimal. -->

1. …
2. …
3. …

## Expected behavior

<!-- What you expected to happen. -->

## Actual behavior

<!-- What actually happened. Include screenshots if relevant. -->

## Crash log (if applicable)

<!-- Drag the latest ~/Library/Logs/ImageGallery/crash-<timestamp>.log file here. -->
<!-- If you can't reproduce the crash, run `ls -t ~/Library/Logs/ImageGallery/ | head -3` and paste. -->

<details>
<summary>crash log (click to expand)</summary>

```
<paste log here>
```

</details>

## Console.app output (if applicable)

<!-- Console.app > Filter "subsystem:com.iridescent.ImageGallery" -->
<!-- Right-click a row > Copy > paste here. -->

## Screenshots / screen recordings

<!-- Drag image / video file. -->

## Workaround

<!-- If you found a temporary workaround, share it. -->

## Related

<!-- Links to related issues, PRs, or external resources. -->

- …
PR_EOF
echo "bug_report.md created:" && wc -l /Users/iridescent/Desktop/软件设计/ImageGallery/ImageGallery/.github/ISSUE_TEMPLATE/bug_report.md