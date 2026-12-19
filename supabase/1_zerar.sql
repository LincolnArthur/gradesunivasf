-- 1) zerar: apaga TODAS as tabelas e funções das avaliações (e as avaliações junto)
-- roda esse e logo depois o 2_schema.sql
drop table if exists public.avaliacoes, public.liberados, public.tentativas, public.tentativas_log, public.dificuldade_fixa,
  public.convite, public.retirados, public.professores cascade;
drop function if exists public.resumo(), public.apagar_minha_conta(),
  public.hook_so_discente(jsonb), public.retirado(text), public.eh_discente(),
  public.esta_liberado(), public.liberar(text), public.toca_atualizado() cascade;
