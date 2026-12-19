-- 3) CÓDIGO DE CONVITE: troque SEU-CODIGO-AQUI pelo código (10+ caracteres) e rode.
-- Depois NÃO salve esta consulta no Supabase e não mande o código para ninguém além dos veteranos.
insert into public.convite(id, hash)
values (1, extensions.crypt('SEU-CODIGO-AQUI', extensions.gen_salt('bf')))
on conflict (id) do update set hash = excluded.hash, trocado_em = now();
