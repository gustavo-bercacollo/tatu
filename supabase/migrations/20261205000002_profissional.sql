-- Fase 2: cadastro do profissional no servidor (RN-06, RN-07, RN-08,
-- RN-10, RN-97, RN-156). O app chama estas funções pela API
-- (/rest/v1/rpc/...); os erros saem com um código curto que o app traduz.
--
-- PENDENTE: fotos do documento e selfie (Fase 5, Storage); a análise é
-- feita à mão no painel (verificacao = 'aprovada'); posição e raio para
-- receber chamados (Fase 3, PostGIS).

-- RN-08: tipo da chave Pix (a chave CPF é sempre o CPF da conta).
alter table public.profissionais
  add column pix_tipo text check (pix_tipo in ('cpf','celular','email','aleatoria'));

-- Ordem em que a pessoa escolheu as profissões (a 1ª é a principal).
alter table public.profissoes_do_profissional
  add column ordem smallint not null default 0;

-- Envia (ou reenvia) o cadastro para análise: Pix e profissões.
-- p_profissoes: [{profissao, especialidades[], modo, registro_conselho,
-- registro_uf, registro_numero}], de 1 a 3 (RN-07).
create function public.salvar_cadastro_profissional(
  p_pix_tipo text,
  p_pix_chave text,
  p_profissoes jsonb
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  meu_cpf text;
  chave text := nullif(trim(p_pix_chave), '');
  situacao_atual text;
  i int := 0;
  p jsonb;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  select cpf into meu_cpf from public.pessoas where id = eu;
  if meu_cpf is null then
    raise exception 'sem_cpf';
  end if;
  if p_profissoes is null or jsonb_typeof(p_profissoes) <> 'array'
     or jsonb_array_length(p_profissoes) not between 1 and 3 then
    raise exception 'profissoes_invalidas';
  end if;
  -- RN-08: Pix no nome do CPF. A chave CPF é a do cadastro.
  if p_pix_tipo = 'cpf' then
    chave := meu_cpf;
  end if;

  select verificacao into situacao_atual
    from public.profissionais where pessoa_id = eu for update;
  -- RN-06: reprovação definitiva não volta para análise.
  if situacao_atual = 'recusada_definitiva' then
    raise exception 'cadastro_reprovado';
  end if;

  insert into public.profissionais as f (pessoa_id, pix_tipo, chave_pix)
    values (eu, p_pix_tipo, chave)
  on conflict (pessoa_id) do update set
    pix_tipo = excluded.pix_tipo,
    chave_pix = excluded.chave_pix,
    -- Aprovado continua aprovado; o resto volta para análise.
    verificacao = case when f.verificacao = 'aprovada'
                       then 'aprovada' else 'em_analise' end;

  delete from public.profissoes_do_profissional where profissional_id = eu;
  for p in select * from jsonb_array_elements(p_profissoes) loop
    insert into public.profissoes_do_profissional (
      profissional_id, profissao, especialidades, modo, ordem,
      registro_conselho, registro_uf, registro_numero
    ) values (
      eu,
      p->>'profissao',
      coalesce(array(select jsonb_array_elements_text(p->'especialidades')), '{}'),
      coalesce(p->>'modo', 'local'),
      i,
      nullif(p->>'registro_conselho', ''),
      nullif(p->>'registro_uf', ''),
      nullif(p->>'registro_numero', '')
    );
    i := i + 1;
  end loop;
end $$;

-- O cadastro do profissional logado (nulo se ainda não tem).
create function public.meu_cadastro_profissional() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'verificacao', f.verificacao,
    'pix_tipo', f.pix_tipo,
    'chave_pix', f.chave_pix,
    'sobre', f.sobre,
    'online', f.online,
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

-- RN-10: ficar online ou offline. Só com cadastro aprovado (RN-06) e
-- conta sem pausa (RN-65).
create function public.ficar_online(p_online boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  situacao_atual text;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  select verificacao into situacao_atual
    from public.profissionais where pessoa_id = eu;
  if situacao_atual is null then
    raise exception 'sem_cadastro';
  end if;
  if p_online and situacao_atual <> 'aprovada' then
    raise exception 'cadastro_em_analise';
  end if;
  if p_online and exists (select 1 from public.pessoas
                          where id = eu and situacao <> 'ativa') then
    raise exception 'conta_pausada';
  end if;
  update public.profissionais set online = p_online where pessoa_id = eu;
end $$;

revoke execute on function
  public.salvar_cadastro_profissional(text, text, jsonb),
  public.meu_cadastro_profissional(),
  public.ficar_online(boolean)
from public, anon;
grant execute on function
  public.salvar_cadastro_profissional(text, text, jsonb),
  public.meu_cadastro_profissional(),
  public.ficar_online(boolean)
to authenticated;
