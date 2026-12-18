-- RN-87/RN-181 (issue #280): novo valor na conversa de um serviço concluído.
-- O valor fica à parte: sem confirmação, nada é cobrado e nada aparece na
-- Atividade. Confirmado, vira um pedido novo, já com o valor confirmado
-- (código, comissão e avaliação normais).
create table public.novos_valores (
  id uuid primary key default gen_random_uuid(),
  conversa_id uuid not null references public.conversas (id) on delete cascade,
  -- O serviço concluído de onde ele saiu (endereço e profissão).
  pedido_anterior_id uuid not null references public.pedidos (id) on delete cascade,
  descricao text not null check (char_length(descricao) between 1 and 500
    and descricao !~* '(https?://|www\.)'),                      -- RN-124
  visita_centavos integer not null default 0 check (visita_centavos >= 0),
  servico_centavos integer not null check (servico_centavos >= 0),
  situacao text not null default 'pendente'
    check (situacao in ('pendente','confirmada','substituida')),
  vale_ate timestamptz not null,                                  -- RN-229
  criada_em timestamptz not null default now(),
  -- O pedido que nasceu dele, depois de confirmado.
  pedido_id uuid references public.pedidos (id) on delete set null,
  chave uuid unique,
  check (visita_centavos + servico_centavos > 0)
);
create unique index novos_valores_um_pendente on public.novos_valores (conversa_id)
  where situacao = 'pendente';
create index on public.novos_valores (pedido_id);
create index on public.novos_valores (pedido_anterior_id);
-- O app só lê e grava pelas funções.
alter table public.novos_valores enable row level security;
revoke all on public.novos_valores from anon, authenticated;

-- O último pedido da dupla (é dele que a conversa fala).
create function private.ultimo_pedido(c uuid) returns public.pedidos
language sql stable security definer set search_path = '' as $$
  select d.* from public.conversas v
  join public.pedidos d on d.cliente_id = v.cliente_id
    and d.profissional_id = v.profissional_id
  where v.id = c order by d.criado_em desc limit 1
$$;
revoke execute on function private.ultimo_pedido(uuid) from public, anon, authenticated;

create function public.enviar_novo_valor(
  p_pedido uuid,
  p_descricao text,
  p_visita_centavos integer,
  p_servico_centavos integer,
  p_chave uuid default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  conversa uuid := private.conversa_do_pedido(p_pedido);
  d public.pedidos;
  v public.novos_valores;
  uso text;
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'profissional'
     or conversa is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  if not private.posso_escrever(conversa, p_pedido) then
    raise exception 'chat_bloqueado';
  end if;
  perform 1 from public.conversas where id = conversa for update;
  if p_chave is not null and exists (select 1 from public.novos_valores
      where chave = p_chave and conversa_id = conversa) then
    return; -- o mesmo toque mandado de novo
  end if;
  d := private.ultimo_pedido(conversa);
  if d.id is distinct from p_pedido or d.situacao <> 'concluido' then
    raise exception 'pedido_nao_encontrado';
  end if;
  -- RN-347: conta no mesmo limite das mensagens da conversa.
  uso := eu::text || ':' || conversa::text;
  perform private.checar_limite('mensagem_conversa', uso,
    private.config('limite_mensagens_minuto', 20), 60, 'muitas_mensagens');
  perform private.contar_uso('mensagem_conversa', uso);
  update public.novos_valores set situacao = 'substituida'
    where conversa_id = conversa and situacao = 'pendente';
  insert into public.novos_valores (conversa_id, pedido_anterior_id, descricao,
      visita_centavos, servico_centavos, vale_ate, chave)
    values (conversa, p_pedido, trim(p_descricao),
      case when d.modo = 'distancia' then 0 else greatest(p_visita_centavos, 0) end,
      greatest(p_servico_centavos, 0), private.validade(p_pedido), p_chave)
    returning * into v;
  perform private.avisar(d.cliente_id, 'cliente', 'pagamento',
    private.primeiro_nome(d.profissional_id, 'O profissional')
      || ' enviou um novo valor',
    private.reais(v.visita_centavos + v.servico_centavos) || ' · Toque para ver.',
    jsonb_build_object('tela', 'chat', 'pedido', p_pedido));
end $$;
revoke execute on function public.enviar_novo_valor(uuid, text, integer, integer, uuid)
  from public, anon;
grant execute on function public.enviar_novo_valor(uuid, text, integer, integer, uuid)
  to authenticated;

-- O cliente confirma: nasce o atendimento novo. Devolve o pedido.
create function public.confirmar_novo_valor(p_valor uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  v public.novos_valores;
  a public.pedidos;
  ultimo public.pedidos;
  novo uuid;
begin
  select n.* into v from public.novos_valores n
    join public.conversas c on c.id = n.conversa_id
    where n.id = p_valor and c.cliente_id = eu
    for update of c, n;
  if v.id is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  if v.situacao = 'confirmada' and v.pedido_id is not null then
    return v.pedido_id; -- tocou duas vezes
  end if;
  select * into a from public.pedidos where id = v.pedido_anterior_id;
  ultimo := private.ultimo_pedido(v.conversa_id);
  if v.situacao <> 'pendente' or v.vale_ate < now() or ultimo.id <> a.id
     or not private.posso_escrever(v.conversa_id, a.id) then
    raise exception 'valor_indisponivel';
  end if;
  -- RN-325: um atendimento por vez.
  perform 1 from public.profissionais where pessoa_id = a.profissional_id for update;
  if a.modo = 'local' and private.ocupado(a.profissional_id) then
    raise exception 'profissional_ocupado';
  end if;
  insert into public.pedidos (cliente_id, profissional_id, descricao, profissao,
      modo, bairro, latitude, longitude, situacao, aceito_em,
      valor_confirmado_em, codigo_porta, anexos)
    values (a.cliente_id, a.profissional_id, v.descricao, a.profissao, a.modo,
      a.bairro, a.latitude, a.longitude, 'valor_confirmado', now(), now(),
      -- RN-39: código novo em cada atendimento no local.
      case when a.modo = 'local'
        then lpad(floor(random() * 10000)::int::text, 4, '0') end, '[]')
    returning id into novo;
  insert into public.enderecos_do_pedido (pedido_id, rua, numero, complemento,
      cidade, latitude, longitude)
    select novo, e.rua, e.numero, e.complemento, e.cidade, e.latitude, e.longitude
    from public.enderecos_do_pedido e where e.pedido_id = a.id;
  -- A distância do deslocamento (RN-252).
  insert into public.chamados (pedido_id, profissional_id, situacao, distancia_km)
    select novo, a.profissional_id, 'aceito', (select c.distancia_km
      from public.chamados c where c.pedido_id = a.id
        and c.profissional_id = a.profissional_id);
  insert into public.propostas (pedido_id, conversa_id, autor_id, tipo, rodada,
      visita_centavos, servico_centavos, situacao, vale_ate)
    values (novo, v.conversa_id, a.profissional_id, 'valor', 1,
      v.visita_centavos, v.servico_centavos, 'confirmada', v.vale_ate);
  update public.novos_valores set situacao = 'confirmada', pedido_id = novo
    where id = v.id;
  return novo;
end $$;
revoke execute on function public.confirmar_novo_valor(uuid) from public, anon;
grant execute on function public.confirmar_novo_valor(uuid) to authenticated;

-- Valor que já nasce confirmado (acima): avisa o profissional, não o cliente.
do $$
declare
  f regprocedure := 'private.aviso_proposta()';
  def text := pg_get_functiondef(f);
  t record;
begin
  for t in select * from (values
    ('if tg_op = ''INSERT'' then',
     'if tg_op = ''INSERT'' and new.situacao = ''pendente'' then'),
    ('elsif new.situacao = ''confirmada'' and old.situacao <> ''confirmada'' then',
     'elsif new.situacao = ''confirmada'' and (tg_op = ''INSERT'' or old.situacao <> ''confirmada'') then')
  ) v(antigo, troca) loop
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só: %', t.antigo;
    end if;
    def := replace(def, t.antigo, t.troca);
  end loop;
  execute def;

  -- minhas_conversas traz o valor novo pendente, se o pedido nasceu de um e,
  -- no cancelado, quem cancelou (RN-321: só leitura também ao reabrir).
  def := pg_get_functiondef('public.minhas_conversas()'::regprocedure);
  for t in select * from (values
    ('''iniciado_em'', d.iniciado_em,',
     '''iniciado_em'', d.iniciado_em,
          ''cancelado_em'', d.cancelado_em, ''cancelado_por'', d.cancelado_por,
          ''deslocamento_centavos'', d.deslocamento_centavos,
          ''deslocamento_km'', d.deslocamento_km,
          ''pelo_chat'', exists (select 1 from public.novos_valores n
            where n.pedido_id = d.id),'),
    ('''mensagens'', coalesce(m.lista, ''[]''::jsonb),',
     '''novo_valor'', (select jsonb_build_object(
            ''id'', n.id, ''descricao'', n.descricao,
            ''visita_centavos'', n.visita_centavos,
            ''servico_centavos'', n.servico_centavos,
            ''criada_em'', n.criada_em, ''vale_ate'', n.vale_ate)
          from public.novos_valores n
          where n.conversa_id = v.id and n.situacao = ''pendente''
            and n.pedido_anterior_id = d.id and d.situacao = ''concluido''
            and n.vale_ate > now()),
        ''mensagens'', coalesce(m.lista, ''[]''::jsonb),')
  ) v(antigo, troca) loop
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só: %', t.antigo;
    end if;
    def := replace(def, t.antigo, t.troca);
  end loop;
  execute def;
end $$;

notify pgrst, 'reload schema';
