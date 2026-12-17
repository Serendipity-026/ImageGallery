from pathlib import Path
import subprocess,tempfile
folder=Path(__file__).resolve().parent
s=(folder/'library.html').read_text().replace('<title>',f'<base href="{folder.as_uri()}/"><title>')
s=s.replace('</html>',"""<script>
window.onload=()=>{
 const checks=[];
 for(let i=0;i<5;i++){
  zoom.value=i;resize(0);
  const images=[...document.images];
  const chosen=grid.querySelector('[aria-pressed=true]');
  const row=chosen.querySelector('footer').getBoundingClientRect();
  if(images.length!==6||images.some(img=>!img.naturalWidth||img.getBoundingClientRect().bottom>img.closest('button').querySelector('footer').getBoundingClientRect().top)||grid.scrollWidth>grid.clientWidth||row.width<106||!chosen.textContent.includes('chelsea.png'))throw Error('layout');
  checks.push(new Set(images.map(img=>img.closest('button').offsetLeft)).size);
 }
 document.title='PASS '+checks.join(',');
};
</script></html>""")
with tempfile.TemporaryDirectory() as tmp:
 t=Path(tmp)/'test.html';t.write_text(s)
 for size in ['1440,900','690,500']:
  for theme in ['light','dark']:
   result=subprocess.check_output(['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome','--headless','--disable-background-networking','--no-first-run','--user-data-dir='+tmp+'/profile','--window-size='+size,'--dump-dom',t.as_uri()+'?photos&theme='+theme],stderr=subprocess.DEVNULL,timeout=30).decode()
   title=result.split('<title>')[1].split('</title>')[0]
   print(size,theme,title)
   assert title.startswith('PASS')
