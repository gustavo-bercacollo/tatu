-- 11/12/2026: o app lê os limites do chat (RN-247, RN-347) para bloquear
-- antes de enviar. O servidor continua sendo a reserva: recusa do mesmo jeito.

create or replace function public.configuracoes_publicas() returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(chave, valor), '{}'::jsonb)
  from public.configuracoes
  where chave in ('limite_mensagens_minuto', 'limite_arquivos_10min',
                  'limite_arquivos_chat')
$$;
grant execute on function public.configuracoes_publicas() to anon, authenticated;
