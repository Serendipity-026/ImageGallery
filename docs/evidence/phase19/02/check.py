"""Run the interactive inspector contract in an isolated, offline browser profile."""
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
 const btn=$('#info'),field=$('#note'),panel=$('#details');
 check(document.body.dataset.ready==='yes','load');
 if(params.get('theme')==='dark')check(matchMedia('(prefers-reduced-motion: reduce)').matches,'motion emulation');
 check($('#name').textContent==='chelsea.png' && $('#summary').textContent.includes('451 × 300'),'identity');
 const original=grid.children[1];
 function settle(){
  const animations=document.getAnimations();
  if(matchMedia('(prefers-reduced-motion: reduce)').matches)check(!animations.length,'reduced motion');
  animations.forEach(a=>a.finish());
 }
 for(let i=0;i<5;i++){
  zoom.value=i;resize(0);zoom.dispatchEvent(new Event('input'));
  const rect=()=>original.getBoundingClientRect();
  const closed=rect();
  btn.click();settle();
  check(!panel.hidden && rect().right<=panel.getBoundingClientRect().left,'overlap');
  check(panel.scrollWidth<=panel.clientWidth && $('.fields').scrollWidth<=$('.fields').clientWidth,'overflow');
  check(original.getAttribute('aria-pressed')==='true','selection');
  $('#close').click();settle();
  check(panel.hidden && document.activeElement===btn,'return focus');
  check(['x','y','width'].every(k=>Math.abs(closed[k]-rect()[k])<1),'geometry '+i+' '+[closed.x,closed.y,closed.width,rect().x,rect().y,rect().width]);
 }
 btn.click();settle();
 $('#close').click();settle();
 grid.lastElementChild.click();
 grid.scrollTop=grid.scrollHeight;
 const offset=grid.scrollTop;
 btn.click();settle();
 $('#close').click();settle();
 check(Math.abs(offset-grid.scrollTop)<1,'scroll return');
 original.click();
 btn.click();settle();
 $('#stars').children[3].click();
 $('#colors').children[2].click();
 field.value='测试备注';field.dispatchEvent(new Event('input'));
 grid.children[2].click();
 check(!field.value&&$('#name').textContent==='coffee.png','isolation');
 original.click();
 check(field.value==='测试备注'&&original.querySelectorAll('.rated').length===4,'restore');
 check($('#colors').children[2].getAttribute('aria-pressed')==='true','swatch');
 check(panel.querySelectorAll('dd button').length===2&&!panel.querySelector('.readonly input'),'attributes');
 field.focus();
 const escape=()=>document.activeElement.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}));
 escape();check(!panel.hidden,'edit focus');
 escape();check(panel.hidden,'escape');
 document.title='PASS';
});
</script>"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "check.html"
    path.write_text(html.replace("</html>", test + "</html>"))
    for size in ["1440,900", "690,500"]:
        for theme in ["light", "dark"]:
            url = path.as_uri() + "?details&closed&theme=" + theme
            result = subprocess.check_output([
                "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "--headless",
                "--disable-background-networking", "--no-first-run", "--user-data-dir=" + tmp + "/profile",
                * (["--force-prefers-reduced-motion"] if theme == "dark" else []),
                "--virtual-time-budget=4000", "--window-size=" + size, "--dump-dom", url
            ], stderr=subprocess.DEVNULL, timeout=30).decode()
            title = result.split("<title>")[1].split("</title>")[0]
            print(size, theme, title)
            if title != "PASS":
                raise SystemExit(1)
