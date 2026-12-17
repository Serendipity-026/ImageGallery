"""Run the interactive viewer contract in an isolated, offline browser profile."""
from pathlib import Path
import subprocess
import tempfile

folder = Path(__file__).resolve().parent
library = folder.parent / "01"
html = (library / "library.html").read_text().replace("<title>", f'<base href="{library.as_uri()}/"><title>')
test = """
<script>
addEventListener('load',async()=>{
 for(let n=0;n<100&&!document.body.dataset.ready;n++)await new Promise(done=>setTimeout(done,25));
 function check(ok,msg){
  if(!ok){document.title='FAIL '+msg;throw Error(msg)}
 }
 const viewer=$('#viewer'),art=$('#art'),stage=$('#stage');
 const rect=e=>e.getBoundingClientRect();
 const wait=ms=>new Promise(done=>setTimeout(done,ms));
 const key=key=>viewer.dispatchEvent(new KeyboardEvent('keydown',{key,bubbles:true}));
 const same=(a,b)=>['x','y','height','width'].every(k=>Math.abs(a[k]-b[k])<1);
 const reduced=matchMedia('(prefers-reduced-motion:reduce)').matches;
 function finish(){
  const motions=art.getAnimations();
  check(reduced?!motions.length:motions.length===1,'transition');
  motions.forEach(a=>{a.finish();a.dispatchEvent(new Event('finish'))});
 }
 check(document.body.dataset.ready==='yes','ready');
 check(reduced===(params.get('theme')==='dark'),'motion setting');
 if(art.getAnimations().length)finish();
 function centered(){
  const a=rect(art);
  check(Math.abs(a.left+a.right-innerWidth)<1&&Math.abs(a.top+a.bottom-innerHeight)<1,'center');
  check(a.top>=rect($('#tools')).bottom-1&&a.bottom<=rect($('#feedback')).top+1,'clearance');
 }
 const initial=rect(art);
 check(initial.width===451&&initial.height===300,"fixture size");
 centered();
 const color=getComputedStyle(viewer).backgroundColor;
 $('#paper').click();
 check(color!==getComputedStyle(viewer).backgroundColor&&same(rect(art),initial),'paper');
 viewer.dispatchEvent(new Event('pointermove'));
 await wait(2400);
 check(viewer.classList.contains('quiet')&&same(initial,rect(art)),'idle');
 viewer.dispatchEvent(new Event('pointermove'));
 check(!viewer.classList.contains('quiet'),'restore');
 $('#back').focus();
 await wait(2300);
 check(!viewer.classList.contains('quiet'),'focus');
 key('+');
 check($('#fit').textContent==='125%'&&$('#feedback').classList.contains('visible'),'125%');
 check(rect(stage).bottom<=rect($('#feedback')).top+1,'zoom clearance');
 await wait(1400);
 check(!$('#feedback').classList.contains('visible'),'timeout');
 for(let i=0;i<14;i++)key('+');
 check($('#fit').textContent==='800%'&&$('#in').disabled,'limit');
 stage.setPointerCapture=()=>{};
 stage.onpointerdown({clientX:0,clientY:0,pointerId:1,target:stage});
 stage.onpointermove({clientX:100000,clientY:100000});
 check(Math.abs(rect(art).left-rect(stage).left)<1&&Math.abs(rect(art).top-rect(stage).top)<1,'pan clamp');
 stage.onlostpointercapture();
 key('0');centered();
 key('ArrowLeft');centered();
 for(let i=1;i<6;i++){key('ArrowRight');centered()}
 check($('#next').disabled,'last');
 key('Escape');finish();
 check(viewer.hidden&&document.activeElement===grid.lastElementChild,'return focus');
 for(let i=0;i<5;i++){
  zoom.value=i;resize(0);
  grid.scrollTop=grid.scrollHeight;
  const offset=grid.scrollTop,cell=grid.lastElementChild,start=rect(cell);
  cell.dispatchEvent(new KeyboardEvent('keydown',{key:'Enter'}));finish();
  key('+');key('Escape');finish();
  check(viewer.hidden&&same(start,rect(cell))&&grid.scrollTop===offset,'scroll '+i);
  check(cell.getAttribute('aria-pressed')==='true'&&document.activeElement===cell,'selection');
 }
 grid.lastElementChild.dispatchEvent(new Event('dblclick'));
 key('ArrowLeft');key('+');key('-');
 check(!art.getAnimations().length&&$('#fit').textContent==='适应','interrupt');
 key('Escape');finish();
 check(document.activeElement===grid.children[4]&&viewer.hidden,'changed item');
 document.title='PASS';
});
</script>"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "check.html"
    path.write_text(html.replace("</html>", test + "</html>"))
    for size in ["1440,900", "690,500"]:
        for theme in ["light", "dark"]:
            url = path.as_uri() + "?viewer&theme=" + theme
            result = subprocess.check_output([
                "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "--headless",
                "--disable-background-networking", "--no-first-run", "--user-data-dir=" + tmp + "/profile",
                * (["--force-prefers-reduced-motion"] if theme == "dark" else []),
                "--virtual-time-budget=9500", "--window-size=" + size, "--dump-dom", url
            ], stderr=subprocess.DEVNULL, timeout=30).decode()
            title = result.split("<title>")[1].split("</title>")[0]
            print(size, theme, title)
            if title != "PASS":
                raise SystemExit(1)
