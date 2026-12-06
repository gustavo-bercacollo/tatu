-- Fase 6: avaliações e histórico do cliente pelo servidor.
-- Os dois se avaliam ao concluir (RN-41, RN-236); o cliente edita a
-- dele por 7 dias; o profissional contesta uma vez (RN-48, RN-241).
-- Conta na nota só o atendimento com código na porta (RN-249). Ainda
-- falta: exigir pagamento pelo app (fase de pagamentos), à distância com
-- entrega aprovada e contas ligadas (RN-218); a revisão da contestação é
-- feita à mão pela equipe (tira de conta_na_nota).

alter table public.avaliacoes
  add column atualizada_em timestamptz,
  add column contestada_em timestamptz,
  add column motivo_contestacao text
    check (char_length(motivo_contestacao) <= 100),
  add column relato_contestacao text
    check (char_length(relato_contestacao) <= 1000);

-- Escrever só pelas funções (as regras ficam aqui, não no app).
revoke insert, update on public.avaliacoes from authenticated;

-- "Marcos Dias" -> "Marcos D." (RN-74: só o primeiro nome e a inicial).
create function private.nome_curto(nome text) returns text
language sql immutable set search_path = '' as $$
  select case
    when coalesce(trim(nome), '') = '' then ''
    when position(' ' in trim(nome)) = 0 then trim(nome)
    else split_part(trim(nome), ' ', 1) || ' ' ||
         left(regexp_replace(trim(nome), '^.*\s', ''), 1) || '.'
  end
$$;

-- RN-41/RN-236: uma avaliação por atendimento, de cada lado. O cliente
-- pode trocar a dele até 7 dias depois; o profissional, não.
create function public.avaliar(p_pedido uuid, p_nota int, p_elogios text[],
                               p_comentario text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  papel text := private.papel_no_pedido(p_pedido);
  d public.pedidos;
  a public.avaliacoes;
  v_texto text := nullif(trim(coalesce(p_comentario, '')), '');
  v_elogios text[] := coalesce(p_elogios, '{}');
begin
  if papel is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into d from public.pedidos where id = p_pedido;
  if d.situacao <> 'concluido' then
    raise exception 'etapa_invalida';
  end if;
  if p_nota is null or p_nota not between 1 and 5 then
    raise exception 'nota_invalida';
  end if;
  if cardinality(v_elogios) > 10 or char_length(v_texto) > 1000 then
    raise exception 'avaliacao_longa';
  end if;
  select * into a from public.avaliacoes
    where pedido_id = p_pedido and autor_id = eu for update;
  if a.id is null then
    insert into public.avaliacoes (pedido_id, autor_id, avaliado_id, nota,
                                   comentario, elogios, conta_na_nota)
    values (p_pedido, eu,
            case when papel = 'cliente' then d.profissional_id
                 else d.cliente_id end,
            p_nota, v_texto, v_elogios,
            -- RN-249: só com código na porta.
            d.iniciado_em is not null);
  elsif papel = 'cliente' and a.criada_em > now() - interval '7 days' then
    update public.avaliacoes
      set nota = p_nota, comentario = v_texto, elogios = v_elogios,
          atualizada_em = now()
      where id = a.id;
  else
    raise exception 'avaliacao_encerrada';
  end if;
end $$;

-- RN-48/RN-241: o profissional contesta uma avaliação que recebeu, uma
-- vez. A equipe revisa em até 3 dias úteis.
create function public.contestar_avaliacao(p_avaliacao uuid, p_motivo text,
                                           p_relato text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if coalesce(trim(p_motivo), '') = '' then
    raise exception 'motivo_obrigatorio';
  end if;
  update public.avaliacoes a
    set contestada_em = now(),
        motivo_contestacao = trim(p_motivo),
        relato_contestacao = nullif(trim(coalesce(p_relato, '')), '')
    where a.id = p_avaliacao
      and a.avaliado_id = private.minha_pessoa()
      and a.contestada_em is null
      and exists (select 1 from public.pedidos d
                  where d.id = a.pedido_id
                    and d.profissional_id = a.avaliado_id);
  if not found then
    raise exception 'ja_contestada';
  end if;
end $$;

-- As avaliações da pessoa: as que recebeu (só as que contam, RN-249) e
-- as que fez. Nome de quem avaliou só com a inicial do sobrenome.
create function public.minhas_avaliacoes() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'recebidas', coalesce((select jsonb_agg(jsonb_build_object(
        'id', a.id, 'pedido', a.pedido_id,
        'nome', private.nome_curto(p.nome), 'genero', p.genero,
        'papel', case when d.profissional_id = a.avaliado_id
                      then 'profissional' else 'cliente' end,
        'profissao', d.profissao, 'descricao', d.descricao,
        'nota', a.nota, 'elogios', to_jsonb(a.elogios),
        'comentario', a.comentario, 'criada_em', a.criada_em,
        'contestada', a.contestada_em is not null)
        order by a.criada_em desc)
      from public.avaliacoes a
      join public.pessoas p on p.id = a.autor_id
      join public.pedidos d on d.id = a.pedido_id
      where a.avaliado_id = private.minha_pessoa() and a.conta_na_nota),
      '[]'::jsonb),
    'enviadas', coalesce((select jsonb_agg(jsonb_build_object(
        'id', a.id, 'pedido', a.pedido_id,
        'nome', private.nome_curto(p.nome), 'genero', p.genero,
        'papel', case when d.cliente_id = a.autor_id
                      then 'cliente' else 'profissional' end,
        'profissao', d.profissao, 'descricao', d.descricao,
        'nota', a.nota, 'elogios', to_jsonb(a.elogios),
        'comentario', a.comentario, 'criada_em', a.criada_em,
        'editavel_ate', case when d.cliente_id = a.autor_id
                             then a.criada_em + interval '7 days' end)
        order by a.criada_em desc)
      from public.avaliacoes a
      join public.pessoas p on p.id = a.avaliado_id
      join public.pedidos d on d.id = a.pedido_id
      where a.autor_id = private.minha_pessoa()), '[]'::jsonb)
  )
$$;

-- Histórico do cliente (Atividade → Concluídos): os serviços concluídos,
-- com o valor confirmado e a avaliação que ele deu.
create function public.meus_pedidos_concluidos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', d.id, 'profissao', d.profissao, 'descricao', d.descricao,
      'modo', d.modo, 'profissional', p.nome, 'genero', p.genero,
      'rua', e.rua, 'bairro', d.bairro,
      'criado_em', d.criado_em, 'concluido_em', d.concluido_em,
      'visita_centavos', v.visita_centavos,
      'servico_centavos', v.servico_centavos,
      'avaliacao', (select jsonb_build_object(
          'nota', a.nota, 'elogios', to_jsonb(a.elogios),
          'comentario', a.comentario, 'criada_em', a.criada_em)
        from public.avaliacoes a
        where a.pedido_id = d.id and a.autor_id = d.cliente_id))
      order by d.concluido_em desc), '[]'::jsonb)
  from public.pedidos d
  join public.pessoas p on p.id = d.profissional_id
  left join public.enderecos_do_pedido e on e.pedido_id = d.id
  left join lateral (select x.visita_centavos, x.servico_centavos
                     from public.propostas x
                     where x.pedido_id = d.id and x.situacao = 'confirmada'
                     order by x.criada_em desc limit 1) v on true
  where d.cliente_id = private.minha_pessoa() and d.situacao = 'concluido'
$$;

revoke execute on function
  private.nome_curto(text),
  public.avaliar(uuid, int, text[], text),
  public.contestar_avaliacao(uuid, text, text),
  public.minhas_avaliacoes(), public.meus_pedidos_concluidos()
  from public, anon;
grant execute on function
  public.avaliar(uuid, int, text[], text),
  public.contestar_avaliacao(uuid, text, text),
  public.minhas_avaliacoes(), public.meus_pedidos_concluidos()
  to authenticated;
grant execute on function private.nome_curto(text) to authenticated;
