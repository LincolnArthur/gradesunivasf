# Botão "Montar minha grade" no Cursos UNIVASF

Leva as disciplinas marcadas no [Cursos UNIVASF](https://univasf-courses.netlify.app/course/9)
([código](https://github.com/Daniel-Alencar/courses-univasf)) para o gradesunivasf.

## Como funciona

1. No gradesunivasf, a aba **Cursadas** só mostra o que o aluno já cursou. O botão
   **"Marcar cursadas no Cursos UNIVASF"** leva para lá.
2. No Cursos UNIVASF o aluno marca as disciplinas, como sempre. Lá elas ficam salvas em
   `localStorage["succeed:9"]`: uma tabela `[período][posição]` de `true`/`false`, na ordem de
   `src/data/json/computacao-novo-PPC.json`.
3. O botão **"Montar minha grade"** (só no curso 9, abaixo da barra de progresso) abre
   `https://lincolnarthur.github.io/gradesunivasf/#importar=<base64url de {"origem":"courses-univasf","curso":9,"succeed":[...]}>`.
4. O gradesunivasf traduz a tabela para as siglas do PPC (`MAPA_CU9` em `src/template.html`),
   mostra a lista e pede confirmação antes de marcar.

Os dados vão depois do `#`: **não passam por servidor nenhum**, só pelo navegador do aluno.

## A mudança no Cursos UNIVASF

Está em [`cursos-univasf-botao.patch`](cursos-univasf-botao.patch): cria `src/components/MontarGrade/index.jsx`
e acrescenta `<MontarGrade id={id} />` em `src/pages/Course/index.jsx`. Testado com `yarn build`.

Para aplicar no repositório deles:

```bash
git checkout -b botao-montar-grade
git am < cursos-univasf-botao.patch
```

Se a ordem das disciplinas em `computacao-novo-PPC.json` mudar, é preciso atualizar `MAPA_CU9` aqui.

## Alternativa simples

Também aceita siglas ou códigos do SIGAA pelo endereço:
`https://lincolnarthur.github.io/gradesunivasf/?cursadas=CDI-I,GA,MATM0120`
