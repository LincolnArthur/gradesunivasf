-- banco das avaliações de professores do gradesunivasf
-- cola tudo no supabase (SQL Editor > New query > Run). pode rodar de novo que não estraga nada
--
-- regras (tão na política de privacidade também):
--  - só conta @discente.univasf.edu.br avalia
--  - ninguém lê o voto de ninguém, o site só recebe as médias
--  - ninguém vê estrela nem etiqueta: o site só mostra um nível de dificuldade, com 5 avaliações ou mais
--  - só estrela (1 a 5) e etiqueta de uma lista fixa, sem texto livre
--  - professor que pedir sai (tabela retirados)
--  - só vota quem colocou o código de convite (tabela liberados)

-- ---------- professores que dá pra avaliar ----------
create table if not exists public.professores (
  nome text primary key check (char_length(nome) between 3 and 120)
);
alter table public.professores enable row level security;
drop policy if exists "professores: leitura pública" on public.professores;
create policy "professores: leitura pública" on public.professores for select using (true);

-- ---------- professores que pediram pra sair ----------
create table if not exists public.retirados (
  nome text primary key,
  pedido_em timestamptz not null default now()
);
alter table public.retirados enable row level security;
-- sem policy: só eu mexo aqui, pelo painel do supabase

-- ---------- avaliações ----------
create table if not exists public.avaliacoes (
  prof text not null references public.professores(nome) on update cascade on delete cascade,
  votante uuid not null default auth.uid() references auth.users(id) on delete cascade,
  estrelas smallint not null check (estrelas between 1 and 5),
  tags text[] not null default '{}' check (
    cardinality(tags) <= 5 and tags <@ array[
      'didatica','pontual','quadro','duvidas','material','justa',
      'listas','prova_longa','chamada','exigente','trabalhos','ritmo',
      'confusa','atrasa','prova_fora','correcao','canceladas','sem_retorno'
    ]::text[]),
  aceite text not null,                      -- versão dos termos que a pessoa aceitou
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  primary key (prof, votante)
);
alter table public.avaliacoes enable row level security;

-- olha a tabela retirados passando por cima do RLS (o usuário normal não enxerga ela)
create or replace function public.retirado(p text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.retirados r where r.nome = p)
$$;
grant execute on function public.retirado(text) to authenticated;

create or replace function public.eh_discente() returns boolean
language sql stable as $$
  select coalesce(auth.jwt()->>'email','') ilike '%@discente.univasf.edu.br'
$$;

-- ---------- código de convite: só vota quem recebeu o código de um veterano ----------
-- o banco guarda só o hash (bcrypt), o código mesmo nunca vai pro site nem pro github
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.convite (
  id int primary key default 1 check (id = 1),
  hash text not null,
  trocado_em timestamptz not null default now()
);
alter table public.convite enable row level security;      -- sem policy, ninguém lê pela api

create table if not exists public.liberados (               -- contas que já colocaram o código certo
  votante uuid primary key references auth.users(id) on delete cascade,
  liberado_em timestamptz not null default now()
);
alter table public.liberados enable row level security;

create table if not exists public.tentativas (              -- trava contra chute (5 erros por hora)
  votante uuid primary key references auth.users(id) on delete cascade,
  erros int not null default 0,
  ultima timestamptz not null default now()
);
alter table public.tentativas enable row level security;
alter table public.tentativas add column if not exists total int not null default 0;   -- erros somados, nunca zera sozinho

-- log de erros de todo mundo, pra pegar chute espalhado em várias contas
create table if not exists public.tentativas_log (em timestamptz not null default now());
alter table public.tentativas_log enable row level security;

create or replace function public.esta_liberado() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.liberados where votante = auth.uid())
$$;
revoke all on function public.esta_liberado() from public, anon;
grant execute on function public.esta_liberado() to authenticated;

create or replace function public.liberar(codigo text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare h text; t public.tentativas%rowtype;
begin
  if auth.uid() is null or not public.eh_discente() then return 'conta'; end if;
  if public.esta_liberado() then return 'ok'; end if;
  select * into t from public.tentativas where votante = auth.uid();
  -- 15 erros no total: conta travada até eu liberar na mão (delete from public.tentativas where ...)
  if found and t.total >= 15 then return 'bloqueado'; end if;
  -- 5 erros seguidos: espera 1 hora
  if found and t.erros >= 5 and t.ultima > now() - interval '1 hour' then return 'espera'; end if;
  -- muita gente errando ao mesmo tempo (mais de 30 erros em 10 min): fecha pra todo mundo por um tempo
  if (select count(*) from public.tentativas_log where em > now() - interval '10 minutes') >= 30 then return 'espera'; end if;
  select c.hash into h from public.convite c where c.id = 1;
  if h is not null and crypt(coalesce(codigo,''), h) = h then
    insert into public.liberados(votante) values (auth.uid()) on conflict do nothing;
    delete from public.tentativas where votante = auth.uid();
    return 'ok';
  end if;
  insert into public.tentativas as x (votante, erros, total, ultima) values (auth.uid(), 1, 1, now())
    on conflict (votante) do update
    set erros = case when x.ultima < now() - interval '1 hour' then 1 else x.erros + 1 end,
        total = x.total + 1, ultima = now();
  insert into public.tentativas_log default values;
  delete from public.tentativas_log where em < now() - interval '1 day';
  return 'errado';
end $$;
revoke all on function public.liberar(text) from public, anon;
grant execute on function public.liberar(text) to authenticated;

drop policy if exists "avaliacoes: ver a própria" on public.avaliacoes;
create policy "avaliacoes: ver a própria" on public.avaliacoes
  for select to authenticated using (votante = auth.uid());

drop policy if exists "avaliacoes: criar a própria" on public.avaliacoes;
create policy "avaliacoes: criar a própria" on public.avaliacoes
  for insert to authenticated with check (
    votante = auth.uid() and public.eh_discente() and public.esta_liberado()
    and not public.retirado(prof));

drop policy if exists "avaliacoes: mudar a própria" on public.avaliacoes;
create policy "avaliacoes: mudar a própria" on public.avaliacoes
  for update to authenticated using (votante = auth.uid())
  with check (votante = auth.uid() and public.eh_discente() and public.esta_liberado()
    and not public.retirado(prof));

drop policy if exists "avaliacoes: apagar a própria" on public.avaliacoes;
create policy "avaliacoes: apagar a própria" on public.avaliacoes
  for delete to authenticated using (votante = auth.uid());

create or replace function public.toca_atualizado() returns trigger
language plpgsql as $$ begin new.atualizado_em := now(); return new; end $$;
drop trigger if exists avaliacoes_atualizado on public.avaliacoes;
create trigger avaliacoes_atualizado before update on public.avaliacoes
  for each row execute function public.toca_atualizado();

-- ---------- o que todo mundo vê: só o nível de dificuldade, e só com 5 avaliações ou mais ----------
-- estrela e etiqueta nunca saem do banco. cada voto vira um número de dificuldade:
--   (5 - estrelas) * 0.75   (5 estrelas = 0, 3 = 1.5, 1 = 3)
--   + 0.5 por etiqueta que pesa (exigente, prova longa, prova fora da aula, ritmo rápido, muitas listas,
--     muitos trabalhos, explicação confusa, não responde dúvida, cobra presença)
--   - 0.35 por etiqueta que alivia (explica bem, avaliação justa, tira dúvidas, bom material)
-- a média disso vira o nível: 0 = Easy d+ (< 0.5), 1 = Easy (< 1.2), 2 = Médio (< 2), 3 = Hard (< 2.8), 4 = Extra Hard
-- níveis iniciais combinados entre os veteranos. aparecem até o professor ter 5 avaliações,
-- depois quem manda é o cálculo. com travada = true o nível fica fixo mesmo com avaliação
create table if not exists public.dificuldade_fixa (
  nome text primary key references public.professores(nome) on update cascade on delete cascade,
  nivel smallint not null check (nivel between 0 and 4),   -- 0 Easy d+, 1 Easy, 2 Médio, 3 Hard, 4 Extra Hard
  travada boolean not null default false,
  definida_em timestamptz not null default now()
);
alter table public.dificuldade_fixa enable row level security;   -- sem policy, só pelo painel

drop function if exists public.resumo();
create or replace function public.resumo()
returns table (prof text, nivel smallint)
language sql stable security definer set search_path = public as $$
  with v as (
    select a.prof,
           (5 - a.estrelas) * 0.75
           + 0.5  * cardinality(array(select unnest(a.tags) intersect select unnest(array[
               'exigente','prova_longa','prova_fora','ritmo','listas','trabalhos','confusa','sem_retorno','chamada'])))
           - 0.35 * cardinality(array(select unnest(a.tags) intersect select unnest(array[
               'didatica','justa','duvidas','material']))) as d
      from public.avaliacoes a
     where not public.retirado(a.prof)
  )
  , calc as (
    select prof,
           (case when avg(d) < 0.5 then 0 when avg(d) < 1.2 then 1 when avg(d) < 2.0 then 2
                 when avg(d) < 2.8 then 3 else 4 end)::smallint as nivel
      from v
     group by prof
    having count(*) >= 5
  )
  select c.prof, c.nivel from calc c
   where not exists (select 1 from public.dificuldade_fixa f where f.nome = c.prof and f.travada)
  union all
  select f.nome, f.nivel from public.dificuldade_fixa f
   where not public.retirado(f.nome)
     and (f.travada or not exists (select 1 from calc c where c.prof = f.nome))
$$;
revoke all on function public.resumo() from public;
grant execute on function public.resumo() to anon, authenticated;

-- ---------- apagar minha conta: apaga a conta e todas as avaliações junto ----------
create or replace function public.apagar_minha_conta() returns void
language sql security definer set search_path = public, auth as $$
  delete from auth.users where id = auth.uid()
$$;
revoke all on function public.apagar_minha_conta() from public, anon;
grant execute on function public.apagar_minha_conta() to authenticated;

-- ---------- bloquear cadastro de quem não é @discente (opcional, mas melhor ter) ----------
-- depois de rodar: Authentication > Hooks > Before User Created > Postgres > hook_so_discente
create or replace function public.hook_so_discente(event jsonb) returns jsonb
language plpgsql as $$
begin
  if coalesce(event->'user'->>'email','') not ilike '%@discente.univasf.edu.br' then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 403, 'message', 'Use seu e-mail @discente.univasf.edu.br'));
  end if;
  return '{}'::jsonb;
end $$;
grant execute on function public.hook_so_discente(jsonb) to supabase_auth_admin;
revoke execute on function public.hook_so_discente(jsonb) from authenticated, anon, public;

-- ---------- lista de professores ----------
insert into public.professores(nome) values
  ('Acácio Figueiredo Neto'),
  ('Adeon Cecilio Pinto'),
  ('Adriana Moreno Costa Silva'),
  ('Alan Francisco Carvalho Pereira'),
  ('Alex Vieira Alves'),
  ('Alexandre Ramalho Silva'),
  ('Aline Flávia Nunes Remigio'),
  ('Alison Marcelo Van Der Laan Melo'),
  ('Ana Cristina Gonçalves Castro Silva'),
  ('Ana Emilia de Melo Queiroz'),
  ('Ana Julia Fernandes de Oliveira Barros'),
  ('Anderson Henrique Barbosa'),
  ('Andréa de Vasconcelos Ferraz'),
  ('Angelo Antonio Macedo Leite'),
  ('Anibal Livramento da Silva Netto'),
  ('Antonio Pereira Filho'),
  ('Antonio Pires Crisostomo'),
  ('Antonio de Almeida Fernandes'),
  ('Beto Rober Bautista Saavedra'),
  ('Brauliro Gonçalves Leal'),
  ('Camila Coelho Guimarães'),
  ('Carmem Sueze Silva Miranda'),
  ('Clóvis Manoel Carvalho Ramos'),
  ('Clóvis Manoel de Carvalho'),
  ('Daniel dos Santos Costa'),
  ('Dennis Marinho Oliveira Ramalho de Souza'),
  ('Edgardo Guillermo Camacho Palomino'),
  ('Edmar José do Nascimento'),
  ('Edna Santiago Benta'),
  ('Edson Leite Araujo'),
  ('Edson Tetsuo Kogachi'),
  ('Eduard Montgomery Meira Costa'),
  ('Erlon Rabelo Cordeiro'),
  ('Eubis Pereira Machado'),
  ('Fabiana Gomes dos Passos'),
  ('Fabio Henrique de Carvalho'),
  ('Fabio Jose de Matos Barbosa'),
  ('Felipe Wergete Cruz'),
  ('Fernanda Santos Carvalho dos Anjos'),
  ('Fernanda Santos Carvalho dos AnjosFernanda'),
  ('Francisco Alves Pinheiro'),
  ('Geida Maria Cavalcanti de Sousa'),
  ('Gerson Marques dos Santos'),
  ('Gunther Josuá Costa'),
  ('Helinando Pequeno de Oliveira'),
  ('Henrique T Idogava'),
  ('Henrique T. Idogava'),
  ('Isnaldo Jose de Souza Coelho'),
  ('Jaderson de Araujo Barros Barbosa'),
  ('Jadsonlee da Silva Sá'),
  ('Jairson Barbosa Rodrigues'),
  ('Joao Alves Silva Junior'),
  ('Joaquim Junior Isidio de Lima'),
  ('Jorge Luis Cavalcanti Ramos'),
  ('Jose Bismark de Medeiros'),
  ('Jose Getulio Gomes de Sousa'),
  ('Jose Luiz Moreira de Carvalho'),
  ('José Américo de Sousa Moura'),
  ('José Pereira Alencar Junior'),
  ('José de Castro'),
  ('João Barbosa de Souza Neto'),
  ('João Carlos Sedraz Silva'),
  ('João Gabriel Gomes de Sales'),
  ('João Paulo da Silva Fernandes'),
  ('João Paulo da Silva Fernandes - CPSI'),
  ('João Pedro da Silva Neto'),
  ('Judas Tadeu Gomes de Sousa'),
  ('Juracy Emanuel Magalhães da Franca'),
  ('Lino Marcos da Silva'),
  ('Lucimar Pacheco Gomes da Rocha'),
  ('Luiz Antônio Costa de Santana'),
  ('Luiz Mariano Pereira'),
  ('Manoel de Oliveira Santos Sobrinho'),
  ('Marcelo Santos Linder'),
  ('Marcio Pazetti'),
  ('Marconi Oliveira de Almeida'),
  ('Marcus Vinicius Midena Ramos'),
  ('Mariele Regina Pinheiro Gonçalves'),
  ('Mario Godoy Neto'),
  ('Max Santana Rolemberg Farias'),
  ('Militão Vieira Figueredo'),
  ('Miriam Cleide Cavalcante de Amorim'),
  ('Márcia Rejane Oliveira Barros Cavalho Macedo'),
  ('Nailde de Amorim Coelho'),
  ('Naítalo do Carmo Lima'),
  ('Nelson Cardenas Olivier'),
  ('Nikifor Rakov Gomez'),
  ('Patrícia dos Santos Nascimento'),
  ('Paulo César Rodrigues de Lima Júnior'),
  ('Paulo Gustavo Serafim de Carvalho'),
  ('Paulo José Pereira'),
  ('Pedro Macario de Moura'),
  ('Pedro Robinson Fernandes de Medeiros'),
  ('Petrucio Antunes Martins'),
  ('Rafael Amorim Viana de Moura'),
  ('Rafael Moura Duarte'),
  ('Raliny Mota de Souza Farias'),
  ('Raphael Bruno do Nascimento Bezerra'),
  ('Raquel Aline Pessoa Oliveira'),
  ('Rene Geraldo Cordeiro Silva Júnior'),
  ('Rennan Kertlly de Medeiros'),
  ('Ricardo Argenton Ramos'),
  ('Ricardo Menezes Prates'),
  ('Roberto Tenorio Figueiredo'),
  ('Rodrigo Pereira Ramos'),
  ('Rosalvo Ferreira de Oliveira Neto'),
  ('Sayonara M. M. Pinheiro'),
  ('Sergio Floquet Sales'),
  ('Sergio Marcelino da Motta Lopes'),
  ('Silvia Patricia de Oliveira Sousa Coelho'),
  ('Sylvia Paes Farias de Omena'),
  ('Sérgio Luis de Oliveira'),
  ('Targieli dos Santos Soares'),
  ('Thais Pereira de Azevedo'),
  ('Thiago Magalhães Amaral'),
  ('Tuanny da Silva Maciel'),
  ('Verônica da Nova Quadros Côrtes'),
  ('Vivianni Marques Leite dos Santos'),
  ('Wagner Carvalho Santiago'),
  ('Wagner de Assis Cangussu Passos'),
  ('Ysmailyn Siqueira Costa'),
  ('Ziel Ferreira Lopes')
on conflict do nothing;

-- pra colocar professor novo:
--   insert into public.professores(nome) values ('Nome Completo');
-- pra tirar um professor que pediu:
--   insert into public.retirados(nome) values ('Nome Completo');
-- pra destravar uma conta que errou o código demais:
--   delete from public.tentativas where votante = (select id from auth.users where email = 'fulano@discente.univasf.edu.br');
-- pra tirar a liberação de uma conta:
--   delete from public.liberados where votante = (select id from auth.users where email = 'fulano@discente.univasf.edu.br');

-- ---------- níveis iniciais (combinados entre os veteranos) ----------
insert into public.dificuldade_fixa(nome, nivel) values
  ('Fabio Henrique de Carvalho', 4),
  ('Beto Rober Bautista Saavedra', 3),
  ('Jorge Luis Cavalcanti Ramos', 1),
  ('Angelo Antonio Macedo Leite', 0),
  ('Rafael Moura Duarte', 4),
  ('Wagner de Assis Cangussu Passos', 3),
  ('Mario Godoy Neto', 3),
  ('Edson Leite Araujo', 2),
  ('Ysmailyn Siqueira Costa', 2)
on conflict (nome) do update set nivel = excluded.nivel, definida_em = now();
-- pra travar um nível: update public.dificuldade_fixa set travada = true where nome = 'Nome Completo';
