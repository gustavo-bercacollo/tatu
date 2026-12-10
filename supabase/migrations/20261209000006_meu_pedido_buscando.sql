-- 09/12/2026: pedido pausado e o cliente reabrindo o app (RN-308, RN-343).
--
-- RN-308: acabaram os 3 minutos sem a cliente escolher (RN-21). O
-- profissional é liberado na hora (RN-305) e o pedido fica 'pausado':
-- não volta a buscar sozinho. Sai da pausa só por "Buscar de novo"
-- (conta como uma das 3 trocas, RN-309) ou "Cancelar pedido".
-- (Antes, o pedido voltava a 'buscando' sozinho.)
--
-- RN-343: ao abrir o app (ou tocar num aviso do pedido), o app pergunta
-- se há um pedido da cliente buscando, esperando a escolha ou pausado
-- (meu_pedido_buscando) e abre a tela certa, com os segundos que faltam
-- contados aqui no servidor (o relógio do celular pode estar diferente).
-- Avisos à cliente: alguém aceitou, falta 1 minuto (só se ela ainda não
-- abriu a tela) e o tempo acabou.

-- ---------- Tabela ----------

alter table public.pedidos drop constraint pedidos_situacao_check;
alter table public.pedidos add constraint pedidos_situacao_check
  check (situacao in (
    'buscando','aguardando_cliente','pausado','negociando','valor_confirmado',
    'a_caminho','chegou','em_servico','aguardando_confirmacao','concluido',
    'cancelado','sem_acordo'));

alter table public.pedidos
  -- RN-308: quem foi liberado quando o tempo acabou ("A Luiza foi
  -- liberada…").
  add column liberado_id uuid references public.pessoas (id),
  -- RN-343: a cliente abriu "Encontramos…" (sem isso, avisa faltando 1 min).
  add column escolha_vista_em timestamptz,
  -- RN-343: o aviso de "Falta 1 minuto" já saiu.
  add column aviso_um_minuto_em timestamptz;

-- Cada aceite novo começa a escolha do zero.
create function private.nova_escolha() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.situacao = 'aguardando_cliente'
     and old.situacao is distinct from 'aguardando_cliente' then
    new.escolha_vista_em := null;
    new.aviso_um_minuto_em := null;
    new.liberado_id := null;
  end if;
  return new;
end $$;

create trigger nova_escolha before update of situacao on public.pedidos
  for each row execute function private.nova_escolha();

-- ---------- RN-21/RN-308: o tempo acabou ----------

-- Passou dos 3 minutos sem a cliente escolher: o profissional é liberado
-- (RN-305) e o pedido fica pausado.
create or replace function private.expirar_escolha(p uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  quem uuid;
begin
  update public.pedidos set situacao = 'pausado', liberado_id = profissional_id,
      profissional_id = null, aceito_em = null
    where id = p and situacao = 'aguardando_cliente'
      and aceito_em < now() - interval '3 minutes'
    returning liberado_id into quem;
  if quem is not null then
    update public.chamados set situacao = 'liberado'
      where pedido_id = p and profissional_id = quem;
  end if;
end $$;

-- Segundos que faltam para a cliente escolher (nulo fora da escolha).
create function private.restante_escolha(d public.pedidos) returns integer
language sql stable set search_path = '' as $$
  select case when d.situacao = 'aguardando_cliente' and d.aceito_em is not null
    then greatest(180 - extract(epoch from now() - d.aceito_em)::integer, 0) end
$$;

-- A cada 10 s (pg_cron): pausa quem passou dos 3 minutos e avisa
-- "Falta 1 minuto" a quem ainda não abriu a tela. Assim o aviso sai com
-- o app da cliente fechado.
create function private.vigiar_escolhas() returns void
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
  nome text;
begin
  for d in select * from public.pedidos where situacao = 'aguardando_cliente'
  loop
    if d.aceito_em < now() - interval '3 minutes' then
      perform private.expirar_escolha(d.id);
    elsif d.aceito_em < now() - interval '2 minutes'
          and d.escolha_vista_em is null and d.aviso_um_minuto_em is null then
      update public.pedidos set aviso_um_minuto_em = now() where id = d.id;
      nome := private.primeiro_nome(d.profissional_id, 'o profissional');
      perform private.avisar(d.cliente_id, 'cliente', 'aceitou',
        'Falta 1 minuto',
        'Falta 1 minuto para escolher ' || private.artigo_nome(d.profissional_id, nome) || '.',
        jsonb_build_object('tela', 'pedido', 'pedido', d.id), 60);
    end if;
  end loop;
end $$;

-- "a Luiza" / "o Carlos".
create function private.artigo_nome(p uuid, nome text) returns text
language sql stable security definer set search_path = '' as $$
  select case when (select genero from public.pessoas where id = p) = 'mulher'
    then 'a ' else 'o ' end || nome
$$;

revoke execute on function private.vigiar_escolhas() from public;
revoke execute on function private.artigo_nome(uuid, text) from public;
revoke execute on function private.restante_escolha(public.pedidos) from public;

select cron.schedule('tatu-vigiar-escolhas', '10 seconds',
                     'select private.vigiar_escolhas()');

-- ---------- Avisos do pedido (RN-343) ----------

create or replace function private.aviso_pedido() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  pro text := private.primeiro_nome(new.profissional_id, 'O profissional');
  cli text := private.primeiro_nome(new.cliente_id, 'O cliente');
  dados jsonb := jsonb_build_object('tela', 'pedido', 'pedido', new.id);
begin
  -- RN-20/RN-21/RN-343: alguém aceitou (3 minutos para escolher).
  if old.situacao = 'buscando' and new.situacao = 'aguardando_cliente' then
    perform private.avisar(new.cliente_id, 'cliente', 'aceitou',
      pro || ' aceitou seu pedido',
      'Toque para ver e escolher em até 3 minutos.', dados, 180);
  -- RN-308/RN-343: o tempo acabou e o pedido ficou pausado.
  elsif old.situacao = 'aguardando_cliente' and new.situacao = 'pausado' then
    perform private.avisar(new.cliente_id, 'cliente', 'aceitou',
      'Pedido pausado',
      'O tempo para escolher '
        || private.artigo_nome(new.liberado_id,
             private.primeiro_nome(new.liberado_id, 'o profissional'))
        || ' acabou. Toque para buscar de novo.',
      dados);
  -- RN-304: o cliente escolheu o profissional.
  elsif old.situacao = 'aguardando_cliente' and new.situacao = 'negociando' then
    perform private.avisar(new.profissional_id, 'profissional', 'novo',
      cli || ' escolheu você', 'Combinem os detalhes e o valor por aqui.',
      jsonb_build_object('tela', 'chat', 'pedido', new.id));
  -- RN-165: saiu e chegou.
  elsif new.situacao = 'a_caminho' and old.situacao <> 'a_caminho' then
    perform private.avisar(new.cliente_id, 'cliente', 'caminho',
      pro || ' está a caminho', 'Acompanhe pelo app.', dados);
  elsif new.situacao = 'chegou' and old.situacao <> 'chegou' then
    perform private.avisar(new.cliente_id, 'cliente', 'caminho',
      pro || ' chegou', 'Passe o código para começar o serviço.', dados);
  -- RN-172: o profissional concluiu; falta o cliente confirmar.
  elsif new.situacao = 'aguardando_confirmacao'
        and old.situacao <> 'aguardando_confirmacao' then
    perform private.avisar(new.cliente_id, 'cliente', 'pagamento',
      'Confirme o serviço de ' || pro, 'Toque para confirmar.', dados);
  end if;
  return null;
end $$;

-- ---------- Cliente ----------

-- O acompanhamento de sempre, agora com os segundos que faltam para
-- escolher ('restante_escolha') e, pausado, quem foi liberado.
create or replace function public.acompanhar_pedido(p_pedido uuid) returns jsonb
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
    'restante_escolha', private.restante_escolha(d),
    'enviados', (select count(*) from public.chamados where pedido_id = p_pedido),
    'liberado', case when d.situacao <> 'pausado' or d.liberado_id is null
      then null else (
      select jsonb_build_object('nome', s.nome, 'genero', s.genero)
      from public.pessoas s where s.id = d.liberado_id) end,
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

-- RN-343: o pedido aberto da cliente (o mais recente buscando, esperando
-- a escolha ou pausado), com o que o app precisa para abrir a tela certa.
-- Nulo = nenhum.
create function public.meu_pedido_buscando() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
  j jsonb;
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  -- Pedido de mais de 1 dia não é mais distribuído.
  select * into d from public.pedidos
    where cliente_id = eu
      and situacao in ('buscando', 'aguardando_cliente', 'pausado')
      and criado_em > now() - interval '1 day'
    order by criado_em desc limit 1;
  if d.id is null then
    return null;
  end if;
  -- Expira a escolha, distribui no raio de agora e traz quem aceitou.
  j := public.acompanhar_pedido(d.id);
  return j || jsonb_build_object(
    'pedido', d.id,
    'profissao', d.profissao,
    'descricao', d.descricao,
    'modo', d.modo,
    'bairro', d.bairro,
    -- O endereço é da própria cliente (RN-28 vale para o profissional).
    'rua', (select e.rua from public.enderecos_do_pedido e
            where e.pedido_id = d.id)
  );
end $$;

-- RN-343: a cliente abriu "Encontramos…" (não precisa do aviso de 1 min).
create function public.vi_quem_aceitou(p_pedido uuid) returns void
language sql security definer set search_path = '' as $$
  update public.pedidos set escolha_vista_em = coalesce(escolha_vista_em, now())
    where id = p_pedido and cliente_id = private.minha_pessoa()
      and situacao = 'aguardando_cliente'
$$;

-- RN-308/RN-309: "Buscar de novo" tira o pedido da pausa e conta como
-- uma das 3 trocas.
create function public.buscar_de_novo(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
begin
  select * into d from public.pedidos
    where id = p_pedido and cliente_id = eu for update;
  if d.id is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  if d.situacao <> 'pausado' then
    return; -- já buscando (toque repetido)
  end if;
  if d.trocas >= 3 then
    raise exception 'sem_trocas';
  end if;
  update public.pedidos set situacao = 'buscando', trocas = trocas + 1,
      liberado_id = null
    where id = p_pedido;
  perform private.distribuir(p_pedido);
end $$;

-- RN-308: cancelar enquanto ninguém saiu de casa é grátis (pausado também).
create or replace function public.cancelar_pedido(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  update public.pedidos set situacao = 'cancelado', profissional_id = null
    where id = p_pedido and cliente_id = eu
      and situacao in ('buscando','aguardando_cliente','pausado');
  update public.chamados set situacao = 'expirado'
    where pedido_id = p_pedido and situacao in ('enviado','aceito');
end $$;

revoke execute on function public.meu_pedido_buscando() from public, anon;
revoke execute on function public.vi_quem_aceitou(uuid) from public, anon;
revoke execute on function public.buscar_de_novo(uuid) from public, anon;
grant execute on function public.meu_pedido_buscando() to authenticated;
grant execute on function public.vi_quem_aceitou(uuid) to authenticated;
grant execute on function public.buscar_de_novo(uuid) to authenticated;
