-- #112: o plano fixo fica para depois da 1ª versão (docs/roteiro.md). O app
-- esconde a entrada com a chave em 0 e mostra com 1. Planos que já existem
-- continuam funcionando. Pode ser aplicada antes ou depois do app novo.
begin;

insert into public.configuracoes (chave, valor, sobre) values
  ('parte_plano_fixo', 0,
   'RN-144: 1 mostra "Tornar fixa" no app; 0 esconde (planos que já existem continuam)')
on conflict (chave) do nothing;

create or replace function public.configuracoes_publicas() returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(chave, valor), '{}'::jsonb)
  from public.configuracoes
  where chave in ('limite_mensagens_minuto', 'limite_arquivos_10min',
                  'limite_arquivos_chat', 'raio_etapa_segundos',
                  'deslocamento_teto_centavos', 'parte_plano_fixo')
     or chave ~ '^raio_etapa_[0-9]+_km$'
$$;

commit;
