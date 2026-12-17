"""Run the interactive filter contract in an isolated, offline browser profile."""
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
 check(document.body.dataset.ready==='yes','load');
 const hit=n=>$('#summary b').textContent.includes(n+' / 6');
 const kinds=$('#kinds').children;
 check(hit(6)&&$('#summary small').textContent.includes('3 个选项'),'count');
 const rows=new Set([...kinds].map(b=>b.offsetTop));
 check(rows.size===(params.has('en')?2:1),'wrap '+rows.size);
 const fields=$('.fields'),save=$('#save');
 check(fields.scrollWidth<=fields.clientWidth,'overflow');
 const y=save.getBoundingClientRect().bottom;
 fields.scrollTop=fields.scrollHeight;
 check(y===save.getBoundingClientRect().bottom&&y<=innerHeight,'fixed save');
 save.click();
 const input=$('dialog input');
 input.value='未评分';
 $('form').requestSubmit();
 check(! $('dialog').open&&$('#saved button'),'save');
 kinds[0].click();
 check(hit(0)&&!$('#empty').hidden,'video only');
 $('#empty button').click();
 check(hit(6)&&save.disabled,'reset');
 $('#saved button').click();
 check(hit(6)&&!save.disabled&&kinds[1].getAttribute('aria-pressed')==='true','recall');
 $('#ratings button').click();
 check(hit(0)&&$('#ratings button:last-child').getAttribute('aria-pressed')==='false','rating');
 document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'}));
 check($('#filters').hidden&&document.activeElement===$('#filterToggle')&&hit(0),'escape');
 $('#filterToggle').click();
 $('#clear').click();
 check(hit(6)&&grid.children[1].getAttribute('aria-pressed')==='true','restore');
 $('#size').selectedIndex=2;
 $('#size').dispatchEvent(new Event('change'));
 check(hit(0),'size');
 $('#clear').click();
 $('#labels button').click();
 check(hit(6),'unlabelled');
 $('#labels button').click();
 $('#labels button:nth-child(2)').click();
 check(hit(0),'color');
 if(params.has('en'))check(kinds[2].offsetTop===kinds[0].offsetTop&&kinds[3].offsetTop===kinds[4].offsetTop,'3+2');
 document.title='PASS';
});
</script>"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "check.html"
    path.write_text(html.replace("</html>", test + "</html>"))
    for size in ["1440,900", "690,500"]:
        for theme in ["light", "dark"]:
            url = path.as_uri() + "?filter&theme=" + theme + ("&en" if theme == "dark" else "")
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
