const $=s=>document.querySelector(s),params=new URLSearchParams(location.search);
document.body.classList.toggle('dark',params.get('theme')==='dark');
const pages={
 general:['通用','M4 6H20M4 12H20M4 18H20M9 4V8M15 10V14M8 16V20'],
 library:['图库','M3 5H21V19H3ZM3 16L10 9L16 15L18 13L21 16'],
 viewing:['查看','M3 3H10V10H3ZM14 3H21V10H14ZM3 14H10V21H3ZM14 14H21V21H14Z'],
 browser:['浏览器','M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12M2 12H22M12 2Q4 12 12 22Q20 12 12 2']
};
const row=(name,desc,control,attr='')=>`<div class="row" ${attr}><div><h3>${name}</h3><p>${desc}</p></div><div class="value">${control}</div></div>`;
const group=(title,rows,cls='')=>`<section class="${cls}"><h2>${title}</h2>${rows}</section>`;
const pick=(options,i=0)=>'<select>'+options.split('|').map((v,n)=>'<option '+(i===n?'selected':'')+'>'+v+'</option>').join('')+'</select>';
const toggle=(id,on=false)=>`<input type="checkbox" role="switch" id="${id}" ${on?'checked':''}>`;
const slider=(min,v)=>`<input type="range" min="${min}" max="16" value="${v}"><output>${v} pt</output>`;
const action=text=>'<button data-demo>'+text+'</button>';
const caution=text=>'<button data-risk>'+text+'</button>';
const advanced=id=>row('显示高级设置','在图库和查看中显示诊断与缓存选项。',toggle(id));
const content={
 general:
 group('日常偏好',
 row('语言 / Language','保存后在下次启动时生效。',pick('简体中文|繁體中文|English'))+
 row('外观','跟随系统时，与 macOS 同步切换。','<div class="segments" role="group" aria-label="外观"><button aria-pressed="true">跟随系统</button><button aria-pressed="false">浅色</button><button aria-pressed="false">深色</button></div>'))+
 group('默认行为',
 row('图库显示方式','切换后立即应用于图库。',pick('网格|列表'))+
 row('默认排序','更改图库的排列顺序。',pick('文件名 A → Z|文件名 Z → A|导入时间'))) +
 group('恢复设置',row('所有偏好设置','将全部偏好恢复为默认值。照片和图库数据会保留。',caution('恢复全部为默认…')),'risk'),
 library:
 group('导入与存储',
 row('数据文件夹','/Users/Demo/Library/Application Support/ImageGallery',action('在 Finder 中显示'))+
 row('默认导入文件夹','未设置，导入时选择存放位置。',action('选择…')))+
 group('回收站',row('保留时长','超过保留期限的项目将自动永久删除。',pick('1 天|7 天|30 天|90 天',2)))+
 group('维护操作',row('创建备份','保存当前图库的副本并校验。',action('创建备份…')))+
 group('高级',advanced('libraryAdvanced')+row('日志与诊断','检查图库完整性或查看应用日志。',action('检查图库…')+action('打开日志目录'),'data-advanced'))+
 group('恢复操作',
 row('图库偏好','清除默认导入位置，恢复图库行为偏好。照片、数据库、备份与回收站会保留。',caution('恢复图库偏好…'))+
 row('从备份恢复图库','应用将退出。下次启动时先校验备份，准备成功后再替换当前图库。','<button data-risk data-replace>选择备份…</button>'),'risk'),
 viewing:
 group('缩略图布局',
 row('默认缩略图大小','五档尺寸，范围 110–240 pt。',pick('最小|小|中|大|最大',2))+
 row('图片间距','调整缩略图之间的距离。',slider(2,4))+
 row('照片圆角','只改变图像圆角，点击区域保持不变。',slider(0,4)))+
 group('显示元素',
 row('显示文件名','在缩略图下显示文件名。',toggle('filename'))+
 row('显示类型角标','标注视频、音频、文档和网页。',toggle('badges',true))+
 row('图片也显示类型角标','在照片右上角显示图片标记。',toggle('images'),'data-images'))+
 group('高级',advanced('viewAdvanced')+row('缓存质量','较高质量会占用更多磁盘空间。',pick('标准|高'),'data-advanced'))+
 group('查看器',row('进入大图时隐藏侧栏','可随时从窗口左上角重新显示导航。',toggle('focus'))+
 row('幻灯片间隔','每张照片的停留时间。',pick('1 秒|3 秒|5 秒',1)))+
 group('恢复设置',row('查看设置','恢复缩略图、显示与缓存偏好。照片和图库数据会保留。',caution('恢复查看设置…')),'risk'),
 browser:
 group('Safari',row('Safari 扩展','状态未知。请在 Safari 设置的扩展页中确认是否启用。',action('安装指引…')))+
 group('Chromium',row('扩展文件夹','在浏览器的扩展管理页加载此文件夹。',action('显示文件夹')+action('复制路径'))+
 ['Google Chrome'].map(name=>row(name,'通信组件需要更新。加载扩展后，在浏览器中确认连接。',action('安装指引…'))).join(''))+
 group('帮助',row('使用与反馈','查看安装步骤或报告问题。',action('帮助文档')+action('反馈问题')))
};
function show(page){
 document.querySelectorAll('nav button').forEach(b=>b.setAttribute('aria-current',b.dataset.page===page));
 document.querySelectorAll('article').forEach(a=>a.hidden=a.id!==page);
 $('main').scrollTop=0;
}
for(const [page,[name,path]] of Object.entries(pages)){
 const b=document.createElement('button');
 b.dataset.page=page;
 b.innerHTML=`<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="${path}"/></svg>${name}`;
 b.onclick=()=>show(page);
 $('nav').append(b);
 $('main').insertAdjacentHTML('beforeend',`<article id="${page}"><h1>${name}</h1>${content[page]}</article>`);
}
document.querySelectorAll('.row').forEach((r,i)=>{
 const title=r.querySelector('h3'),desc=r.querySelector('p');
 title.id='name'+i;desc.id='desc'+i;
 r.querySelectorAll('input,select').forEach(c=>c.setAttribute('aria-labelledby',title.id));
 r.querySelectorAll('button,input,select').forEach(c=>c.setAttribute('aria-describedby',desc.id));
});
document.querySelectorAll('[type=range]').forEach(r=>r.oninput=()=>r.nextElementSibling.value=r.value+' pt');
$('#badges').onchange=()=> $('[data-images]').hidden=!$('#badges').checked;
for(const c of [$('#libraryAdvanced'),$('#viewAdvanced')])c.onchange=()=>{
 $('#libraryAdvanced').checked=$('#viewAdvanced').checked=c.checked;
 document.querySelectorAll('[data-advanced]').forEach(r=>r.hidden=!c.checked);
};
$('#libraryAdvanced').onchange();
const mode=$('#general section:nth-of-type(2) select');
mode.onchange=()=>{
 const list=mode.selectedIndex===1;
 document.querySelectorAll('#viewing section:first-of-type input,#viewing section:first-of-type select').forEach(c=>c.disabled=list);
 $('#viewing section:first-of-type h2').textContent=list?'缩略图布局 · 切换到网格后可调整':'缩略图布局';
};
const dark=document.body.classList.contains('dark');
document.querySelectorAll('.segments button').forEach((b,i)=>b.onclick=()=>{
 document.querySelectorAll('.segments button').forEach(c=>c.setAttribute('aria-pressed',b===c));
 document.body.classList.toggle('dark',i===0?dark:i===2);
});
let timer;
function notify(){
 $('#notice').textContent='仅供演示，未更改设置或文件';
 clearTimeout(timer);timer=setTimeout(()=>$('#notice').textContent='',1800);
}
document.querySelectorAll('[data-demo]').forEach(b=>b.onclick=notify);
const dialog=$('dialog');
document.querySelectorAll('[data-risk]').forEach(b=>b.onclick=()=>{
 dialog.classList.toggle('replace',b.hasAttribute('data-replace'));
 $('#warning').textContent=b.closest('.row').querySelector('h3').textContent+' · 操作预览';
 $('dialog p').textContent=b.closest('.row').querySelector('p').textContent+' 此样稿不会执行操作。';
 dialog.showModal();
});
$('#cancel').onclick=()=>dialog.close();
$('#confirm').onclick=()=>{dialog.close();notify()};
const page=params.get('page');
show(Object.hasOwn(pages,page)?page:page==='risk'?'library':'general');
if(page==='risk')$('main').scrollTop=$('main').scrollHeight;
