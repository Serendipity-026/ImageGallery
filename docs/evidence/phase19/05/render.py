"""Generate the ten 1x settings comparisons."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess

folder = Path(__file__).resolve().parent
chrome = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
pages = ['general', 'library', 'viewing', 'browser', 'risk']
if __name__ == '__main__':
    with TemporaryDirectory() as profile:
        for theme in ['light', 'dark']:
            for page in pages:
                path = folder / f'05-{theme}-{page}-target.png'
                url = (folder / 'settings.html').as_uri() + f'?page={page}&theme={theme}'
                subprocess.run([chrome, '--headless', '--disable-background-networking', '--no-first-run',
                                '--user-data-dir='+profile, '--force-device-scale-factor=1',
                                '--window-size=820,600', '--screenshot='+str(path), url], check=True, timeout=30)
