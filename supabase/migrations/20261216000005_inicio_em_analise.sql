-- 16/12/2026 (issue #217): o Início do profissional mostra a situação do
-- cadastro (em análise, falta um passo) com a hora do envio e o prazo da
-- análise (RN-357: até 1 dia útil), vindos do servidor.

-- Desde quando o cadastro está na situação atual (o prazo conta daí).
alter table public.profissionais
  add column verificacao_desde timestamptz not null default now();
update public.profissionais set verificacao_desde = criado_em;

create function private.marcar_verificacao_desde() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.verificacao is distinct from old.verificacao then
    new.verificacao_desde := now();
  end if;
  return new;
end $$;
revoke execute on function private.marcar_verificacao_desde() from public;

create trigger marcar_verificacao_desde
  before update of verificacao on public.profissionais
  for each row execute function private.marcar_verificacao_desde();

-- +1 dia útil (pula sábado e domingo; feriados ainda não). O prazo
-- de verdade fica aqui, num lugar só.
create function private.mais_um_dia_util(t timestamptz) returns timestamptz
language sql stable set search_path = '' as $$
  select t + case extract(isodow from t at time zone 'America/Sao_Paulo')
               when 5 then interval '3 days'
               when 6 then interval '2 days'
               else interval '1 day' end
$$;
revoke execute on function private.mais_um_dia_util(timestamptz) from public;

create or replace function public.meu_cadastro_profissional() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'verificacao', f.verificacao,
    'pix_tipo', f.pix_tipo,
    'chave_pix', f.chave_pix,
    'sobre', f.sobre,
    'online', f.online,
    'raio_km', f.raio_km,
    'nascimento', (select pe.nascimento from public.pessoas pe
                   where pe.id = f.pessoa_id),
    -- #217: quando o cadastro foi enviado e até quando a análise vai
    -- (entrada do caso + 1 dia útil, RN-357). O app nunca calcula.
    'enviado_em', coalesce(
      (select min(v.criada_em) from public.verificacoes v
        where v.pessoa_id = f.pessoa_id and v.tipo = 'cpf_selfie'),
      f.verificacao_desde),
    'analise_ate', private.mais_um_dia_util(f.verificacao_desde),
    'profissoes', coalesce((
      select jsonb_agg(jsonb_build_object(
        'profissao', x.profissao,
        'especialidades', to_jsonb(x.especialidades),
        'modo', x.modo,
        'ativa', x.ativa,
        'registro_conselho', x.registro_conselho,
        'registro_uf', x.registro_uf,
        'registro_numero', x.registro_numero,
        'situacao', x.situacao
      ) order by x.ordem)
      from public.profissoes_do_profissional x
      where x.profissional_id = f.pessoa_id), '[]'::jsonb)
  )
  from public.profissionais f
  where f.pessoa_id = private.minha_pessoa()
$$;
