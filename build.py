# monta o site a partir do src/ e gera index.html, termos.html e privacidade.html aqui na raiz
# uso: python3 build.py (só precisa de python 3, nada pra instalar)
import json, os, re
R = os.path.dirname(os.path.abspath(__file__)); S = os.path.join(R, 'src')
rd = lambda *p: open(os.path.join(S, *p), encoding='utf-8').read()
d = json.loads(rd('p1.txt')); E = {}
for f in ['e1.txt', 'e2.txt']:
    for l in rd(f).splitlines():
        if l.strip():
            a = json.loads(l); E[a[0]] = dict(cr=a[1], ct=a[2], cp=a[3], ce=a[4], obj=a[5], em=a[6], bb=a[7])
E.update(json.loads(rd('e3.json'))); d['EMENTARIO'] = E
d['CODES'] = json.loads(rd('codes.json'))
dados = json.dumps(d, ensure_ascii=False, separators=(',', ':')).replace('</', '<\\/')
profs = json.dumps(json.loads(rd('profs.json')), ensure_ascii=False)
# outros cursos: cada um vira cursos/<chave>.js e o site só baixa o escolhido (o carregador decide qual)
import hashlib
lista = json.loads(rd('cursos', 'lista.json'))
os.makedirs(os.path.join(R, 'cursos'), exist_ok=True)
for c in lista:
    if c['key'] != 'ecomp':
        js = 'window.GU_CURSO=' + rd('cursos', c['key'] + '.json') + ';\n'
        c['v'] = hashlib.sha1(js.encode()).hexdigest()[:8]     # muda o endereço quando o arquivo muda, pra não pegar versão velha do cache
        open(os.path.join(R, 'cursos', c['key'] + '.js'), 'w', encoding='utf-8').write(js)
cursos = ('<script type="application/json" id="cursos-lista">%s</script>\n<script>%s</script>'
          % (json.dumps(lista, ensure_ascii=False, separators=(',', ':')), rd('cursos', 'carregador.js')))
cfg = json.loads(rd('config.json'))          # chave pública (publishable) do supabase, a secret nunca vai aqui
T, P = rd('legal', 'termos.html'), rd('legal', 'privacidade.html')
h = (rd('template.html').replace('__DATA__', dados).replace('__PROFS__', profs)
     .replace('__IDENT__', rd('identidade.js')).replace('__CURSOS__', cursos).replace('__TERMOS__', T).replace('__PRIV__', P)
     .replace('__SB_URL__', cfg['url']).replace('__SB_KEY__', cfg['key']))
# tira umas linhas que só servem pra pré-visualização e deixa o site puro
h = re.sub(r'<meta name="claude:search"[^>]*>', '', h)
h = h.replace('window.claude?.hot?.snapshot(()=>S);', '').replace('claude:export', 'x-export')
h = h.replace('window.claude?.hot?.ready?window.claude.hot.ready(start):start(window.claude?.hot?.data??{});', 'start({});')
open(os.path.join(R, 'index.html'), 'w', encoding='utf-8').write(h)
pg = '''<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>%s · gradesunivasf</title>
<style>body{font:15px/1.55 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;max-width:760px;margin:0 auto;padding:24px 18px 60px;color:#1c2230}
h1{font-size:24px}h2{font-size:17px;margin-top:26px}.ver{color:#667}table{border-collapse:collapse;width:100%%;font-size:13px}td,th{border:1px solid #ccd;padding:6px;vertical-align:top;text-align:left}
a{color:#1f5bd6}nav{font-size:13px;margin-bottom:10px}@media(prefers-color-scheme:dark){body{background:#12151c;color:#e6e8ee}td,th{border-color:#334}a{color:#7aa7ff}}</style></head>
<body><nav><a href="./">← voltar ao gradesunivasf</a></nav>%s</body></html>'''
open(os.path.join(R, 'termos.html'), 'w', encoding='utf-8').write(pg % ('Termos de Uso', T))
open(os.path.join(R, 'privacidade.html'), 'w', encoding='utf-8').write(pg % ('Política de Privacidade', P))
print('ok: index.html, termos.html, privacidade.html')
