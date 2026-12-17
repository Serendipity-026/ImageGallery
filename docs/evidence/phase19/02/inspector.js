// The review variant shares 01's grid, photo fixtures, zoom and theme controls.
(()=>{
document.title='02 · 图库与详情';
const style=document.createElement('link');
style.rel='stylesheet';
style.href='../02/inspector.css';
document.head.append(style);

const files=[
 ['apollo.jpg',69708],['chelsea.png',240512],['coffee.png',466706],
 ['grass.png',217893],['gravel.png',194247],['rocket.jpg',112525]
].map(([name,bytes])=>({name,bytes,rating:0,color:0,tags:'',album:'',note:'',date:''}));
files[1].date='2009-02-09';
const colors=['transparent','#e84e43','#ee9230','#efc644','#4aaa65','#4088da','#e76596','#995eda'];
const colorLabels=['无色标','红色','橙色','黄色','绿色','蓝色','粉红色','紫色'];
let index=1;
const toggle=document.createElement('button');
toggle.id='info';
toggle.setAttribute('aria-label','素材详情');
toggle.setAttribute('aria-controls','details');
toggle.title='素材详情';
toggle.innerHTML=icon('sidebar');
$('#theme').before(toggle);
const panel=document.createElement('div');
panel.id='details';
panel.setAttribute('role','region');
panel.setAttribute('aria-label','素材详情');
panel.innerHTML=`
 <div class="heading"><h1>素材详情</h1><button id="close" aria-label="关闭详情">×</button></div>
 <div class="fields">
  <div class="identity"><img alt=""><div><b id="name"></b><small id="summary"></small></div>
   <button id="rename" aria-label="重命名" title="重命名"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6"><path d="M4 20l1-5L17 3l4 4L9 19zM14 6l4 4"/></svg></button></div>
  <div class="group">
   <h3>整理</h3>
   <div class="line"><span>评分</span><div id="stars" role="group" aria-label="评分"></div></div>
   <div class="line"><span>色标</span><div id="colors" role="group" aria-label="色标"></div></div>
   <label class="line">标签<input id="tags" placeholder="添加标签" autocomplete="off"></label>
   <label class="line">相簿<select id="album"><option value="">未加入相簿</option><option>摄影选集</option><option>灵感参考</option></select></label>
   <label class="line">素材日期<input type="date" id="date"></label>
   <small id="origin"></small>
   <label class="memo">备注<textarea id="note" rows="3" placeholder="写下这张素材的备注…"></textarea></label>
  </div>
  <div class="group readonly">
   <h3>文件属性 <small>只读</small></h3>
   <dl></dl>
   <div id="feedback" role="status"></div>
  </div>
 </div>`;
$('main').append(panel);

function buttons(root,labels,action){
 labels.forEach((label,i)=>{
  const b=document.createElement('button');
  b.title=label;
  b.setAttribute('aria-label',label);
  b.onclick=()=>{action(files[index],i);paint()};
  root.append(b);
 });
}
buttons($('#stars'),['1 星','2 星','3 星','4 星','5 星'],(file,i)=>{
 file.rating=file.rating===i+1?0:i+1;
});
buttons($('#colors'),colorLabels,(file,i)=>file.color=i);
function paint(){
 const file=files[index],cell=grid.children[index];
 [...$('#stars').children].forEach((b,i)=>{
  b.textContent=i<file.rating?'★':'☆';
  b.setAttribute('aria-pressed',i+1===file.rating);
  cell.querySelectorAll('footer span')[i].classList.toggle('rated',i<file.rating);
 });
 [...$('#colors').children].forEach((b,i)=>{
  b.style.setProperty('--swatch',colors[i]);
  b.setAttribute('aria-pressed',i===file.color);
 });
 cell.querySelector('footer b').style.background=colors[file.color];
}
function row(label,value,copy=false){
 const key=document.createElement('dt'),val=document.createElement('dd');
 key.textContent=label;
 val.textContent=value;
 if(copy){
  const btn=document.createElement('button');
  btn.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6"><rect x="8" y="8" width="12" height="13" rx="2"/><path d="M15 5V3H3V16H5"/></svg>';
  btn.title='复制'+label;
  btn.setAttribute('aria-label',btn.title);
  btn.onclick=async()=>{
   const current=index;
   try{
    await navigator.clipboard.writeText(value);
    if(index===current) $('#feedback').textContent=label+'已复制';
   }catch{
    if(index===current) $('#feedback').textContent='请选中属性文字手动复制';
   }
  };
  val.append(btn);
 }
 $('#details dl').append(key,val);
}
function display(){
 const file=files[index],cell=grid.children[index],img=cell.querySelector('img');
 const type=photos[index].split('.').pop().toUpperCase();
 $('#name').textContent=file.name;
 $('#name').title=file.name;
 cell.setAttribute('aria-label',file.name);
 cell.querySelector('strong').textContent=file.name;
 $('.identity img').src=img.src;
 $('#summary').textContent=type+'  ·  '+img.naturalWidth+' × '+img.naturalHeight+' px';
 for(const id of ['tags','album','date','note']) $('#'+id).value=file[id];
 $('#feedback').textContent='';
 showOrigin();
 $('#details dl').replaceChildren();
 row('文件名',file.name,true);
 row('文件类型',type);
 row('尺寸',img.naturalWidth+' × '+img.naturalHeight+' px',true);
 row('文件大小',(file.bytes/1024).toFixed(1)+' KiB');
 paint();
}
function showOrigin(){
 const value=files[index].date;
 $('#origin').textContent=!value?'':index===1&&value==='2009-02-09'?'来自拍摄元数据':'手动指定';
}
for(const id of ['tags','album','date','note']){
 $('#'+id).oninput=e=>{files[index][id]=e.target.value;showOrigin()};
}
$('#rename').onclick=()=>{
 const file=files[index],dot=file.name.lastIndexOf('.');
 const draft=prompt('修改样稿中的文件名',file.name.slice(0,dot))?.trim();
 if(!draft)return;
 if(/[/:]/.test(draft))return alert('名称不能包含 / 或 :');
 file.name=draft+file.name.slice(dot);
 display();
};

const current=()=>grid.children[index];
function reveal(){
 const a=current().getBoundingClientRect(),g=grid.getBoundingClientRect();
 if(a.top<g.top || a.bottom>g.bottom)current().scrollIntoView({block:'nearest'});
}
[...grid.children].forEach((cell,i)=>cell.addEventListener('click',()=>{
 index=i; display();reveal();
}));
const narrow=matchMedia('(max-width:900px)');
function fit(){
 const opened=!panel.hidden,compact=opened&&narrow.matches;
 document.body.classList.toggle('compact',compact);
 $('#sidebar').disabled=compact;
 const size=parseInt(grid.style.getPropertyValue('--size'));
 const available=grid.clientWidth-(narrow.matches?24:32);
 const base=available+(opened?panel.offsetWidth:0)-(compact&&!document.body.classList.contains('hide')?190:0);
 const ideal=Math.max(1,Math.floor((base+8)/(size+8)));
 const count=Math.max(1,Math.min(ideal,Math.floor((available+8)/118)));
 grid.style.gridTemplateColumns='repeat('+count+',minmax(0,1fr))';
 reveal();
}
let anchor;
function open(show){
 const animate=document.body.dataset.ready && !matchMedia('(prefers-reduced-motion: reduce)').matches;
 const cells=[...grid.children];
 const previous=cells.map(cell=>cell.getBoundingClientRect());
 for(const cell of cells)cell.getAnimations().forEach(animation=>animation.cancel());
 if(show)anchor={index,step:zoom.value,width:innerWidth,top:grid.scrollTop};

 panel.hidden=!show;
 toggle.setAttribute('aria-expanded',show);
 fit();
 if(!show){
  if(anchor && index===anchor.index && zoom.value===anchor.step && innerWidth===anchor.width){
   grid.scrollTop=anchor.top;
   reveal();
  }
  toggle.focus({preventScroll:true});
 }
 if(!animate || !grid.clientWidth)return;
 const motion={duration:160,easing:'cubic-bezier(.2,.65,.25,1)'};
 if(show)panel.animate([{opacity:.3,transform:'translateX(12px)'},{opacity:1,transform:'none'}],motion);
 cells.forEach((cell,i)=>{
  const rect=cell.getBoundingClientRect(),before=previous[i];
  if(!before.width || rect.bottom<0 || rect.top>innerHeight)return;
  const x=before.left-rect.left,y=before.top-rect.top;
  cell.animate([{transform:'translate('+x+'px,'+y+'px)'},{transform:'none'}],motion);
 });
}
toggle.onclick=()=>open(panel.hidden);
$('#close').onclick=()=>open(false);
document.addEventListener('keydown',e=>{
 if(e.key==='Escape'&&!e.isComposing&&!panel.hidden){
  if(e.target.matches('textarea,input,select'))e.target.blur();
  else open(false);
 }
});
window.addEventListener('resize',fit);
for(const selector of ['#minus','#plus','#sidebar'])$(selector).addEventListener('click',fit);
zoom.addEventListener('input',fit);
function start(){
 display();
 open(!params.has('closed'));
 document.body.dataset.ready='yes';
}
if(document.readyState==='complete')start();
else window.addEventListener('load',start,{once:true});
})();
