-- Fase 3b: o pedido ao vivo (RN-17 a RN-22, RN-239, RN-302 a RN-309).
-- O pedido vai ao mesmo tempo para todos os ativos perto (RN-18); o raio
-- cresce sozinho 1 → 2 → 3 km (RN-19); o primeiro que aceita fica com ele
-- (aceite único); o cliente tem 3 minutos para escolher (RN-21).
--
-- PROVISÓRIO: sem Realtime nem tarefas agendadas, quem mexe a busca são
-- os próprios apps: o cliente consulta o pedido a cada poucos segundos
-- (acompanhar_pedido) e o profissional online consulta os chamados dele
-- (meus_chamados); as duas consultas também distribuem o pedido. Com o
-- app do cliente fechado, a busca continua quando um profissional abre o
-- app (RN-20). Notificações: Fase 8.

alter table public.pedidos
  add column aceito_em timestamptz,   -- RN-21: começa a contar os 3 min
  add column trocas smallint not null default 0, -- RN-239
  add column latitude double precision,  -- cópia do endereço para a busca
  add column longitude double precision;

-- RN-19: 1 km, depois 2 km e 3 km (30 s em cada etapa).
create function private.raio_da_busca(criado timestamptz) returns double precision
language sql stable set search_path = '' as $$
  select case
    when now() - criado < interval '30 seconds' then 1000.0
    when now() - criado < interval '60 seconds' then 2000.0
    else 3000.0 end
$$;

-- Ocupado: esperando um cliente escolher ou com um serviço em andamento
-- (RN-302: enquanto espera, não recebe outros chamados).
create function private.ocupado(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pedidos
    where profissional_id = p and situacao in (
      'aguardando_cliente','negociando','valor_confirmado','a_caminho',
      'chegou','em_servico'))
$$;

-- RN-21/RN-308: passou dos 3 minutos sem o cliente escolher, o
-- profissional é liberado e o pedido volta a buscar.
create function private.expirar_escolha(p uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.chamados c set situacao = 'liberado'
    from public.pedidos d
    where d.id = p and c.pedido_id = p and c.profissional_id = d.profissional_id
      and d.situacao = 'aguardando_cliente'
      and d.aceito_em < now() - interval '3 minutes';
  update public.pedidos set situacao = 'buscando', profissional_id = null,
      aceito_em = null
    where id = p and situacao = 'aguardando_cliente'
      and aceito_em < now() - interval '3 minutes';
end $$;

-- RN-18/RN-19: manda o pedido a quem está ativo no raio de agora (ou, à
-- distância, a quem atende à distância em qualquer lugar). Cada
-- profissional recebe um pedido uma vez só.
create function private.distribuir(p uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.chamados (pedido_id, profissional_id, distancia_km)
  select d.id, f.pessoa_id,
         case when d.modo = 'local' then round((extensions.st_distance(f.posicao,
           extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography)
           / 1000.0)::numeric, 1) end
  from public.pedidos d
  join public.profissoes_do_profissional x on x.profissao = d.profissao and x.ativa
    and x.situacao <> 'pausada'
  join public.profissionais f on f.pessoa_id = x.profissional_id
  join public.pessoas s on s.id = f.pessoa_id and s.situacao = 'ativa'
  where d.id = p and d.situacao = 'buscando'
    and f.pessoa_id <> d.cliente_id
    and private.online_agora(f)
    and not private.ocupado(f.pessoa_id)
    and (
      (d.modo = 'local' and x.modo <> 'distancia' and d.latitude is not null
       and extensions.st_dwithin(f.posicao,
         extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography,
         private.raio_da_busca(d.criado_em)))
      or (d.modo = 'distancia' and x.modo <> 'local'))
  on conflict (pedido_id, profissional_id) do nothing
$$;

-- RN-17: o pedido usa o endereço do topo da Home. O endereço exato fica
-- em enderecos_do_pedido (o profissional só vê depois do valor, RN-28).
create function public.criar_pedido(
  p_profissao text,
  p_descricao text,
  p_modo text,
  p_bairro text,
  p_rua text,
  p_complemento text,
  p_lat double precision,
  p_lng double precision
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  novo uuid;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if not private.posso_pedir() then
    raise exception 'sem_cpf';
  end if;
  if p_modo = 'local' and (p_lat is null or p_lng is null) then
    raise exception 'endereco_sem_posicao';
  end if;
  insert into public.pedidos (cliente_id, descricao, profissao, modo, bairro,
                              latitude, longitude)
    values (eu, coalesce(trim(p_descricao), ''), p_profissao, p_modo,
            nullif(trim(p_bairro), ''), p_lat, p_lng)
    returning id into novo;
  if p_modo = 'local' then
    insert into public.enderecos_do_pedido (pedido_id, rua, complemento,
                                            latitude, longitude)
      values (novo, coalesce(p_rua, ''), nullif(trim(p_complemento), ''),
              p_lat, p_lng);
  end if;
  perform private.distribuir(novo);
  return novo;
end $$;

-- O cliente acompanha o pedido (a cada poucos segundos): expira a
-- escolha, distribui no raio de agora e devolve a situação. Com alguém
-- esperando a escolha, os dados públicos dessa pessoa (RN-302).
create function public.acompanhar_pedido(p_pedido uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
begin
  select * into d from public.pedidos where id = p_pedido and cliente_id = eu;
  if d.id is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  perform private.expirar_escolha(p_pedido);
  perform private.distribuir(p_pedido);
  select * into d from public.pedidos where id = p_pedido;
  return jsonb_build_object(
    'situacao', d.situacao,
    'trocas', d.trocas,
    'aceito_em', d.aceito_em,
    'enviados', (select count(*) from public.chamados where pedido_id = p_pedido),
    'profissional', case when d.profissional_id is null then null else (
      select jsonb_build_object(
        'id', s.id,
        'nome', s.nome,
        'genero', s.genero,
        'sobre', f.sobre,
        'especialidades', to_jsonb(coalesce(x.especialidades, '{}')),
        'distancia_km', c.distancia_km,
        'servicos', (select count(*) from public.pedidos o
                     where o.profissional_id = s.id and o.situacao = 'concluido'),
        'nota', (select round(avg(a.nota)::numeric, 1) from public.avaliacoes a
                 where a.avaliado_id = s.id and a.conta_na_nota)
      )
      from public.pessoas s
      join public.profissionais f on f.pessoa_id = s.id
      left join public.profissoes_do_profissional x
        on x.profissional_id = s.id and x.profissao = d.profissao
      left join public.chamados c
        on c.pedido_id = d.id and c.profissional_id = s.id
      where s.id = d.profissional_id) end
  );
end $$;

-- RN-304: o cliente escolheu quem aceitou. A conversa começa (RN-42: uma
-- por dupla) e o valor é combinado no chat (Fase 4).
create function public.escolher_profissional(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
begin
  perform private.expirar_escolha(p_pedido);
  update public.pedidos set situacao = 'negociando'
    where id = p_pedido and cliente_id = eu and situacao = 'aguardando_cliente'
    returning * into d;
  if d.id is null then
    raise exception 'tempo_acabou';
  end if;
  insert into public.conversas (cliente_id, profissional_id)
    values (eu, d.profissional_id)
    on conflict (cliente_id, profissional_id) do nothing;
end $$;

-- RN-22/RN-239/RN-305: "Ver outro profissional" (ou o tempo acabou na
-- tela): libera quem aceitou, que não recebe este pedido de novo, e a
-- busca continua.
create function public.ver_outro(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  quem uuid;
begin
  select profissional_id into quem from public.pedidos
    where id = p_pedido and cliente_id = eu and situacao = 'aguardando_cliente'
    for update;
  if quem is null then
    return; -- já liberado (o tempo acabou no servidor)
  end if;
  update public.pedidos set situacao = 'buscando', profissional_id = null,
      aceito_em = null, trocas = trocas + 1
    where id = p_pedido;
  update public.chamados set situacao = 'liberado'
    where pedido_id = p_pedido and profissional_id = quem;
  perform private.distribuir(p_pedido);
end $$;

-- RN-308: cancelar enquanto ninguém saiu de casa é grátis.
create function public.cancelar_pedido(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  update public.pedidos set situacao = 'cancelado', profissional_id = null
    where id = p_pedido and cliente_id = eu
      and situacao in ('buscando','aguardando_cliente');
  update public.chamados set situacao = 'expirado'
    where pedido_id = p_pedido and situacao in ('enviado','aceito');
end $$;

-- O profissional online consulta os chamados novos (RN-310: o que ele vê
-- no Novo chamado, sem endereço exato nem telefone). Antes, pega os
-- pedidos que ainda buscam perto dele (RN-20: busca em segundo plano).
create function public.meus_chamados() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p uuid;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  for p in select id from public.pedidos where situacao = 'buscando'
             and criado_em > now() - interval '1 day' loop
    perform private.distribuir(p);
  end loop;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'pedido', d.id,
      'profissao', d.profissao,
      'descricao', d.descricao,
      'modo', d.modo,
      'bairro', d.bairro,
      'distancia_km', c.distancia_km,
      'cliente', split_part(coalesce(s.nome, ''), ' ', 1),
      'cliente_pedidos', (select count(*) from public.pedidos o
                          where o.cliente_id = d.cliente_id and o.situacao = 'concluido'),
      'cliente_nota', (select round(avg(a.nota)::numeric, 1) from public.avaliacoes a
                       where a.avaliado_id = d.cliente_id and a.conta_na_nota)
    ) order by c.enviado_em)
    from public.chamados c
    join public.pedidos d on d.id = c.pedido_id
    join public.pessoas s on s.id = d.cliente_id
    where c.profissional_id = eu and c.situacao = 'enviado'
      and d.situacao = 'buscando'
      and c.enviado_em > now() - interval '45 seconds'), '[]'::jsonb);
end $$;

-- Aceite único (RN-18): só o primeiro fica com o pedido.
create function public.aceitar_chamado(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if not exists (select 1 from public.chamados
                 where pedido_id = p_pedido and profissional_id = eu
                   and situacao = 'enviado') then
    raise exception 'chamado_indisponivel';
  end if;
  if private.ocupado(eu) then
    raise exception 'chamado_indisponivel';
  end if;
  update public.pedidos set situacao = 'aguardando_cliente',
      profissional_id = eu, aceito_em = now()
    where id = p_pedido and situacao = 'buscando';
  if not found then
    raise exception 'chamado_indisponivel';
  end if;
  update public.chamados set situacao = 'aceito'
    where pedido_id = p_pedido and profissional_id = eu;
end $$;

create function public.recusar_chamado(p_pedido uuid) returns void
language sql security definer set search_path = '' as $$
  update public.chamados set situacao = 'recusado'
    where pedido_id = p_pedido and profissional_id = private.minha_pessoa()
      and situacao = 'enviado'
$$;

-- RN-302: desistir na espera, sem penalidade; o pedido segue a busca.
create function public.desistir_chamado(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  update public.pedidos set situacao = 'buscando', profissional_id = null,
      aceito_em = null
    where id = p_pedido and profissional_id = eu
      and situacao = 'aguardando_cliente';
  if found then
    update public.chamados set situacao = 'liberado'
      where pedido_id = p_pedido and profissional_id = eu;
    perform private.distribuir(p_pedido);
  end if;
end $$;

-- Depois de aceitar: o cliente escolheu ('escolheu'), ainda pensa
-- ('esperando') ou escolheu outro / o tempo acabou ('liberado', RN-305).
create function public.meu_aceite(p_pedido uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
begin
  perform private.expirar_escolha(p_pedido);
  select * into d from public.pedidos where id = p_pedido;
  if d.profissional_id is distinct from eu then
    return 'liberado';
  end if;
  if d.situacao = 'aguardando_cliente' then
    return 'esperando';
  end if;
  return 'escolheu';
end $$;

-- RN-19/RN-272: "perto" é o raio da busca (até 3 km), não o raio de cada
-- profissional.
create or replace function public.perto_de_mim(p_lat double precision, p_lng double precision)
returns jsonb
language sql stable security definer set search_path = '' as $$
  with ponto as (
    select extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography as g
  ),
  cobre as (
    select f.pessoa_id, x.profissao, x.modo,
           private.online_agora(f) and not private.ocupado(f.pessoa_id) as agora,
           case when f.posicao is null then null
                else extensions.st_distance(f.posicao, ponto.g) / 1000.0 end as km,
           f.posicao is not null
             and extensions.st_dwithin(f.posicao, ponto.g, 3000.0) as no_raio
    from public.profissionais f
    join public.profissoes_do_profissional x on x.profissional_id = f.pessoa_id
    join public.pessoas p on p.id = f.pessoa_id and p.situacao = 'ativa'
    cross join ponto
    where f.verificacao = 'aprovada' and x.ativa
      and x.situacao <> 'pausada'
  ),
  por_profissao as (
    select profissao,
      count(distinct pessoa_id) filter (where agora and no_raio and modo <> 'distancia') as ativos,
      count(distinct pessoa_id) filter (where no_raio and modo <> 'distancia') as atendem,
      count(distinct pessoa_id) filter (where agora and modo <> 'local') as distancia,
      min(km) filter (where agora and no_raio and modo <> 'distancia') as km
    from cobre group by profissao
  )
  select jsonb_build_object(
    'total_ativos', (select count(distinct pessoa_id) from cobre
                     where agora and no_raio and modo <> 'distancia'),
    'total_atendem', (select count(distinct pessoa_id) from cobre
                      where no_raio and modo <> 'distancia'),
    'profissoes', coalesce((select jsonb_object_agg(profissao, jsonb_build_object(
        'ativos', ativos,
        'atendem', atendem,
        'distancia', distancia,
        'minutos', case when km is null then null else round(km * 60 / 25) + 5 end
      )) from por_profissao), '{}'::jsonb)
  )
$$;

revoke execute on function
  private.raio_da_busca(timestamptz), private.ocupado(uuid),
  private.expirar_escolha(uuid), private.distribuir(uuid)
from public;

revoke execute on function
  public.criar_pedido(text, text, text, text, text, text, double precision, double precision),
  public.acompanhar_pedido(uuid), public.escolher_profissional(uuid),
  public.ver_outro(uuid), public.cancelar_pedido(uuid),
  public.meus_chamados(), public.aceitar_chamado(uuid),
  public.recusar_chamado(uuid), public.desistir_chamado(uuid),
  public.meu_aceite(uuid)
from public, anon;
grant execute on function
  public.criar_pedido(text, text, text, text, text, text, double precision, double precision),
  public.acompanhar_pedido(uuid), public.escolher_profissional(uuid),
  public.ver_outro(uuid), public.cancelar_pedido(uuid),
  public.meus_chamados(), public.aceitar_chamado(uuid),
  public.recusar_chamado(uuid), public.desistir_chamado(uuid),
  public.meu_aceite(uuid)
to authenticated;
