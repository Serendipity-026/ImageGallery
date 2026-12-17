"""Verify responsive settings geometry and simulated actions."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
from render import folder, chrome

test = """
<script>
function check(ok,msg){if(!ok){document.title='FAIL '+msg;throw Error(msg)}}
const rect=e=>e.getBoundingClientRect(),main=$('main');
for(const b of document.querySelectorAll('nav button')){
 b.click();
 const a=$('article:not([hidden])');
 check(a.id===b.dataset.page&&main.scrollTop===0,'navigation');
 for(const r of a.querySelectorAll('.row:not([hidden])')){
  const v=r.querySelector('.value'),t=r.querySelector('h3');
  check(Math.abs(rect(v).right-rect(r).right)<1,'right');
  check(Math.abs(rect(t).top-rect(v).top)<1,'baseline');
  check(v.scrollWidth<=v.clientWidth&&rect(r.querySelector('p')).width<=336,'width');
 }
 check(main.scrollWidth<=main.clientWidth,'overflow');
 for(const btn of a.querySelectorAll('[data-risk]')){
  btn.focus();btn.click();
  check(dialog.open&&document.activeElement===$('#cancel'),'default focus');
  $('#cancel').click();
  check(!dialog.open&&document.activeElement===btn,'return focus');
 }
}
show('library');
$('#libraryAdvanced').click();
check($('#viewAdvanced').checked&&!$('[data-advanced]').hidden,'advanced');
main.scrollTop=main.scrollHeight;
const last=rect($('#library .risk .row:last-child button'));check(last.top>60&&last.bottom<=innerHeight,'recovery');
mode.selectedIndex=1;mode.onchange();
show('viewing');
check($('#viewing select').disabled,'list');
mode.selectedIndex=0;mode.onchange();
check(!$('#viewing select').disabled,'grid');
$('#badges').click();
check($('[data-images]').hidden,'badges');
const sliderTest=$('[type=range]');
sliderTest.value=16;sliderTest.dispatchEvent(new Event('input'));
check(sliderTest.nextElementSibling.value==='16 pt','slider');
document.title='PASS';
</script>
"""
with TemporaryDirectory() as tmp:
    path = Path(tmp) / 'check.html'
    html = (folder / 'settings.html').read_text().replace('<title>',f'<base href="{folder.as_uri()}/"><title>')
    path.write_text(html.replace('</html>', test+'</html>'))
    for size in ['820,600','720,480']:
        for theme in ['light','dark']:
            result = subprocess.check_output([chrome,'--headless','--disable-background-networking','--no-first-run',
                '--user-data-dir='+tmp+'/profile','--window-size='+size,'--dump-dom',path.as_uri()+'?theme='+theme],
                stderr=subprocess.DEVNULL,timeout=30).decode()
            title = result.split('<title>')[1].split('</title>')[0]
            print(size, theme, title)
            if title != 'PASS':
                raise SystemExit(1)
