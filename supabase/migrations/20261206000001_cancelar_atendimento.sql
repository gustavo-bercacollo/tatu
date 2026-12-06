-- O cliente cancela pelo chat (RN-319 a RN-321), do valor em negociação
-- até o código da porta (RN-169: depois do código não há cancelar).
-- Grátis até 2 minutos depois de "Estou a caminho"; depois, o
-- deslocamento (RN-43, RN-250, RN-252), que vai 100% para o profissional
-- e não conta contra ele. O motivo é opcional e só o Tatu vê (RN-320).
-- O outro lado fica sabendo pela conversa do pedido ('cancelamento').
-- Atividade → Concluídos (RN-322, RN-323) passa a trazer os cancelados
-- e as horas de cada etapa ("O que aconteceu").
--
-- PROVISÓRIO: o servidor ainda não recebe a posição do profissional a
-- caminho, então os km "já andados" (RN-252) são a rota inteira do aceite
-- (chamados.distancia_km), sempre dentro do teto de R$ 20. Cobrança de
-- verdade (reserva, captura e repasse) fica para a fase de pagamentos:
-- aqui só se guarda o valor.

alter table public.pedidos
  add column valor_confirmado_em timestamptz,
  add column cancelado_em timestamptz,
  add column cancelado_por text check (cancelado_por in ('cliente','profissional')),
  add column deslocamento_centavos integer not null default 0
    check (deslocamento_centavos >= 0),
  add column deslocamento_km numeric(6,1);

grant select (valor_confirmado_em, cancelado_em, cancelado_por,
              deslocamento_centavos, deslocamento_km)
  on public.pedidos to authenticated;

-- RN-320: o motivo fica à parte, sem leitura pelo app (só o Tatu vê).
create table public.motivos_cancelamento (
  pedido_id uuid primary key references public.pedidos (id) on delete cascade,
  motivo text not null
    check (motivo in ('resolvi_sozinho','achei_caro','demorando','outro')),
  criado_em timestamptz not null default now()
);
alter table public.motivos_cancelamento enable row level security;
revoke all on public.motivos_cancelamento from anon, authenticated;

-- "Valor combinado · R$ X · 09:52" na linha do tempo (RN-322).
create function private.marcar_valor_confirmado() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.situacao = 'valor_confirmado'
     and old.situacao is distinct from 'valor_confirmado' then
    new.valor_confirmado_em := now();
  end if;
  return new;
end $$;

create trigger valor_confirmado_em
  before update of situacao on public.pedidos
  for each row execute function private.marcar_valor_confirmado();

-- RN-250/RN-252: R$ 5 + R$ 1 por km, até R$ 20; visita maior que zero e
-- menor que a taxa vale a visita. Em centavos.
create function private.taxa_deslocamento(km numeric, visita integer)
returns integer
language sql immutable set search_path = '' as $$
  select case
    when coalesce(visita, 0) > 0
         and visita < least(500 + 100 * round(km)::int, 2000) then visita
    else least(500 + 100 * round(km)::int, 2000)
  end
$$;

create function public.cancelar_atendimento(p_pedido uuid, p_motivo text)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
  km numeric;
  visita integer;
  total integer;
  custo integer := 0;
begin
  select * into d from public.pedidos where id = p_pedido for update;
  if d.id is null or d.cliente_id is distinct from eu then
    raise exception 'pedido_nao_encontrado';
  end if;
  -- RN-169: depois do código (serviço começou) não dá para cancelar.
  if d.situacao not in ('negociando','valor_confirmado','a_caminho','chegou') then
    raise exception 'etapa_invalida';
  end if;
  if p_motivo is not null and p_motivo not in
     ('resolvi_sozinho','achei_caro','demorando','outro') then
    raise exception 'motivo_invalido';
  end if;
  select x.visita_centavos, x.visita_centavos + x.servico_centavos
    into visita, total
    from public.propostas x
    where x.pedido_id = p_pedido and x.situacao = 'confirmada'
    order by x.criada_em desc limit 1;
  -- RN-43/RN-252: grátis até 2 minutos depois de "Estou a caminho".
  if d.saiu_em is not null and d.saiu_em < now() - interval '2 minutes' then
    select c.distancia_km into km from public.chamados c
      where c.pedido_id = p_pedido and c.profissional_id = d.profissional_id;
    -- RN-252: sem se aproximar 0,5 km, continua grátis.
    if coalesce(km, 0) >= 0.5 then
      custo := private.taxa_deslocamento(km, visita);
    end if;
  end if;
  update public.pedidos set situacao = 'cancelado',
      cancelado_em = now(), cancelado_por = 'cliente',
      deslocamento_centavos = custo,
      deslocamento_km = case when custo > 0 then km end
    where id = p_pedido;
  update public.propostas set situacao = 'expirada'
    where pedido_id = p_pedido and situacao = 'pendente';
  if p_motivo is not null then
    insert into public.motivos_cancelamento (pedido_id, motivo)
      values (p_pedido, p_motivo);
  end if;
  return jsonb_build_object(
    'cobrado_centavos', custo,
    'km', case when custo > 0 then km end,
    'reserva_centavos', total);
end $$;

-- A conversa passa também o cancelamento (o resto igual à de
-- 20261205000010_arquivos.sql). O motivo nunca vai ao profissional.
create or replace function public.conversa_do_pedido(p_pedido uuid, p_desde timestamptz)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  papel text := private.papel_no_pedido(p_pedido);
  d public.pedidos;
begin
  if papel is null then
    raise exception 'pedido_nao_encontrado';
  end if;
  select * into d from public.pedidos where id = p_pedido;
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
      end
  );
end $$;

-- Histórico do cliente: concluídos e cancelados com profissional
-- (RN-322), com as horas de cada etapa (RN-322, RN-323).
create or replace function public.meus_pedidos_concluidos() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', d.id, 'profissao', d.profissao, 'descricao', d.descricao,
      'modo', d.modo, 'profissional', p.nome, 'genero', p.genero,
      'rua', e.rua, 'bairro', d.bairro,
      'criado_em', d.criado_em, 'concluido_em', d.concluido_em,
      'valor_confirmado_em', d.valor_confirmado_em,
      'saiu_em', d.saiu_em, 'iniciado_em', d.iniciado_em,
      'profissional_concluiu_em', d.profissional_concluiu_em,
      'cancelado', d.situacao = 'cancelado',
      'cancelado_em', d.cancelado_em,
      'deslocamento_centavos', d.deslocamento_centavos,
      'deslocamento_km', d.deslocamento_km,
      'visita_centavos', v.visita_centavos,
      'servico_centavos', v.servico_centavos,
      'avaliacao', (select jsonb_build_object(
          'nota', a.nota, 'elogios', to_jsonb(a.elogios),
          'comentario', a.comentario, 'criada_em', a.criada_em)
        from public.avaliacoes a
        where a.pedido_id = d.id and a.autor_id = d.cliente_id))
      order by coalesce(d.concluido_em, d.cancelado_em) desc), '[]'::jsonb)
  from public.pedidos d
  join public.pessoas p on p.id = d.profissional_id
  left join public.enderecos_do_pedido e on e.pedido_id = d.id
  left join lateral (select x.visita_centavos, x.servico_centavos
                     from public.propostas x
                     where x.pedido_id = d.id and x.situacao = 'confirmada'
                     order by x.criada_em desc limit 1) v on true
  where d.cliente_id = private.minha_pessoa()
    and (d.situacao = 'concluido'
         or (d.situacao = 'cancelado' and d.cancelado_por is not null))
$$;

revoke execute on function
  private.marcar_valor_confirmado(),
  private.taxa_deslocamento(numeric, integer),
  public.cancelar_atendimento(uuid, text)
  from public, anon;
grant execute on function public.cancelar_atendimento(uuid, text)
  to authenticated;
