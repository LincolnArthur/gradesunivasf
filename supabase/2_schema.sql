-- gradesunivasf · banco das avaliações de professores
-- Cole TUDO no Supabase → SQL Editor → New query → Run. Pode rodar de novo sem estragar nada.
--
-- Princípios (ver Política de Privacidade):
--  • só contas @discente.univasf.edu.br avaliam;
--  • ninguém lê a tabela de votos de outra pessoa: o site só recebe médias;
--  • média só aparece com 5 avaliações ou mais;
--  • só estrelas (1 a 5) e etiquetas de uma lista fixa: nenhum texto livre;
--  • professor que pedir é retirado (tabela "retirados").

-- ---------- professores que podem ser avaliados ----------
create table if not exists public.professores (
  nome text primary key check (char_length(nome) between 3 and 120)
);
alter table public.professores enable row level security;
drop policy if exists "professores: leitura pública" on public.professores;
create policy "professores: leitura pública" on public.professores for select using (true);

-- ---------- professores que pediram para sair ----------
create table if not exists public.retirados (
  nome text primary key,
  pedido_em timestamptz not null default now()
);
alter table public.retirados enable row level security;
-- sem políticas: só o responsável, pelo painel do Supabase, mexe aqui.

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
  aceite text not null,                      -- versão dos Termos aceita no voto
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  primary key (prof, votante)
);
alter table public.avaliacoes enable row level security;

-- consulta "retirados" por cima do RLS (o usuário comum não enxerga essa tabela)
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
-- O banco guarda só o hash (bcrypt) do código; o código em si nunca fica no site nem no GitHub.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.convite (
  id int primary key default 1 check (id = 1),
  hash text not null,
  trocado_em timestamptz not null default now()
);
alter table public.convite enable row level security;      -- sem políticas: ninguém lê pela API

create table if not exists public.liberados (               -- contas que já digitaram o código certo
  votante uuid primary key references auth.users(id) on delete cascade,
  liberado_em timestamptz not null default now()
);
alter table public.liberados enable row level security;

create table if not exists public.tentativas (              -- trava contra chute: 5 erros por hora
  votante uuid primary key references auth.users(id) on delete cascade,
  erros int not null default 0,
  ultima timestamptz not null default now()
);
alter table public.tentativas enable row level security;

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
  if found and t.erros >= 5 and t.ultima > now() - interval '1 hour' then return 'espera'; end if;
  select c.hash into h from public.convite c where c.id = 1;
  if h is not null and crypt(coalesce(codigo,''), h) = h then
    insert into public.liberados(votante) values (auth.uid()) on conflict do nothing;
    delete from public.tentativas where votante = auth.uid();
    return 'ok';
  end if;
  insert into public.tentativas as x (votante, erros, ultima) values (auth.uid(), 1, now())
    on conflict (votante) do update
    set erros = case when x.ultima < now() - interval '1 hour' then 1 else x.erros + 1 end, ultima = now();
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

-- ---------- o que o público vê: só agregados, só com 5+ avaliações ----------
create or replace function public.resumo()
returns table (prof text, n int, media numeric, tags jsonb)
language sql stable security definer set search_path = public as $$
  select a.prof,
         count(*)::int,
         round(avg(a.estrelas)::numeric, 2),
         coalesce((select jsonb_object_agg(t.tag, t.c)
                     from (select x.tag, count(*) c
                             from public.avaliacoes a2, unnest(a2.tags) as x(tag)
                            where a2.prof = a.prof
                            group by x.tag having count(*) >= 2) t), '{}'::jsonb)
    from public.avaliacoes a
   where not exists (select 1 from public.retirados r where r.nome = a.prof)
   group by a.prof
  having count(*) >= 5
$$;
revoke all on function public.resumo() from public;
grant execute on function public.resumo() to anon, authenticated;

-- ---------- "Apagar minha conta": apaga a conta e, junto, todas as avaliações ----------
create or replace function public.apagar_minha_conta() returns void
language sql security definer set search_path = public, auth as $$
  delete from auth.users where id = auth.uid()
$$;
revoke all on function public.apagar_minha_conta() from public, anon;
grant execute on function public.apagar_minha_conta() to authenticated;

-- ---------- (opcional, recomendado) bloquear cadastro de e-mails que não sejam @discente ----------
-- Depois de rodar este arquivo: Authentication → Hooks → "Before User Created" → Postgres → hook_so_discente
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

-- Para incluir um professor novo depois:
--   insert into public.professores(nome) values ('Nome Completo');
-- Para atender um pedido de retirada:
--   insert into public.retirados(nome) values ('Nome Completo');
-- Para tirar a liberação de uma conta específica:
--   delete from public.liberados where votante = (select id from auth.users where email = 'fulano@discente.univasf.edu.br');
