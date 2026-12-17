// This fixture contains six unlabelled, unrated images under 1 MB each.
{
 const css=document.createElement('link');
 css.rel='stylesheet';
 css.href='../03/filter.css';
 css.onload=()=>document.body.dataset.ready='yes';
 document.head.append(css);
 document.title='03 · 图库与筛选';
 const panel=document.createElement('div');
 panel.id='filters';
 panel.setAttribute('role','region');
 panel.setAttribute('aria-label','筛选');
 const kinds=params.has('en')?['Images','Videos','Audio','Documents','Web links']:['图片','视频','音频','文档','网页'];
 const colors=['无色标','红色','橙色','黄色','绿色','蓝色','粉红色','紫色'];
 panel.innerHTML=`
  <div class="heading"><h1>筛选</h1><button id="clear">全部清除</button><button id="close" aria-label="关闭筛选">×</button></div>
  <div id="summary" role="status"><b></b><small></small></div>
  <div class="fields">
   <h3>文件类型</h3>
   <div id="kinds">${kinds.map(k=>'<button>'+k+'</button>').join('')}</div>
   <label for="size">文件大小</label>
   <select id="size"><option>不限大小</option><option>小于 1 MB</option><option>1–10 MB</option><option>10–100 MB</option><option>100 MB 及以上</option></select>
   <h3>标签</h3><small>暂无标签</small>
   <h3>色标</h3><div id="labels">${['transparent','#c95049','#d58238','#c6a33c','#589567','#5288bf','#d67499','#9672b0'].map((c,i)=>'<button aria-label="'+colors[i]+'" style="--swatch:'+c+'"></button>').join('')}</div>
   <h3>最低评分</h3><div id="ratings">${[1,2,3,4,5].map(n=>'<button aria-label="至少 '+n+' 星">☆</button>').join('')}<button>未评分</button></div>
   <div id="saved" hidden><h3>本页收藏的条件</h3></div>
  </div>
  <div class="actions"><button id="save">${icon('folder')}保存为智能项目</button></div>
  <dialog aria-label="保存为智能项目"><form><b>保存为智能项目</b><label>名称<input maxlength="40" required></label><small>仅保留在本次试用中</small><button type="button">取消</button><button>保存</button></form></dialog>`;
 $('main').append(panel);
 const toggle=$('#filterToggle'), size=$('#size'), dialog=$('dialog');
 const types=[...$('#kinds').children], labels=[...$('#labels').children], ratings=[...$('#ratings').children];
 const empty=document.createElement('div');
 empty.id='empty';
 empty.innerHTML='<b>没有符合条件的素材</b><button>清除筛选</button>';
 grid.append(empty);
 if(params.has('en'))$('#kinds').className='long';
 const initial=()=>({types:[],colors:[],rating:0,size:0});
 let state=initial();
 function render(){
  const {types:selected,colors:marks,rating,size:index}=state;
  const summary=[];
  if(selected.length)summary.push(selected.map(i=>kinds[i]).join('或'));
  if(index)summary.push(size.options[index].text);
  if(marks.length)summary.push(marks.map(i=>colors[i]).join('或'));
  if(rating)summary.push(rating===6?'未评分':'至少 '+rating+' 星');
  const count=selected.length+marks.length+Number(!!rating)+Number(!!index);
  const match=(!selected.length||selected.includes(0))&&(!marks.length||marks.includes(0))&&index<2&&(!rating||rating===6);
  const hits=match?photos.length:0;
  for(const cell of grid.querySelectorAll('button[aria-pressed]'))cell.hidden=!match;
  empty.hidden=match;
  $('header small').textContent=hits+' 项'+(match?' · 已选 1':'');
  $('#summary b').textContent='匹配 '+hits+' / '+photos.length+' 项';
  $('#summary small').textContent=count?count+' 个选项 · '+summary.join('，且'):'当前未限制条件';
  $('#clear').disabled=$('#save').disabled=!count;
  toggle.classList.toggle('filtered',!!count);
  toggle.setAttribute('aria-label','筛选，已选 '+count+' 项');
  size.selectedIndex=index;
  types.forEach((b,i)=>b.setAttribute('aria-pressed',selected.includes(i)));
  labels.forEach((b,i)=>b.setAttribute('aria-pressed',marks.includes(i)));
  ratings.forEach((b,i)=>{
   b.setAttribute('aria-pressed',rating===i+1);
   if(i<5)b.textContent=rating<=5&&rating>i?'★':'☆';
  });
 }
 function bindChoices(buttons,key){
  buttons.forEach((b,i)=>b.onclick=()=>{
   const values=state[key];
   state[key]=values.includes(i)?values.filter(v=>v!==i):[...values,i].sort();
   render();
  });
 }
 bindChoices(types,'types');
 bindChoices(labels,'colors');
 ratings.forEach((b,i)=>b.onclick=()=>{state.rating=state.rating===i+1?0:i+1;render()});
 size.onchange=()=>{state.size=size.selectedIndex;render()};
 $('#clear').onclick=$('#empty button').onclick=()=>{
  state=initial();render();
  (panel.hidden?toggle:types[0]).focus();
 };
 const compact=matchMedia('(max-width:900px)');
 function layout(){
  const hide=compact.matches&&!panel.hidden;
  document.body.classList.toggle('compact',hide);
  $('#sidebar').disabled=hide;
 }
 compact.onchange=layout;
 function openPanel(open){
  panel.hidden=!open;
  toggle.setAttribute('aria-expanded',open);
  layout();
 }
 toggle.onclick=()=>{openPanel(panel.hidden);if(!panel.hidden)$('#close').focus()};
 $('#close').onclick=()=>{openPanel(false);toggle.focus()};
 document.addEventListener('keydown',e=>{
  if(e.key==='Escape'&&!panel.hidden&&!dialog.open)$('#close').click();
 });
 const name=$('dialog input');
 $('#save').onclick=()=>{name.value='';dialog.showModal();name.focus()};
 $('dialog button').onclick=()=>dialog.close();
 $('form').onsubmit=e=>{
  e.preventDefault();
  if(!name.value.trim()){name.focus();return}
  const preset=structuredClone(state);
  const button=document.createElement('button');
  button.textContent=name.value.trim();
  button.onclick=()=>{state=structuredClone(preset);render()};
  $('#saved').append(button);
  $('#saved').hidden=false;
  dialog.close();
  button.focus();
 };
 if(!params.has('default'))state={...initial(),types:[0,1],rating:6};
 render();
 openPanel(true);
}
