-- 3) código de convite: troca SEU-CODIGO-AQUI pelo código (10 caracteres ou mais) e roda
-- depois NÃO salva essa consulta no supabase, e o código é só pros veteranos
insert into public.convite(id, hash)
values (1, extensions.crypt('SEU-CODIGO-AQUI', extensions.gen_salt('bf')))
on conflict (id) do update set hash = excluded.hash, trocado_em = now();
