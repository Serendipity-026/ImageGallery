"""Render a deterministic viewer preview with local Chrome."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess

folder = Path(__file__).resolve().parent
chrome = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
with TemporaryDirectory() as profile:
    for size, suffix in [('1440,900', ''), ('690,500', '-narrow')]:
        for theme in ['light', 'dark']:
            for mode, query in [('target',''),('feedback','&zoomed'),('neutral','&neutral'),('quiet','&quiet')]:
                path = folder / f'04{suffix}-{theme}-{mode}.png'
                url = (folder.parent / '01/library.html').as_uri() + f'?viewer&still&theme={theme}' + query
                subprocess.run([chrome, '--headless', '--virtual-time-budget=2500', '--disable-background-networking', '--no-first-run',
                                '--user-data-dir='+profile, '--force-device-scale-factor=1',
                                '--window-size='+size, '--screenshot='+str(path), url], check=True, timeout=30)
