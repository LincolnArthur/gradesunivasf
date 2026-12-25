/* escolhe o curso antes do site montar e, se não for computação (PPC IV, que já vem no index.html), puxa cursos/<chave>.js.
   ordem: 1) link de importar do Cursos UNIVASF (#importar=..., traz o curso dentro)
          2) ?curso=N no endereço (o botão "Montar minha grade" de lá sempre manda), N é o id do curso lá ou a chave daqui
          3) página de curso do Cursos UNIVASF de onde a pessoa veio (o navegador nem sempre conta, por isso o ?curso)
          4) o curso salvo neste aparelho
   entrada nova na aba sem link nenhum mostra a escolha de curso (uma vez por aba) */
(function(){
 var L=JSON.parse(document.getElementById('cursos-lista').textContent),ok={},cu={},k='ecomp';
 L.forEach(function(c){ok[c.key]=c;cu[c.cu]=c.key});
 try{var s=localStorage.getItem('gu-curso');if(s&&ok[s])k=s}catch(e){}
 var ent=null;try{if(!sessionStorage.getItem('gu-entrou')){ent='nova';sessionStorage.setItem('gu-entrou','1')}}catch(e){}
 function liga(c){if(c&&ok[c]){k=c;ent='link';try{localStorage.setItem('gu-curso',k)}catch(e){}}}
 var q=null;try{q=new URLSearchParams(location.search).get('curso')}catch(e){}
 if(q!=null){liga(ok[q]?q:cu[+q]);try{var u=new URL(location.href);u.searchParams.delete('curso');history.replaceState(null,'',u.pathname+u.search+u.hash)}catch(e){}}
 else if(ent){var r='';try{r=document.referrer||''}catch(e){}
  var rc=r.match(/(univasf-courses|courses-univasf)[^?#]*\/course\/(\d+)/i);if(rc)liga(cu[+rc[2]])}
 var m=location.hash.match(/^#importar=([A-Za-z0-9_-]+)/);
 if(m)try{var b=m[1].replace(/-/g,'+').replace(/_/g,'/');var o=JSON.parse(decodeURIComponent(escape(atob(b+'==='.slice((b.length+3)%4)))));
  if(o&&o.curso!=null&&cu[+o.curso])liga(cu[+o.curso])}catch(e){}
 window.GU_CK=k;window.GU_ENTRADA=ent;
 if(k!=='ecomp')document.write('<script src="cursos/'+k+'.js?v='+ok[k].v+'"><\/script>');
})();
