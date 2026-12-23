-- 22/12/2026 (issue #323, RN-372): chat ao vivo. "digitando…" e risquinhos
-- de enviada, chegou e lida, entre cliente e profissional.
--
-- O canal ao vivo só diz "tem novidade, busque agora": o texto da mensagem
-- nunca passa por ele. A consulta de tempos em tempos (`minhas_conversas` e
-- `conversa_do_pedido`) continua valendo, de reserva. APK antigo continua
-- mandando e lendo mensagem: os parâmetros novos são opcionais.
begin;

-- ---------------------------------------------------------------------
-- 1. Até onde a conversa chegou e foi lida
-- ---------------------------------------------------------------------
alter table public.leituras_conversa add column recebida_ate timestamptz;

-- Quem leu, recebeu. Vazio = nada ainda ("-infinity" nunca sai daqui).
create function private.lida_ate(c uuid, p uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select nullif(l.lida_ate, '-infinity') from public.leituras_conversa l
  where l.conversa_id = c and l.pessoa_id = p
$$;
create function private.recebida_ate(c uuid, p uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select nullif(greatest(l.recebida_ate, l.lida_ate), '-infinity')
  from public.leituras_conversa l
  where l.conversa_id = c and l.pessoa_id = p
$$;

-- RN-155: leu até a última mensagem que o app mostrou (`p_ate`). Sem a hora
-- (APK antigo), até agora. Nunca anda para trás nem passa de agora.
drop function public.ler_conversa(uuid);
create function public.ler_conversa(p_conversa uuid, p_ate timestamptz default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  ate timestamptz := least(coalesce(p_ate, now()), now());
begin
  if not private.sou_da_conversa(p_conversa) then
    raise exception 'conversa_nao_encontrada';
  end if;
  insert into public.leituras_conversa as l
      (conversa_id, pessoa_id, lida_ate, recebida_ate)
    values (p_conversa, eu, ate, ate)
  on conflict (conversa_id, pessoa_id) do update set
    lida_ate = greatest(l.lida_ate, excluded.lida_ate),
    recebida_ate = greatest(l.recebida_ate, excluded.recebida_ate)
  where l.lida_ate < excluded.lida_ate
     or l.recebida_ate is null or l.recebida_ate < excluded.recebida_ate;
end $$;

-- "Chegou": o app recebeu as mensagens até a hora de cada conversa,
-- {"<conversa>": "<hora>"}. Não marca nada como lido. Conversa de outra
-- pessoa é ignorada.
create function public.recebi_mensagens(p_ate jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null or jsonb_typeof(p_ate) is distinct from 'object' then
    return;
  end if;
  insert into public.leituras_conversa as l
      (conversa_id, pessoa_id, lida_ate, recebida_ate)
    select v.id, eu, '-infinity', least(x.value::timestamptz, now())
    from (select key, value from jsonb_each_text(p_ate) limit 200) x
    join public.conversas v on v.id::text = x.key
      and eu in (v.cliente_id, v.profissional_id)
    where x.value is not null
    order by v.id
  on conflict (conversa_id, pessoa_id) do update set
    recebida_ate = excluded.recebida_ate
  where greatest(l.recebida_ate, l.lida_ate) < excluded.recebida_ate;
end $$;

-- ---------------------------------------------------------------------
-- 2. As consultas devolvem até onde a outra pessoa recebeu e leu. O resto
--    igual a 20261218000002 e 20261206000001.
-- ---------------------------------------------------------------------
create or replace function public.minhas_conversas() returns jsonb
language sql stable security definer set search_path = '' as $$
  with eu as (select private.minha_pessoa() as id)
  select coalesce(jsonb_agg(x.j order by x.ultima_em desc), '[]'::jsonb)
  from (
    select coalesce(m.ultima_em, d.criado_em) as ultima_em,
      jsonb_build_object(
        'id', v.id,
        'sou_cliente', v.cliente_id = eu.id,
        'cliente', split_part(coalesce(c.nome, ''), ' ', 1),
        'cliente_genero', c.genero,
        'profissional', coalesce(s.nome, ''),
        'profissional_genero', s.genero,
        'foto', private.foto_de(case when v.cliente_id = eu.id
                                     then v.profissional_id else v.cliente_id end),
        'pedido', jsonb_build_object(
          'id', d.id, 'profissao', d.profissao, 'descricao', d.descricao,
          'modo', d.modo, 'bairro', d.bairro, 'situacao', d.situacao,
          'criado_em', d.criado_em, 'concluido_em', d.concluido_em,
          'saiu_em', d.saiu_em, 'chegou_em', d.chegou_em,
          'iniciado_em', d.iniciado_em,
          'visita_centavos', p.visita_centavos,
          'servico_centavos', p.servico_centavos),
        'mensagens', coalesce(m.lista, '[]'::jsonb),
        'nao_lidas', (select count(*) from public.mensagens n
          where n.conversa_id = v.id and n.autor_id is not null
            and n.autor_id <> eu.id
            and n.criada_em > coalesce((select l.lida_ate
              from public.leituras_conversa l
              where l.conversa_id = v.id and l.pessoa_id = eu.id),
              '-infinity')),
        'outro_recebida_ate', private.recebida_ate(v.id, o.id),
        'outro_lida_ate', private.lida_ate(v.id, o.id)
      ) as j
    from public.conversas v
    cross join eu
    cross join lateral (select case when v.cliente_id = eu.id
                          then v.profissional_id else v.cliente_id end as id) o
    join public.pessoas c on c.id = v.cliente_id
    join public.pessoas s on s.id = v.profissional_id
    -- O último pedido da conversa (com profissional escolhido).
    join lateral (select * from public.pedidos y
                  where y.cliente_id = v.cliente_id
                    and y.profissional_id = v.profissional_id
                  order by y.criado_em desc limit 1) d on true
    left join lateral (select x.visita_centavos, x.servico_centavos
                       from public.propostas x
                       where x.pedido_id = d.id and x.situacao = 'confirmada'
                       order by x.criada_em desc limit 1) p on true
    left join lateral (
      select max(t.criada_em) as ultima_em,
        jsonb_agg(jsonb_build_object(
            'id', t.id, 'texto', t.texto, 'minha', t.autor_id = eu.id,
            'pedido', t.pedido_id, 'criada_em', t.criada_em)
          order by t.criada_em) as lista
      from (select * from public.mensagens z
            where z.conversa_id = v.id and z.autor_id is not null
            order by z.criada_em desc limit 200) t
    ) m on true
    where eu.id in (v.cliente_id, v.profissional_id)
      and (m.lista is not null
           or d.cancelado_por is distinct from 'tatu')
  ) x
$$;

create or replace function public.conversa_do_pedido(p_pedido uuid, p_desde timestamptz)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  papel text := private.papel_no_pedido(p_pedido);
  d public.pedidos;
  conversa uuid;
  outro uuid;
begin
  if papel is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into d from public.pedidos where id = p_pedido;
  conversa := private.conversa_do_pedido(p_pedido);
  outro := case when papel = 'cliente' then d.profissional_id else d.cliente_id end;
  return jsonb_build_object(
    'situacao', d.situacao,
    'mensagens', coalesce((select jsonb_agg(jsonb_build_object(
        'id', m.id, 'texto', m.texto, 'anexo', m.anexo,
        'criada_em', m.criada_em)
        order by m.criada_em)
      from public.mensagens m
      where m.pedido_id = p_pedido and m.autor_id is distinct from eu
        and m.criada_em >= coalesce(p_desde, '-infinity')), '[]'::jsonb),
    'propostas', coalesce((select jsonb_agg(jsonb_build_object(
        'id', v.id, 'minha', v.autor_id = eu, 'tipo', v.tipo,
        'rodada', v.rodada, 'situacao', v.situacao,
        'visita_centavos', v.visita_centavos,
        'servico_centavos', v.servico_centavos, 'vale_ate', v.vale_ate)
        order by v.criada_em)
      from public.propostas v where v.pedido_id = p_pedido), '[]'::jsonb),
    'endereco', case when papel = 'profissional' and d.modo = 'local'
        and d.situacao in ('valor_confirmado','a_caminho','chegou','em_servico',
                           'aguardando_confirmacao','concluido')
      then (select jsonb_build_object('rua', e.rua, 'complemento', e.complemento,
                                      'cidade', e.cidade)
            from public.enderecos_do_pedido e where e.pedido_id = p_pedido)
      end,
    'codigo', case when papel = 'cliente'
        and d.situacao in ('valor_confirmado','a_caminho','chegou')
      then d.codigo_porta end,
    'cancelamento', case when d.situacao = 'cancelado' and d.cancelado_por is not null
      then jsonb_build_object(
        'por', d.cancelado_por,
        'em', d.cancelado_em,
        'deslocamento_centavos', d.deslocamento_centavos,
        'km', d.deslocamento_km,
        'a_caminho', d.saiu_em is not null)
      end,
    'conversa', conversa,
    'outro_recebida_ate', private.recebida_ate(conversa, outro),
    'outro_lida_ate', private.lida_ate(conversa, outro)
  );
end $$;

-- ---------------------------------------------------------------------
-- 3. Enviar devolve a hora em que o servidor gravou, também quando a mesma
--    chave chega de novo. O resto igual a 20261210000005.
-- ---------------------------------------------------------------------
drop function public.enviar_mensagem(uuid, text, uuid);
create function public.enviar_mensagem(p_pedido uuid, p_texto text,
                                       p_chave uuid default null)
returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare
  em timestamptz;
begin
  if p_chave is not null then
    select criada_em into em from public.mensagens
      where autor_id = private.minha_pessoa() and chave = p_chave;
    if em is not null then
      return em;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  perform private.enviar_mensagem_base(p_pedido, p_texto);
  return now(); -- `criada_em` nasce com a hora desta transação
end $$;

drop function public.enviar_foto(uuid, text, uuid);
create function public.enviar_foto(p_pedido uuid, p_caminho text,
                                   p_chave uuid default null)
returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare
  em timestamptz;
begin
  if p_chave is not null then
    select criada_em into em from public.mensagens
      where autor_id = private.minha_pessoa() and chave = p_chave;
    if em is not null then
      return em;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  perform private.enviar_foto_base(p_pedido, p_caminho);
  return now();
end $$;

-- ---------------------------------------------------------------------
-- 4. O canal ao vivo: `conversa:<id>`, sempre privado
-- ---------------------------------------------------------------------
-- Só os dois da conversa entram, ouvem e mandam. Nome que não é de uma
-- conversa: recusado, sem dar erro.
create function private.sou_do_canal(canal text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  if canal is null or canal !~
      '^conversa:[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
    return false;
  end if;
  return private.sou_da_conversa(substr(canal, 10)::uuid);
end $$;

create policy conversa_ouvir on realtime.messages for select to authenticated
  using (extension = 'broadcast'
         and (select private.sou_do_canal((select realtime.topic()))));
create policy conversa_mandar on realtime.messages for insert to authenticated
  with check (extension = 'broadcast'
              and (select private.sou_do_canal((select realtime.topic()))));

-- Avisa os dois. Leva só o tipo. Falhou? A mensagem é gravada do mesmo jeito.
create function private.avisar_ao_vivo() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.conversa_id is not null then
    begin
      perform realtime.send(jsonb_build_object('tipo', tg_argv[0]),
        'novidade', 'conversa:' || new.conversa_id, true);
    exception when others then
      raise warning 'ao vivo: %', sqlerrm;
    end;
  end if;
  return null;
end $$;
create trigger ao_vivo after insert on public.mensagens
  for each row execute function private.avisar_ao_vivo('mensagem');
create trigger ao_vivo after insert on public.propostas
  for each row execute function private.avisar_ao_vivo('proposta');
create trigger ao_vivo after insert or update on public.leituras_conversa
  for each row execute function private.avisar_ao_vivo('leitura');

-- ---------------------------------------------------------------------
-- 5. Permissões
-- ---------------------------------------------------------------------
revoke execute on function
  private.lida_ate(uuid, uuid), private.recebida_ate(uuid, uuid),
  private.avisar_ao_vivo()
  from public, anon, authenticated;
revoke execute on function
  private.sou_do_canal(text),
  public.ler_conversa(uuid, timestamptz), public.recebi_mensagens(jsonb),
  public.enviar_mensagem(uuid, text, uuid), public.enviar_foto(uuid, text, uuid)
  from public, anon;
grant execute on function
  private.sou_do_canal(text),
  public.ler_conversa(uuid, timestamptz), public.recebi_mensagens(jsonb),
  public.enviar_mensagem(uuid, text, uuid), public.enviar_foto(uuid, text, uuid)
  to authenticated;

commit;
notify pgrst, 'reload schema';
