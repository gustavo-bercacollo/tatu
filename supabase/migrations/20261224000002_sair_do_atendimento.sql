-- 23/12/2026 (issue #334, RN-55): "Sair agora" de verdade. Antes limpava só
-- a tela de quem saiu: o atendimento seguia aberto, ninguém era bloqueado e
-- o time não sabia.
--
-- Agora: encerra o pedido sem custo nem falta para quem saiu, também depois
-- do código (a RN-169 vale para cancelar, não para sair por segurança);
-- bloqueia a outra pessoa; e entra no topo do Suporte do Painel, com e-mail
-- ao time. A outra pessoa só vê que o atendimento foi cancelado.
-- Serviço já concluído pelo profissional não é desfeito (há o que pagar):
-- só bloqueia e avisa o time.
--
-- Pode ser aplicada antes do app novo.
begin;

-- Quem se protegeu de quem. O par não volta a se encontrar, nos dois
-- sentidos e nos dois modos. O app não lê.
create table public.bloqueios (
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  bloqueada_id uuid not null references public.pessoas (id) on delete cascade,
  pedido_id uuid references public.pedidos (id) on delete set null,
  criado_em timestamptz not null default now(),
  primary key (pessoa_id, bloqueada_id),
  check (pessoa_id <> bloqueada_id)
);
create index bloqueios_bloqueada on public.bloqueios (bloqueada_id);
alter table public.bloqueios enable row level security;
revoke all on public.bloqueios from anon, authenticated;

create function private.bloqueados(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.bloqueios
    where (pessoa_id = a and bloqueada_id = b)
       or (pessoa_id = b and bloqueada_id = a))
$$;
revoke execute on function private.bloqueados(uuid, uuid) from public, anon, authenticated;

-- A saída entra na mesma caixa vermelha dos alertas (#333).
alter table public.alertas_seguranca
  add column tipo text not null default 'silencioso'
    check (tipo in ('silencioso', 'saida'));
create unique index alertas_uma_saida on public.alertas_seguranca (pessoa_id, pedido_id)
  where tipo = 'saida';

-- App: pode ser repetida (fila sem internet) sem efeito em dobro.
create function public.sair_do_atendimento(p_modo text, p_pedido uuid default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  outro uuid;
  d public.pedidos;
  aberto uuid;
  abertos integer;
begin
  if eu is null then raise exception 'sem_conta'; end if;
  if p_modo is null or p_modo not in ('cliente', 'profissional') then
    raise exception 'dados_invalidos';
  end if;
  if p_pedido is null then
    -- O app não sabia o número: só vale se houver um aberto só.
    select count(*), min(x.id::text)::uuid into abertos, aberto
      from public.pedidos x
     where case p_modo when 'cliente' then x.cliente_id else x.profissional_id end = eu
       and x.profissional_id is not null
       and x.situacao in ('negociando', 'valor_confirmado', 'a_caminho',
                          'chegou', 'em_servico');
    if abertos <> 1 then raise exception 'pedido_nao_encontrado'; end if;
  else
    aberto := p_pedido;
  end if;

  select * into d from public.pedidos where id = aberto for update;
  outro := case p_modo when 'cliente' then d.profissional_id else d.cliente_id end;
  if d.id is null or outro is null
     or (case p_modo when 'cliente' then d.cliente_id else d.profissional_id end)
        is distinct from eu then
    raise exception 'pedido_nao_encontrado';
  end if;

  -- Antes de encerrar: a busca que recomeçar já sabe do bloqueio.
  insert into public.bloqueios (pessoa_id, bloqueada_id, pedido_id)
    values (eu, outro, d.id) on conflict do nothing;

  -- Sem linha em cancelamentos_profissional: sair não conta falta (RN-55).
  update public.pedidos set situacao = 'cancelado',
      cancelado_em = now(), cancelado_por = p_modo,
      deslocamento_centavos = 0, deslocamento_km = null
    where id = d.id and situacao in ('negociando', 'valor_confirmado',
                                     'a_caminho', 'chegou', 'em_servico');
  if found then
    update public.propostas set situacao = 'expirada'
      where pedido_id = d.id and situacao = 'pendente';
  end if;

  -- Já nasce encerrado: não há posição para mandar. O time trata.
  insert into public.alertas_seguranca (pessoa_id, modo, pedido_id, tipo, encerrado_em)
    values (eu, p_modo, d.id, 'saida', now())
    on conflict (pessoa_id, pedido_id) where tipo = 'saida' do nothing;
end $$;
revoke execute on function public.sair_do_atendimento(text, uuid) from public, anon;
grant execute on function public.sair_do_atendimento(text, uuid) to authenticated;

-- O bloqueio vale na busca, no "Pedir de novo", no chat e no novo valor.
-- "Agora perto de você" fica de fora: a resposta é uma só para a região
-- (RN-353), e é a busca que decide quem recebe. Muda só o trecho na função que está no banco.
do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    ('private.distribuir_agora(uuid)',
     'f.pessoa_id <> d.cliente_id',
     'f.pessoa_id <> d.cliente_id
    and not private.bloqueados(f.pessoa_id, d.cliente_id)'),
    ('private.posso_escrever(uuid, uuid)',
     'and (p is null or',
     'and not private.bloqueados(v.cliente_id, v.profissional_id)
      and (p is null or'),
    ('public.criar_pedido(text, text, text, text, text, text, double precision, double precision, uuid, uuid)',
     'where id = p_conversa and cliente_id = eu',
     'where id = p_conversa and cliente_id = eu
        and not private.bloqueados(cliente_id, profissional_id)'),
    ('public.da_para_chamar(uuid, double precision, double precision)',
     'when s.situacao <> ''ativa''',
     'when private.bloqueados(c.cliente_id, c.profissional_id)
        or s.situacao <> ''ativa'''),
    ('public.painel_alertas()',
     'select a.id, a.modo,',
     'select a.id, a.tipo, a.modo,'),
    ('private.avisar_time_alerta()',
     '''alerta'', new.id,',
     '''alerta'', new.id, ''saida'', new.tipo = ''saida'',')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só em %', t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

commit;
notify pgrst, 'reload schema';
