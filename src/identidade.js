/* cara de cada curso: cor e ícone. roda antes de tudo pra tela de abertura já sair com o curso certo.
   o ícone fica em cima das duas ondas do rio, que continuam sendo a marca do site em todos os cursos */
var GU_ID={
 computacao:{c:'#1769b0',e:'#5aa2e6',i:'<rect x="7" y="7" width="10" height="10" rx="2"/><path d="M10 7V3.5M14 7V3.5M10 20.5V17M14 20.5V17M7 10H3.5M7 14H3.5M20.50 10H17M20.50 14H17"/>'},
 civil:{c:'#b04a17',e:'#f0935f',i:'<path d="M2.50 16.50h19M7 19.50v-14M17 19.50v-14M7 6.50c2.50 6.50 7.50 6.50 10 0M7 6.50C6.20 9.30 4.70 11.50 2.50 12.80M17 6.50c.8 2.80 2.30 5 4.50 6.30M12 11.50v5"/>'},
 eletrica:{c:'#946200',e:'#e9b94a',i:'<path d="M13.50 3 5.50 13.50h6L10.50 21l8-10.50h-6z"/>'},
 mecanica:{c:'#4d5b6e',e:'#a9b8cb',i:'<circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="2"/><path d="M12 6V3M12 21v-3M6 12H3M21 12h-3M7.75 7.75 5.64 5.64M18.36 18.36l-2.11-2.11M7.75 16.25l-2.11 2.11M18.36 5.64l-2.11 2.11"/>'},
 producao:{c:'#7440b8',e:'#b795ec',i:'<path d="M3.50 20.50V10.50l5 3.50v-3.50l5 3.50V4h4l1.50 16.50zM2.50 20.50h19M8 17.50h1.50M13 17.50h1.50"/>'},
 agricola:{c:'#2b7a48',e:'#74c793',i:'<path d="M12 21v-9.50M12 12.50C12 8 9 5.50 4 5.50c0 4.80 3 7 8 7zM12 15.50c0-3.60 2.60-6 8-6 0 4-2.80 6-8 6z"/>'}};
var GU_G={ecomp:'computacao',ecomp3:'computacao',civil:'civil',eletrica:'eletrica',mecanica:'mecanica',producao:'producao',producao24:'producao',agricola:'agricola'};
/* selo: quadradinho na cor do curso, com o ícone e as ondas embaixo */
function GU_SELO(g,cls){var d=GU_ID[g]||GU_ID.computacao;
 return '<span class="selo '+(cls||'')+'" style="--c:'+d.c+'" aria-hidden="true"><svg class="on" viewBox="0 0 40 12" preserveAspectRatio="none"><path d="M0 6c6.70-5 13.30-5 20 0s13.30 5 20 0v6H0z"/><path d="M0 9c6.70-4 13.30-4 20 0s13.30 4 20 0v3H0z"/></svg><svg class="ic" viewBox="0 0 24 24">'+d.i+'</svg></span>'}
/* favicon com o selo, assim dá pra saber o curso até pela aba do navegador */
function GU_FAV(g){var d=GU_ID[g]||GU_ID.computacao;
 return 'data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><rect width="32" height="32" rx="8" fill="'+d.c+'"/><g transform="translate(4 4)" fill="none" stroke="#fff" stroke-width="2.20" stroke-linecap="round" stroke-linejoin="round">'+d.i+'</g></svg>')}
function GU_PINTA(key){var g=GU_G[key]||'computacao',d=GU_ID[g],r=document.documentElement;r.style.setProperty('--cur',d.c);r.style.setProperty('--cure',d.e);r.dataset.grupo=g;
 var f=document.querySelector('link[rel=icon]');if(f)f.href=GU_FAV(g);
 var s=document.getElementById('spSelo');if(s&&s.dataset.g!==g){s.dataset.g=g;s.innerHTML=GU_SELO(g,'g')}
 var c=document.getElementById('cSelo');if(c)c.innerHTML=GU_SELO(g)}
try{var gk=(new URLSearchParams(location.search)).get('curso')||localStorage.getItem('gu-curso');if(!gk&&localStorage.getItem('ecomp-univasf-v1'))gk='ecomp';if(GU_G[gk])GU_PINTA(gk)}catch(e){}
