-- 16/12/2026 (#204, RN-358): antecedentes criminais (certidão da Polícia
-- Federal pelo fornecedor de verificação). A consulta na aprovação fica em
-- verificar-identidade; a renovação a cada 12 meses, em renovar-antecedentes.
-- Tudo desligado até o advogado responder (verif_antecedentes_ligado = 0).

insert into public.configuracoes (chave, valor, sobre) values
  ('verif_antecedentes_meses', 12, 'RN-358: renova a certidão a cada tantos meses'),
  ('verif_antecedentes_lote', 20, 'RN-358: renovações por dia (trava de custo)')
on conflict (chave) do nothing;

-- Quem precisa renovar: aprovado, com CPF, sem certidão "nada consta" nos
-- últimos 12 meses e sem caso de antecedentes esperando. Só a função chama.
create function public.antecedentes_a_renovar() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(x), '[]'::jsonb) from (
    select f.pessoa_id, pe.cpf, pe.nascimento::text as nascimento, pe.nome
      from public.profissionais f
      join public.pessoas pe on pe.id = f.pessoa_id
     where private.config('verif_antecedentes_ligado', 0) = 1
       and f.verificacao = 'aprovada'
       and pe.cpf is not null
       and not exists (
         select 1 from public.verificacoes v
          where v.pessoa_id = f.pessoa_id and v.tipo = 'antecedentes'
            and v.situacao = 'aprovado'
            and v.criada_em > now() - make_interval(
                  months => private.config('verif_antecedentes_meses', 12)))
     order by f.criado_em
     limit private.config('verif_antecedentes_lote', 20)) x
$$;
revoke execute on function public.antecedentes_a_renovar() from public, anon, authenticated;
grant execute on function public.antecedentes_a_renovar() to service_role;

-- Uma vez por dia (6h de Brasília = 9h UTC); com tudo desligado, nem chama.
create function private.renovar_antecedentes() returns void
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
begin
  if private.config('verif_antecedentes_ligado', 0) <> 1 then
    return;
  end if;
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/renovar-antecedentes',
    body := '{}'::jsonb,
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 60000);
end $$;
revoke execute on function private.renovar_antecedentes() from public;

select cron.schedule('tatu-renovar-antecedentes', '0 9 * * *',
                     $$select private.renovar_antecedentes()$$);
