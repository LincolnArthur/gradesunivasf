# Botão "Montar minha grade" (para o Cursos UNIVASF)

Leva as disciplinas que o aluno marcou no Cursos UNIVASF para o gradesunivasf, que já abre com tudo marcado.

- O JSON vai **do jeito que está salvo**: não precisa converter nada. O gradesunivasf entende listas de siglas
  (`CDI-I`), códigos do SIGAA (`MATM0120`), nomes de disciplinas, objetos `{"CDI-I": true}` e listas de objetos
  com campo de situação (`done`, `concluida`, `status: "aprovado"`…). Se o JSON vier dentro de uma string, também funciona.
- Vai depois do `#` no endereço, então **não passa por servidor nenhum**: tudo é lido no navegador do aluno.
- Antes de marcar, o gradesunivasf mostra a lista encontrada e pede confirmação.
- No gradesunivasf, a pílula **Cursadas ↗** abre o Cursos UNIVASF; o aluno marca o que cursou e volta pelo botão.

Só é preciso trocar `CHAVE` pelo nome da chave do `localStorage` onde o Cursos UNIVASF guarda as cursadas.

## React (create-react-app)

```jsx
// src/components/BotaoMontarGrade.jsx
const CHAVE = 'CHAVE'; // ← nome da chave no localStorage
const DESTINO = 'https://lincolnarthur.github.io/gradesunivasf/';

function linkMontarGrade() {
  const salvo = localStorage.getItem(CHAVE) || '[]';
  const b64 = btoa(unescape(encodeURIComponent(salvo)))
    .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  return `${DESTINO}#importar=${b64}`;
}

export default function BotaoMontarGrade() {
  return (
    <button
      type="button"
      onClick={() => { window.location.href = linkMontarGrade(); }}
    >
      Montar minha grade
    </button>
  );
}
```

Depois é só usar `<BotaoMontarGrade />` onde quiserem (por exemplo, perto da lista de disciplinas).

## JavaScript puro (para testar no console do navegador)

```js
(() => {
  const CHAVE = 'CHAVE';
  const salvo = localStorage.getItem(CHAVE) || '[]';
  const b64 = btoa(unescape(encodeURIComponent(salvo))).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');
  location.href = 'https://lincolnarthur.github.io/gradesunivasf/#importar=' + b64;
})();
```

## Alternativa simples

Se preferirem mandar só as siglas ou os códigos: `https://lincolnarthur.github.io/gradesunivasf/?cursadas=CDI-I,GA,MATM0120`
