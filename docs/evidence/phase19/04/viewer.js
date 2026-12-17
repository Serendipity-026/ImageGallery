// Review only. Keep the real thumbnail DOM mounted under the viewer.
{
 const sheet=document.createElement('link');
 sheet.rel='stylesheet';
 sheet.href='../04/viewer.css';
 document.title='04 · 沉浸查看';
 const viewer=document.createElement('div');
 viewer.id='viewer';
 viewer.hidden=true;
 viewer.tabIndex=-1;
 viewer.setAttribute('role','dialog');
 viewer.setAttribute('aria-modal','true');
 viewer.setAttribute('aria-label','查看照片');
 Object.assign(icons,{back:'M14 4L6 12L14 20',next:'M10 4L18 12L10 20',minus:'M4 12H20',plus:'M4 12H20M12 4V20'});
 viewer.innerHTML=`
  <div id="stage"><img id="art" draggable="false"></div>
  <div id="tools">
   <div><button id="back" aria-label="返回图库">${icon('back')}<span>图库</span></button><span id="position"></span></div>
   <div><button id="prev" aria-label="上一张">${icon('back')}</button><span id="filename"></span><button id="next" aria-label="下一张">${icon('next')}</button></div>
   <div><button id="paper" title="切换背景"></button>
    <button id="out" aria-label="缩小">${icon('minus')}</button>
    <button id="fit" title="适应窗口 (0)"></button>
    <button id="in" aria-label="放大">${icon('plus')}</button></div>
  </div>
  <output id="feedback" aria-live="polite"></output>`;
 document.body.append(viewer);
 const cells=[...grid.children],stage=$('#stage'),art=$('#art'),tools=$('#tools'),feedback=$('#feedback');
 const reduced=matchMedia('(prefers-reduced-motion:reduce)');
 let index=1,scale=1,x=0,y=0,drag,idle,hud,flight,backdrop;
 const clamp=(n,max)=>Math.max(-max,Math.min(n,max));
 function layout(){
  if(viewer.hidden)return;
  const img=cells[index].querySelector('img');
  const w=stage.clientWidth,h=stage.clientHeight;
  const factor=Math.min(1,w/img.naturalWidth,h/img.naturalHeight)*scale;
  const width=img.naturalWidth*factor,height=img.naturalHeight*factor;
  x=clamp(x,Math.max(0,(width-w)/2));
  y=clamp(y,Math.max(0,(height-h)/2));
  Object.assign(art.style,{width:width+'px',height:height+'px',translate:'calc(-50% + '+x+'px) calc(-50% + '+y+'px)'});
  stage.classList.toggle('pannable',width>w||height>h);
  $('#out').disabled=scale===1;
  $('#in').disabled=scale===8;
  $('#fit').textContent=scale===1?'适应':Math.round(scale*100)+'%';
 }
 function reveal(){
  clearTimeout(idle);
  viewer.classList.remove('quiet');
  if(viewer.hidden||params.has('still'))return;
  idle=setTimeout(()=>{
   if(!tools.matches(':hover')&&!tools.contains(document.activeElement)&&!drag)viewer.classList.add('quiet');
  },2200);
 }
 function magnify(value){
  settle();
  const next=Math.min(8,Math.max(1,value));
  x*=next/scale;y*=next/scale;scale=next;
  layout();
  feedback.textContent=scale===1?'适应窗口':'相对适应尺寸 · '+$('#fit').textContent;
  feedback.classList.add('visible');
  clearTimeout(hud);
  if(!params.has('still'))hud=setTimeout(()=>feedback.classList.remove('visible'),1200);
  reveal();
 }
 function paper(neutral){
  viewer.classList.toggle('neutral',neutral);
  $('#paper').textContent=neutral?'中性灰':'暖灰';
 }
 function select(i){
  settle();
  index=i;scale=1;x=y=0;drag=null;
  cells[i].click();
  art.src=cells[i].querySelector('img').src;
  art.alt=$('#filename').textContent=photos[i];
  $('#position').textContent=(i+1)+' / '+photos.length;
  $('#prev').disabled=i===0;
  $('#next').disabled=i===photos.length-1;
  feedback.classList.remove('visible');
  layout();reveal();
 }
 // Animate the visible crop to the thumbnail, keeping the background grid fixed.
 function transition(entering){
  const thumb=cells[index].querySelector('img').getBoundingClientRect();
  const a=art.getBoundingClientRect(),s=stage.getBoundingClientRect();
  if(reduced.matches||params.has('still')||!thumb.width||!a.width)return;
  const start={transform:'none',clipPath:'inset('+[s.top-a.top,a.right-s.right,a.bottom-s.bottom,s.left-a.left].map(n=>Math.max(0,n)+'px').join(' ')+')'};
  const end={transform:'translate('+(thumb.left-a.left)+'px,'+(thumb.top-a.top)+'px) scale('+(thumb.width/a.width)+')',clipPath:'inset(0px)'};
  stage.style.overflow='visible';
  art.style.transformOrigin='top left';
  const paper=getComputedStyle(viewer).backgroundColor;
  const timing={duration:240,easing:"ease-out"};
  backdrop=viewer.animate({backgroundColor:entering?['transparent',paper]:[paper,'transparent']},timing);
  flight=art.animate(entering?[end,start]:[start,end],timing);
  return flight;
 }
 function settle(){
  flight?.cancel();flight=null;
  backdrop?.cancel();backdrop=null;
  stage.style.overflow='';
  layout();
 }
 function open(i){
  if(!viewer.hidden)return;
  viewer.hidden=false;
  $('header').inert=$('main').inert=true;
  viewer.focus({preventScroll:true});
  select(i);
  const motion=transition(true);
  if(motion)motion.onfinish=settle;
 }
 function close(){
  if(viewer.hidden)return;
  settle();
  const cell=cells[index];
  const r=cell.getBoundingClientRect(),box=grid.getBoundingClientRect();
  if(r.bottom<=box.top||r.top>=box.bottom)cell.scrollIntoView({block:'nearest'});
  function finish(){
   settle();
   viewer.hidden=true;viewer.inert=false;
   clearTimeout(idle);clearTimeout(hud);
   $('header').inert=$('main').inert=false;
   cell.focus({preventScroll:true});
  }
  viewer.inert=true;
  const motion=transition(false);
  if(motion)motion.onfinish=finish;else finish();
 }
 $('#back').onclick=close;
 $('#paper').onclick=()=>paper(!viewer.classList.contains('neutral'));
 $('#prev').onclick=()=>select(index-1);
 $('#next').onclick=()=>select(index+1);
 $('#in').onclick=()=>magnify(scale*1.25);
 $('#out').onclick=()=>magnify(scale/1.25);
 $('#fit').onclick=()=>magnify(1);
 stage.ondblclick=()=>magnify(scale===1?2:1);
 stage.onpointerdown=e=>{
  viewer.focus({preventScroll:true});
  settle();
  if(stage.classList.contains('pannable')){drag={x:e.clientX-x,y:e.clientY-y};stage.setPointerCapture(e.pointerId)}
 };
 stage.onpointermove=e=>{
  if(drag){x=e.clientX-drag.x;y=e.clientY-drag.y;layout()}
 };
 stage.onlostpointercapture=()=>{drag=null;reveal()};
 tools.onpointerup=()=>requestAnimationFrame(()=>{
  if(!viewer.hidden&&tools.contains(document.activeElement))viewer.focus({preventScroll:true});
  reveal();
 });
 viewer.onpointermove=viewer.onfocusin=reveal;
 viewer.onkeydown=e=>{
  reveal();
  const action={Escape:'back',ArrowLeft:'prev',ArrowRight:'next','+':'in','=':'in','-':'out','0':'fit'}[e.key];
  if(!action||e.metaKey||e.ctrlKey||e.altKey)return;
  e.preventDefault();
  $('#'+action).click();
 };
 cells.forEach((cell,i)=>{
  cell.ondblclick=()=>open(i);
  cell.onkeydown=e=>{if(e.key==='Enter'){e.preventDefault();open(i)}};
 });
 window.addEventListener('resize',layout);
 sheet.onload=async()=>{
  if(document.readyState!=='complete')await new Promise(done=>window.addEventListener('load',done,{once:true}));
  paper(params.has('neutral'));
  open(1);
  if(params.has('zoomed'))magnify(1.25);
  if(params.has('quiet'))viewer.classList.add('quiet');
  document.body.dataset.ready='yes';
 };
 document.head.append(sheet);
}
