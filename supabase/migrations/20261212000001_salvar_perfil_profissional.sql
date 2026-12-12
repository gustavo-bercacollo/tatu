-- Issue #170: o que o profissional muda no Perfil fica salvo: Pix (RN-08),
-- "Sobre você" (RN-12), região de atendimento, profissões (RN-07, RN-97) e
-- "Receber chamados de" (RN-11). `salvar_cadastro_profissional` continua só
-- para o cadastro: ela apaga e recria as profissões.

-- Só muda o que vier preenchido (nulo = não mexe). Não volta para análise.
create function public.salvar_perfil_profissional(
  p_pix_tipo text default null,
  p_pix_chave text default null,
  p_sobre text default null,
  p_raio_km integer default null,
  p_profissoes jsonb default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  situacao_atual text;
  chave text := nullif(trim(p_pix_chave), '');
  p jsonb;
  i int := 0;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  select verificacao into situacao_atual
    from public.profissionais where pessoa_id = eu for update;
  if situacao_atual is null then
    raise exception 'sem_cadastro';
  end if;
  -- RN-06.
  if situacao_atual = 'recusada_definitiva' then
    raise exception 'cadastro_reprovado';
  end if;

  if p_pix_tipo is not null then
    -- RN-08: a chave CPF é sempre a do cadastro.
    if p_pix_tipo = 'cpf' then
      select cpf into chave from public.pessoas where id = eu;
    end if;
    if chave is null then
      raise exception 'pix_invalido';
    end if;
    -- O trigger limitar_cadastro confere e conta o limite (RN-350).
    update public.profissionais
      set pix_tipo = p_pix_tipo, chave_pix = chave
      where pessoa_id = eu;
  else
    -- RN-350: o mesmo limite vale para as outras mudanças.
    perform private.checar_limite('cadastro', eu::text,
      private.config('limite_cadastro_hora', 20), 3600,
      'muitas_alteracoes_cadastro');
    perform private.contar_uso('cadastro', eu::text);
  end if;

  if p_sobre is not null then
    if char_length(trim(p_sobre)) > 300 then
      raise exception 'sobre_longo';
    end if;
    update public.profissionais set sobre = nullif(trim(p_sobre), '')
      where pessoa_id = eu;
  end if;

  if p_raio_km is not null then
    if p_raio_km not between 2 and 20 then
      raise exception 'raio_invalido';
    end if;
    update public.profissionais set raio_km = p_raio_km where pessoa_id = eu;
  end if;

  if p_profissoes is not null then
    if jsonb_typeof(p_profissoes) <> 'array'
       or jsonb_array_length(p_profissoes) not between 1 and 3 then
      raise exception 'profissoes_invalidas';
    end if;
    delete from public.profissoes_do_profissional x
      where x.profissional_id = eu
        and x.profissao not in (
          select e->>'profissao' from jsonb_array_elements(p_profissoes) e);
    for p in select * from jsonb_array_elements(p_profissoes) loop
      -- Quem já existia mantém `ativa` (RN-11) e a situação do registro; o
      -- trigger reanalisar_registro só volta para análise o que mudou.
      update public.profissoes_do_profissional set
        especialidades =
          coalesce(array(select jsonb_array_elements_text(p->'especialidades')), '{}'),
        modo = coalesce(p->>'modo', 'local'),
        ordem = i,
        registro_conselho = nullif(p->>'registro_conselho', ''),
        registro_uf = nullif(p->>'registro_uf', ''),
        registro_numero = nullif(p->>'registro_numero', '')
      where profissional_id = eu and profissao = p->>'profissao';
      if not found then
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
      end if;
      i := i + 1;
    end loop;
    -- RN-11: pelo menos uma continua ligada.
    if not exists (select 1 from public.profissoes_do_profissional
                   where profissional_id = eu and ativa) then
      update public.profissoes_do_profissional set ativa = true
        where profissional_id = eu;
    end if;
  end if;
end $$;

-- RN-11: "Receber chamados de". Recebe as desligadas; o resto fica ligado.
create function public.receber_chamados_de(p_desligadas text[]) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if not exists (select 1 from public.profissoes_do_profissional
                 where profissional_id = eu
                   and profissao <> all (coalesce(p_desligadas, '{}'))) then
    raise exception 'profissoes_invalidas';
  end if;
  update public.profissoes_do_profissional
    set ativa = profissao <> all (coalesce(p_desligadas, '{}'))
    where profissional_id = eu;
end $$;

-- Mais dois campos: o raio e o nascimento (RN-09, só para a própria pessoa).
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

revoke execute on function
  public.salvar_perfil_profissional(text, text, text, integer, jsonb),
  public.receber_chamados_de(text[])
from public, anon;
grant execute on function
  public.salvar_perfil_profissional(text, text, text, integer, jsonb),
  public.receber_chamados_de(text[])
to authenticated;
