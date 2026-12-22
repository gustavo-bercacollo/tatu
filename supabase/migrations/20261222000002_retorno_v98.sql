-- 22/12/2026 (#296, regras v98): o retorno inteiro pelo servidor
-- (RN-184 a RN-198, RN-213 a RN-215, RN-262 a RN-267, RN-362 a RN-369).
-- Troca o fluxo de 20261208000004_retorno.sql. O app só mostra o que
-- `ver_retornos` devolve e age por `agir_no_retorno`; quem muda o estado,
-- conta os prazos e avisa é o servidor (RN-368), com os apps fechados.
-- As funções antigas saem: aplicar JUNTO com a versão nova do app.
-- Pagamento de verdade é a #89: aqui fica registrado para quem o dinheiro
-- vai e quando; ninguém é cobrado nem recebe por esta migração.
begin;

-- ---------------------------------------------------------------------
-- 1. Números (RN-247; exemplos a confirmar, issue #148)
-- ---------------------------------------------------------------------
insert into public.configuracoes (chave, valor, sobre) values
  ('retorno_resposta_horas', 48, 'RN-263/RN-366: o profissional responde'),
  ('retorno_escolha_horas', 48, 'RN-264/RN-365: o cliente escolhe um horário do profissional'),
  ('retorno_conferir_horas', 48, 'RN-265: o cliente responde "Ficou bom agora?"'),
  ('retorno_atraso_minutos', 30, 'RN-364: avisa o atraso'),
  ('retorno_nao_veio_minutos', 120, 'RN-364: conta como não veio'),
  ('retorno_sair_minutos', 120, 'RN-364: "Estou a caminho" libera antes do horário'),
  ('retorno_espera_minutos', 10, 'RN-80/RN-364: espera na porta'),
  ('retorno_desfazer_segundos', 5, 'RN-366: tempo do "Desfazer"'),
  ('retorno_revisao_dias', 7, 'RN-198: prazo para pedir revisão')
on conflict (chave) do nothing;

-- ---------------------------------------------------------------------
-- 2. Tabelas
-- ---------------------------------------------------------------------
drop function public.pedir_retorno(uuid, text, text, jsonb);
drop function public.marcar_horarios_retorno(uuid, jsonb, boolean);
drop function public.preferir_dinheiro_retorno(uuid);
drop function public.responder_retorno(uuid, text, text);
drop function public.aceitar_horario_retorno(uuid, timestamptz);
drop function public.nenhum_horario_retorno(uuid);
drop function public.pedir_remarcar_retorno(uuid, date, text);
drop function public.confirmar_remarcar_retorno(uuid, int);
drop function public.meus_retornos();
drop function private.conferir_prazos_retorno(uuid);
drop function private.meu_retorno(uuid, text);

alter table public.retornos
  drop constraint retornos_situacao_check,
  drop constraint retornos_falha_check,
  drop constraint retornos_horarios_check,
  drop constraint retornos_descricao_check,
  alter column descricao drop not null,
  alter column contou_falta set default false,
  add column versao int not null default 1,          -- RN-368
  add column prazo timestamptz,                      -- até quando vale a vez
  add column horarios_profissional jsonb not null default '[]'::jsonb,
  add column volta_extra boolean not null default false, -- RN-365 (uma vez)
  add column mudanca jsonb,                          -- RN-214
  add column marcado_em timestamptz,
  add column codigo text check (codigo ~ '^[0-9]{4}$'),
  add column codigo_erros smallint not null default 0,
  add column atrasado_em timestamptz,
  add column vai_esperar boolean not null default false,
  add column saiu_em timestamptz,
  add column chegou_em timestamptz,
  add column iniciado_em timestamptz,
  add column terminou_em timestamptz,
  add column foto_pronto jsonb,                      -- RN-40
  add column fotos_explicacao jsonb not null default '[]'::jsonb, -- RN-267
  add column fotos_agora jsonb not null default '[]'::jsonb,      -- RN-265
  add column fim text,                               -- por que terminou
  add column terminado_em timestamptz,
  add column decisao text check (decisao in
    ('tem_defeito', 'nao_da_para_saber', 'sem_defeito')),         -- RN-266
  add column decidido_por text,
  add column dinheiro_para text check (dinheiro_para in
    ('cliente', 'profissional', 'metade', 'tatu_paga')),
  add column dinheiro_em timestamptz,                -- valeu (passou o Desfazer)
  add column cobre boolean,                          -- RN-188, no fim
  add column revisao_pedida_em timestamptz,          -- RN-198
  add column revisao_texto text check (char_length(revisao_texto) <= 1000),
  add column revisao_prazo timestamptz,
  add column revisao_feita_em timestamptz,
  add column antes jsonb,                            -- para o "Desfazer"
  add column desfazer_ate timestamptz,
  add column desfazer_por uuid,
  add column aviso_guardado text,                    -- sai quando valer
  -- RN-360/RN-367: a última novidade de cada lado, para o aviso no topo.
  add column aviso_cliente jsonb,
  add column aviso_profissional jsonb,
  add column lembretes text[] not null default '{}'; -- RN-215

-- RN-246: cada etapa, com data, hora e quem fez (nulo = o servidor). Nada
-- é apagado: o que foi desfeito fica marcado.
create table public.eventos_retorno (
  id bigint generated always as identity primary key,
  retorno_id uuid not null references public.retornos (id) on delete cascade,
  tipo text not null,
  autor_id uuid references public.pessoas (id) on delete set null,
  em timestamptz not null default now(),
  dados jsonb not null default '{}'::jsonb,
  desfeito_em timestamptz
);
create index on public.eventos_retorno (retorno_id, em);
alter table public.eventos_retorno enable row level security;

-- RN-193: faltas do profissional.
create table public.faltas_retorno (
  retorno_id uuid primary key references public.retornos (id) on delete cascade,
  profissional_id uuid not null references public.pessoas (id) on delete cascade,
  motivo text not null,
  em timestamptz not null default now(),
  anulada_em timestamptz                             -- RN-198
);
create index on public.faltas_retorno (profissional_id, em);
alter table public.faltas_retorno enable row level security;

-- Sem políticas: ninguém lê direto, só pelas funções abaixo.
revoke all on public.retornos, public.eventos_retorno, public.faltas_retorno
  from anon, authenticated;

-- ---------------------------------------------------------------------
-- 3. Ajudantes
-- ---------------------------------------------------------------------

create function private.reais_curto(centavos integer) returns text
language sql immutable set search_path = '' as $$
  select case when centavos % 100 = 0
    then 'R$ ' || replace(to_char(centavos / 100, 'FM999,999,990'), ',', '.')
    else private.reais(centavos) end
$$;

-- "A Luiza", "O Marcos"; sem gênero informado, só o nome.
create function private.com_artigo(p uuid) returns text
language sql stable security definer set search_path = '' as $$
  select coalesce((select case genero when 'mulher' then 'A '
                                      when 'homem' then 'O ' else '' end
                   from public.pessoas where id = p), '')
         || private.primeiro_nome(p, 'pessoa')
$$;

-- "hoje, 9h" · "amanhã, 9h" · "quinta, 14:30"
create function private.quando_perto(t timestamptz) returns text
language sql stable set search_path = '' as $$
  select case (t at time zone 'America/Sao_Paulo')::date
              - (now() at time zone 'America/Sao_Paulo')::date
           when 0 then 'hoje' when 1 then 'amanhã'
           else private.dia_longo(t) end || ', ' ||
    case when extract(minute from t) = 0
      then extract(hour from t at time zone 'America/Sao_Paulo')::int || 'h'
      else to_char(t at time zone 'America/Sao_Paulo', 'FMHH24:MI') end
$$;

create function private.mais_dias_uteis(t timestamptz, n int) returns timestamptz
language plpgsql stable set search_path = '' as $$
begin
  for i in 1..n loop
    t := private.mais_um_dia_util(t);
  end loop;
  return t;
end $$;

-- RN-213: o período ainda tem alguma hora cheia pela frente?
create function private.periodo_livre(d date, p text) returns boolean
language sql stable set search_path = '' as $$
  select greatest(private.no_dia(d, private.periodo_inicio(p)),
                  date_trunc('hour', now()) + interval '1 hour')
         < private.no_dia(d, private.periodo_fim(p))
$$;

-- RN-213: [{"dia": "2026-12-23", "periodo": "manha"}]: de 1 a 21, nos
-- próximos 7 dias, sem repetir e sem os que já passaram. Devolve em ordem.
create function private.horarios_certos(p jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  hoje date := (now() at time zone 'America/Sao_Paulo')::date;
  h jsonb;
  d date;
  r jsonb;
begin
  if jsonb_typeof(p) is distinct from 'array'
     or jsonb_array_length(p) not between 1 and 21 then
    raise exception 'horarios_invalidos';
  end if;
  for h in select * from jsonb_array_elements(p) loop
    begin
      d := (h->>'dia')::date;
    exception when others then
      raise exception 'horarios_invalidos';
    end;
    if d is null or d < hoje or d > hoje + 6
       or private.periodo_inicio(h->>'periodo') is null
       or not private.periodo_livre(d, h->>'periodo') then
      raise exception 'horarios_invalidos';
    end if;
  end loop;
  select jsonb_agg(jsonb_build_object('dia', x.d, 'periodo', x.p)
                   order by x.d, private.periodo_inicio(x.p))
    into r
    from (select distinct (e->>'dia')::date as d, e->>'periodo' as p
          from jsonb_array_elements(p) e) x;
  if jsonb_array_length(r) <> jsonb_array_length(p) then
    raise exception 'horarios_invalidos';
  end if;
  return r;
end $$;

-- A hora escolhida é cheia, futura e está num período oferecido?
create function private.hora_oferecida(p_horarios jsonb, t timestamptz)
returns boolean
language sql stable set search_path = '' as $$
  select t is not null and t > now() and date_trunc('hour', t) = t
    and exists (
      select 1 from jsonb_array_elements(p_horarios) h
      where t >= private.no_dia((h->>'dia')::date, private.periodo_inicio(h->>'periodo'))
        and t < private.no_dia((h->>'dia')::date, private.periodo_fim(h->>'periodo')))
$$;

-- Fotos já enviadas ao Storage por quem está pedindo. A data e a hora são
-- as do servidor (RN-184), não as do celular.
create function private.fotos_certas(p_pedido uuid, p jsonb, p_max int)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  c text;
  r jsonb := '[]'::jsonb;
  quando timestamptz;
begin
  if jsonb_typeof(coalesce(p, '[]'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p, '[]'::jsonb)) > p_max then
    raise exception 'fotos_invalidas';
  end if;
  for c in select * from jsonb_array_elements_text(coalesce(p, '[]'::jsonb)) loop
    select o.created_at into quando from storage.objects o
      where o.bucket_id = 'retornos' and o.name = c
        and o.owner_id = (select auth.uid())::text
        and split_part(c, '/', 1) = p_pedido::text;
    if not found then
      raise exception 'fotos_invalidas';
    end if;
    r := r || jsonb_build_object('caminho', c, 'em', quando);
  end loop;
  return r;
end $$;

-- RN-188: o valor retido (primeiras 24 horas) ou os repasses presos do
-- profissional cobrem o serviço? Na dúvida, não: nunca prometer dinheiro
-- que não é certo.
create function private.retorno_cobre(r public.retornos) returns boolean
language sql stable security definer set search_path = '' as $$
  select r.retido or (r.valor_centavos > 0 and coalesce((
    select sum(p.total_centavos - p.comissao_centavos)
      from public.pagamentos p
      where p.profissional_id = r.profissional_id and p.situacao = 'preso'), 0)
    >= r.valor_centavos - coalesce((
      select max(p.comissao_centavos) from public.pagamentos p
      where p.pedido_id = r.pedido_id), 0))
$$;

create function private.novo_evento(
  p_retorno uuid, p_tipo text, p_autor uuid, p_dados jsonb default '{}'
) returns void
language sql security definer set search_path = '' as $$
  insert into public.eventos_retorno (retorno_id, tipo, autor_id, dados)
    values (p_retorno, p_tipo, p_autor, p_dados)
$$;

-- RN-217: "Voltou e resolveu": 1 "Ficou" em 90 dias e nenhuma falta.
create function private.voltou_e_resolveu(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.retornos r
      where r.profissional_id = p and r.fim = 'ficou'
        and r.terminado_em > now() - interval '90 days')
    and not exists (select 1 from public.faltas_retorno f
      where f.profissional_id = p and f.anulada_em is null
        and f.em > now() - interval '90 days')
$$;

-- ---------------------------------------------------------------------
-- 4. Avisos no celular (RN-367). O código da porta nunca vai aqui.
-- ---------------------------------------------------------------------
create function private.avisar_retorno(r public.retornos, p_evento text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  pro text := private.com_artigo(r.profissional_id);
  cli text := private.com_artigo(r.cliente_id);
  valor text := private.reais_curto(r.valor_centavos);
  volta text := private.quando_perto(r.marcado_para);
  ate text := private.quando_perto(r.prazo);
  rua text := coalesce((select e.rua from public.enderecos_do_pedido e
                        where e.pedido_id = r.pedido_id), '');
  profissao text := (select lower(d.profissao) from public.pedidos d
                     where d.id = r.pedido_id);
  livre text := valor || ' liberados e nenhuma falta.';
  c1 text; c2 text;   -- cliente: título e texto
  p1 text; p2 text;   -- profissional
begin
  case p_evento
    when 'pediu' then
      p1 := cli || ' pediu um retorno';
      p2 := 'Marque o horário até ' || ate || '.';
    when 'pediu_dinheiro' then
      p1 := cli || ' quer o dinheiro de volta';
      p2 := 'Responda até ' || ate || '.';
    when 'mandou_horarios' then
      c1 := pro || ' mandou outros horários';
      c2 := 'Responda até ' || ate || '.';
    when 'voltar_outro_dia' then
      c1 := pro || ' precisa voltar';
      c2 := 'Escolha um horário até ' || ate || '.';
    when 'marcou_profissional', 'manteve_profissional', 'vespera_cliente' then
      c1 := pro || ' volta ' || volta;
      c2 := 'Sem custo. A gente te lembra antes.';
    when 'marcou_cliente', 'manteve_cliente', 'vespera_profissional' then
      p1 := 'Você volta ' || volta;
      p2 := rua || '.';
    when 'uma_hora' then
      c1 := pro || ' volta ' || volta;
      c2 := 'A gente te avisa quando sair.';
      p1 := 'Você volta ' || volta;
      p2 := rua || '.';
    when 'pediu_mudar_cliente' then
      p1 := cli || ' pediu para mudar';
      p2 := 'Até você responder, vale ' || volta || '.';
    when 'pediu_mudar_profissional' then
      c1 := pro || ' pediu para mudar';
      c2 := 'Até você responder, vale ' || volta || '.';
    when 'saiu' then
      c1 := pro || ' está a caminho';
      c2 := 'Acompanhe pelo app.';
    when 'chegou' then
      c1 := pro || ' chegou';
      c2 := 'Toque para ver o código da porta.';
    when 'atrasou' then
      c1 := case when pro like 'A %' then pro || ' está atrasada'
                 when pro like 'O %' then pro || ' está atrasado'
                 else pro || ' vai se atrasar' end;
      c2 := 'Era às ' || split_part(volta, ', ', 2) || '.';
      p1 := 'Era para ser às ' || split_part(volta, ', ', 2);
      p2 := cli || ' está esperando.';
    when 'terminou' then
      c1 := 'Ficou bom agora?';
      c2 := pro || ' terminou. Dá uma olhada e responde.';
    when 'ficou' then
      p1 := cli || ' disse que ficou bom'; p2 := livre;
    when 'ainda_nao' then
      p1 := 'Agora o Tatu decide';
      p2 := cli || ' disse que ainda não ficou bom.';
    when 'explicou' then
      c1 := 'Agora o Tatu decide';
      c2 := pro || ' acha que o serviço está certo.';
    when 'cancelou' then
      p1 := cli || ' cancelou o retorno'; p2 := livre;
    when 'sem_resposta' then
      c1 := 'Resolvido';
      c2 := 'Se ainda não ficou bom, peça revisão em até 7 dias.';
      p1 := 'Resolvido'; p2 := livre;
    when 'nao_escolheu' then
      c1 := 'O retorno foi encerrado';
      c2 := 'Você não escolheu um horário. Foi engano? Peça revisão em até 7 dias.';
      p1 := 'O retorno foi encerrado';
      p2 := cli || ' não escolheu um horário. ' || livre;
    when 'ausente' then
      c1 := pro || ' foi e não te achou';
      c2 := 'O retorno foi encerrado. Foi engano? Peça revisão em até 7 dias.';
    when 'nao_respondeu', 'nao_veio', 'suspenso', 'sem_horario', 'devolveu',
         'decidiu' then
      -- Para o cliente: só promete o que o dinheiro cobre (RN-188).
      if r.dinheiro_para = 'profissional' then
        c1 := 'O serviço está certo';
        c2 := 'Vimos as fotos e não achamos defeito.';
        p1 := c1; p2 := livre;
      elsif r.dinheiro_para = 'tatu_paga' then
        c1 := 'O Tatu paga outro ' || profissao;
        c2 := 'Chame outra pessoa e o Tatu paga até ' || valor || '.';
      elsif r.cobre and r.dinheiro_para = 'metade' then
        c1 := private.reais_curto(r.valor_centavos / 2) || ' voltam para você';
        c2 := 'Dividimos no meio.';
      elsif r.cobre then
        c1 := valor || ' estão voltando';
        c2 := 'O dinheiro volta em até 7 dias.';
      else
        -- Metade sem saldo, ou caso do fluxo antigo: não promete nada.
        c1 := 'Novidade no seu retorno'; c2 := 'Toque para ver.';
      end if;
      if p_evento = 'nao_respondeu' then
        p1 := 'O prazo passou'; p2 := 'Conta 1 falta. Toque para ver.';
      elsif p_evento = 'nao_veio' then
        p1 := 'Você não foi ao retorno'; p2 := 'Conta 1 falta. Toque para ver.';
      elsif p_evento = 'sem_horario' then
        p1 := 'Não deu horário para os dois'; p2 := 'Você não leva falta.';
      elsif p_evento = 'decidiu' and r.dinheiro_para <> 'profissional' then
        p1 := 'O Tatu decidiu'; p2 := 'Toque para ver.';
      end if;
    when 'lembrete_cliente' then
      c1 := case r.situacao when 'conferindo' then 'Ficou bom agora?'
                 else 'Escolha um horário' end;
      c2 := 'Responda até ' || ate || '.';
    when 'lembrete_profissional' then
      p1 := cli || case r.situacao when 'dinheiro_pedido'
                     then ' quer o dinheiro de volta'
                     else ' pediu um retorno' end;
      p2 := 'Responda até ' || ate || '.';
    else
      return;
  end case;
  if c1 is not null then
    update public.retornos set aviso_cliente
        = jsonb_build_object('titulo', c1, 'em', clock_timestamp())
      where id = r.id;
    perform private.avisar(r.cliente_id, 'cliente', 'retorno', c1, c2,
      jsonb_build_object('tela', 'retorno', 'pedido', r.pedido_id));
  end if;
  if p1 is not null then
    update public.retornos set aviso_profissional
        = jsonb_build_object('titulo', p1, 'em', clock_timestamp())
      where id = r.id;
    perform private.avisar(r.profissional_id, 'profissional', 'retorno', p1, p2,
      jsonb_build_object('tela', 'retorno', 'pedido', r.pedido_id));
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 5. O motor
-- ---------------------------------------------------------------------

-- Grava a linha inteira e soma 1 na versão (RN-368).
create function private.gravar_retorno(r public.retornos) returns public.retornos
language plpgsql security definer set search_path = '' as $$
begin
  r.versao := r.versao + 1;
  update public.retornos set
      versao = r.versao, situacao = r.situacao, prazo = r.prazo,
      horarios = r.horarios, horarios_profissional = r.horarios_profissional,
      volta_extra = r.volta_extra, mudanca = r.mudanca,
      remarcou_cliente = r.remarcou_cliente,
      remarcou_profissional = r.remarcou_profissional,
      marcado_para = r.marcado_para, marcado_em = r.marcado_em,
      codigo = r.codigo, codigo_erros = r.codigo_erros,
      atrasado_em = r.atrasado_em, vai_esperar = r.vai_esperar,
      saiu_em = r.saiu_em, chegou_em = r.chegou_em,
      iniciado_em = r.iniciado_em, terminou_em = r.terminou_em,
      foto_pronto = r.foto_pronto, explicacao = r.explicacao,
      fotos_explicacao = r.fotos_explicacao, mediacao_desde = r.mediacao_desde,
      dinheiro_pedido_em = r.dinheiro_pedido_em,
      fim = r.fim, terminado_em = r.terminado_em, contou_falta = r.contou_falta,
      decisao = r.decisao, decidido_em = r.decidido_em,
      decidido_por = r.decidido_por,
      dinheiro_para = r.dinheiro_para, dinheiro_em = r.dinheiro_em,
      cobre = r.cobre, antes = r.antes, desfazer_ate = r.desfazer_ate,
      desfazer_por = r.desfazer_por, aviso_guardado = r.aviso_guardado
    where id = r.id;
  return r;
end $$;

-- Termina. [p_auto]: resolução automática (RN-188), que vira "o Tatu paga
-- outro" quando o dinheiro não cobre.
create function private.terminar_retorno(
  r public.retornos, p_situacao text, p_fim text, p_para text,
  p_falta boolean default false, p_auto boolean default false
) returns public.retornos
language plpgsql stable security definer set search_path = '' as $$
begin
  r.cobre := private.retorno_cobre(r);
  r.situacao := case when p_auto and not r.cobre then 'tatu_paga' else p_situacao end;
  r.dinheiro_para := case when p_auto and not r.cobre then 'tatu_paga' else p_para end;
  r.fim := p_fim;
  r.contou_falta := p_falta;
  r.terminado_em := now();
  r.prazo := null;
  r.mudanca := null;
  return r;
end $$;

-- Passou o tempo do "Desfazer" (ou não havia): vale o dinheiro, a falta e
-- o aviso.
create function private.valer_retorno(p_retorno uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos;
begin
  update public.retornos set
      dinheiro_em = case when dinheiro_para is not null
                         then coalesce(dinheiro_em, now()) end,
      antes = null, desfazer_ate = null, desfazer_por = null
    where id = p_retorno returning * into r;
  if r.contou_falta and r.terminado_em is not null then
    insert into public.faltas_retorno (retorno_id, profissional_id, motivo)
      values (r.id, r.profissional_id, r.fim)
      on conflict (retorno_id) do nothing;
  end if;
  -- RN-31/RN-207: "Algo errado" antes de confirmar: o serviço só vai para
  -- Concluídos quando o retorno termina.
  if r.terminado_em is not null then
    update public.pedidos set situacao = 'concluido', concluido_em = now()
      where id = r.pedido_id and situacao = 'aguardando_confirmacao';
  end if;
  if r.aviso_guardado is not null then
    update public.retornos set aviso_guardado = null where id = r.id;
    perform private.avisar_retorno(r, r.aviso_guardado);
  end if;
end $$;

-- O que venceu só pelo tempo. Roda antes de cada leitura e ação e a cada
-- 10 segundos pelo pg_cron.
create function private.conferir_retorno(p_retorno uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos;
  evento text;
begin
  select * into r from public.retornos where id = p_retorno for update;
  if r.id is null then
    return;
  end if;
  if r.antes is not null then
    if r.desfazer_ate > now() then
      return;
    end if;
    perform private.valer_retorno(r.id);
    select * into r from public.retornos where id = p_retorno;
  end if;

  if r.situacao in ('aguardando', 'dinheiro_pedido') and r.prazo <= now() then
    r := private.terminar_retorno(r, 'devolvido', 'nao_respondeu', 'cliente', true, true);
    evento := 'nao_respondeu';
  elsif r.situacao = 'escolhendo' and r.prazo <= now() then
    r := private.terminar_retorno(r, 'encerrado', 'nao_escolheu', 'profissional');
    evento := 'nao_escolheu';
  elsif r.situacao = 'conferindo' and r.prazo <= now() then
    r := private.terminar_retorno(r, 'resolvido', 'sem_resposta', 'profissional');
    evento := 'sem_resposta';
  elsif r.situacao in ('marcado', 'a_caminho') and r.marcado_para
        + make_interval(mins => private.config('retorno_nao_veio_minutos', 120)) <= now() then
    r := private.terminar_retorno(r, 'devolvido', 'nao_veio', 'cliente', true, true);
    evento := 'nao_veio';
  elsif r.situacao = 'marcado' and r.atrasado_em is null and r.marcado_para
        + make_interval(mins => private.config('retorno_atraso_minutos', 30)) <= now() then
    r.atrasado_em := now();
    evento := 'atrasou';
  end if;
  if evento is null then
    return;
  end if;
  r.aviso_guardado := evento;
  r := private.gravar_retorno(r);
  perform private.novo_evento(r.id, evento, null);
  perform private.valer_retorno(r.id);
end $$;

-- RN-215: véspera e 1 hora antes (os dois); 24 e 4 horas antes do prazo
-- (quem tem de responder). Um de cada; o que venceu enquanto não havia o
-- que lembrar (ex.: marcado para daqui a 2 horas) não sai atrasado.
create function private.lembrar_retorno(p_retorno uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos;
  chave text;
  lista text[] := '{}';
  h int;
begin
  select * into r from public.retornos where id = p_retorno for update;
  if r.situacao = 'marcado' then
    if now() >= r.marcado_para - interval '24 hours'
       and now() < r.marcado_para - interval '1 hour'
       and r.marcado_em <= r.marcado_para - interval '24 hours' then
      lista := lista || array['vespera_cliente', 'vespera_profissional'];
    elsif now() >= r.marcado_para - interval '1 hour' and now() < r.marcado_para
       and r.marcado_em <= r.marcado_para - interval '1 hour' then
      lista := lista || 'uma_hora'::text;
    end if;
  elsif r.prazo > now() and r.antes is null
        and r.situacao in ('aguardando', 'dinheiro_pedido', 'escolhendo', 'conferindo') then
    foreach h in array array[4, 24] loop
      if now() >= r.prazo - make_interval(hours => h) then
        lista := lista || (case when r.situacao in ('aguardando', 'dinheiro_pedido')
          then 'lembrete_profissional' else 'lembrete_cliente' end || ':' || h);
        exit;
      end if;
    end loop;
  end if;
  foreach chave in array lista loop
    if not (chave || '@' || extract(epoch from coalesce(r.prazo, r.marcado_para))::bigint)
           = any (r.lembretes) then
      update public.retornos set lembretes = lembretes ||
          (chave || '@' || extract(epoch from coalesce(r.prazo, r.marcado_para))::bigint)
        where id = r.id;
      perform private.avisar_retorno(r, split_part(chave, ':', 1));
    end if;
  end loop;
end $$;

create function private.vigiar_retornos() returns void
language plpgsql security definer set search_path = '' as $$
declare
  x uuid;
begin
  for x in select id from public.retornos
           where antes is not null or terminado_em is null
           for update skip locked
  loop
    begin
      perform private.conferir_retorno(x);
      perform private.lembrar_retorno(x);
    exception when others then
      -- Um retorno com problema não para os outros.
      raise warning 'retorno %: %', x, sqlerrm;
    end;
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- 6. Leitura
-- ---------------------------------------------------------------------
-- RN-198: só quem a decisão automática prejudica, uma vez, em 7 dias.
create function private.posso_pedir_revisao(r public.retornos, eu uuid)
returns boolean
language sql stable set search_path = '' as $$
  select coalesce(r.terminado_em is not null and r.antes is null
    and r.revisao_pedida_em is null
    and r.terminado_em > now()
      - make_interval(days => private.config('retorno_revisao_dias', 7))
    and case when eu = r.profissional_id
          then r.fim in ('nao_respondeu', 'nao_veio', 'suspenso', 'sem_horario')
        when eu = r.cliente_id
          then r.fim in ('nao_escolheu', 'sem_resposta', 'ausente')
        else false end, false)
$$;

create function private.retorno_json(r public.retornos, eu uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', r.id, 'pedido_id', r.pedido_id, 'versao', r.versao,
    'agora', now(),
    'sou_cliente', r.cliente_id = eu,
    'situacao', r.situacao, 'prazo', r.prazo, 'fim', r.fim,
    'terminado_em', r.terminado_em, 'contou_falta', r.contou_falta,
    'profissao', d.profissao, 'descricao_servico', d.descricao,
    'anexos_servico', case when r.cliente_id = eu then coalesce(d.anexos, '[]'::jsonb) end,
    'concluido_em', d.concluido_em,
    'outro_id', o.id,
    'outro_nome', case when r.cliente_id = eu then coalesce(o.nome, '')
                       else private.nome_curto(o.nome) end,
    'outro_genero', o.genero, 'outro_foto', o.foto_url, 'outro_avatar', o.avatar,
    'valor_centavos', r.valor_centavos, 'retido', r.retido,
    'cobre', coalesce(r.cobre, private.retorno_cobre(r)),
    'dinheiro_para', r.dinheiro_para,
    'motivo', r.motivo, 'descricao', r.descricao, 'fotos', r.fotos,
    'pedido_em', r.pedido_em,
    'horarios', r.horarios, 'horarios_profissional', r.horarios_profissional,
    'volta_extra', r.volta_extra,
    'marcado_para', r.marcado_para, 'mudanca', r.mudanca,
    'posso_mudar', r.situacao = 'marcado' and r.mudanca is null
      and not case when r.cliente_id = eu then r.remarcou_cliente
                   else r.remarcou_profissional end,
    'sair_desde', r.marcado_para
      - make_interval(mins => private.config('retorno_sair_minutos', 120)),
    'atrasado', r.atrasado_em is not null and r.situacao = 'marcado',
    'vai_esperar', r.vai_esperar,
    'saiu_em', r.saiu_em, 'chegou_em', r.chegou_em,
    'espera_ate', r.chegou_em
      + make_interval(mins => private.config('retorno_espera_minutos', 10)),
    'iniciado_em', r.iniciado_em, 'terminou_em', r.terminou_em)
  || jsonb_build_object(
    -- RN-39: só o cliente recebe o código, e só de "a caminho" à porta.
    'codigo', case when r.cliente_id = eu
      and r.situacao in ('a_caminho', 'no_local') then r.codigo end,
    'codigo_bloqueado', r.codigo_erros >= 3 and r.situacao = 'no_local',
    -- O endereço, só para quem vai (RN-28).
    'endereco', case when r.profissional_id = eu
      and r.situacao in ('marcado', 'a_caminho', 'no_local', 'arrumando')
      then (select jsonb_build_object('rua', e.rua, 'complemento', e.complemento,
                                      'cidade', e.cidade)
            from public.enderecos_do_pedido e where e.pedido_id = r.pedido_id) end,
    'foto_pronto', r.foto_pronto,
    'explicacao', r.explicacao, 'fotos_explicacao', r.fotos_explicacao,
    'fotos_agora', r.fotos_agora,
    'aviso', case when r.cliente_id = eu then r.aviso_cliente
                  else r.aviso_profissional end,
    'decisao', r.decisao, 'decidido_em', r.decidido_em,
    'desfazer_ate', case when r.desfazer_por = eu and r.desfazer_ate > now()
      then r.desfazer_ate end,
    'pode_pedir_revisao', private.posso_pedir_revisao(r, eu),
    'revisao_prazo', r.revisao_prazo, 'revisao_feita_em', r.revisao_feita_em,
    -- RN-41: mudar a nota por mais 7 dias.
    'nota_ate', case when r.cliente_id = eu and r.situacao = 'resolvido'
      then r.terminado_em + interval '7 days' end,
    'nota', case when r.cliente_id = eu then (select a.nota from public.avaliacoes a
      where a.pedido_id = r.pedido_id and a.autor_id = eu) end,
    'selo_voltou', r.fim = 'ficou' and private.voltou_e_resolveu(r.profissional_id),
    'eventos', coalesce((select jsonb_agg(jsonb_build_object(
        'tipo', v.tipo, 'em', v.em, 'meu', v.autor_id = eu,
        'do_tatu', v.autor_id is null, 'dados', v.dados) order by v.em, v.id)
      from public.eventos_retorno v
      where v.retorno_id = r.id and v.desfeito_em is null), '[]'::jsonb))
  from public.pedidos d, public.pessoas o
  where d.id = r.pedido_id
    and o.id = case when r.cliente_id = eu then r.profissional_id else r.cliente_id end
$$;

-- Os retornos da pessoa, como cliente e como profissional.
create function public.ver_retornos() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  x uuid;
begin
  for x in select id from public.retornos
           where eu in (cliente_id, profissional_id)
             and (antes is not null or terminado_em is null)
           order by id
  loop
    perform private.conferir_retorno(x);
  end loop;
  return coalesce((
    select jsonb_agg(private.retorno_json(r, eu) order by r.pedido_em)
      from public.retornos r where eu in (r.cliente_id, r.profissional_id)),
    '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------
-- 7. Pedir (RN-262, RN-366)
-- ---------------------------------------------------------------------
create function public.pedir_retorno(
  p_pedido uuid, p_motivo text, p_descricao text, p_fotos jsonb,
  p_horarios jsonb, p_dinheiro boolean
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  d public.pedidos;
  r public.retornos;
  valor int;
begin
  select * into d from public.pedidos where id = p_pedido for update;
  if d.id is null or d.cliente_id is distinct from eu
     or d.profissional_id is null
     or d.situacao not in ('concluido', 'aguardando_confirmacao') then
    raise exception 'pedido_nao_encontrado';
  end if;
  -- RN-195: à distância tem outro caminho, ainda sem telas.
  if d.modo <> 'local' then
    raise exception 'so_no_local';
  end if;
  if exists (select 1 from public.retornos where pedido_id = p_pedido) then
    raise exception 'retorno_ja_pedido';                       -- RN-184
  end if;
  -- RN-183: 90 dias no máximo (o app mostra o prazo de cada profissão).
  if d.concluido_em < now() - interval '90 days' then
    raise exception 'prazo_passou';
  end if;
  if p_motivo is null or p_motivo not in (
      'Ficou mal feito', 'Não terminou o serviço',
      'Cobrou diferente do combinado', 'Outro motivo') then
    raise exception 'motivo_invalido';
  end if;
  if char_length(trim(coalesce(p_descricao, ''))) > 1000 then
    raise exception 'texto_longo';
  end if;
  select x.servico_centavos into valor from public.propostas x
    where x.pedido_id = d.id and x.situacao = 'confirmada'
    order by x.criada_em desc limit 1;
  insert into public.retornos (
    pedido_id, cliente_id, profissional_id, descricao, motivo, fotos,
    retido, valor_centavos, situacao, horarios, dinheiro_pedido_em, prazo)
  values (d.id, d.cliente_id, d.profissional_id,
    nullif(trim(coalesce(p_descricao, '')), ''), p_motivo,
    private.fotos_certas(d.id, p_fotos, 10),
    d.concluido_em is null or now() < d.concluido_em + interval '24 hours',
    coalesce(valor, 0),
    case when p_dinheiro then 'dinheiro_pedido' else 'aguardando' end,
    case when p_dinheiro then '[]'::jsonb
         else private.horarios_certos(p_horarios) end,
    case when p_dinheiro then now() end,
    now() + make_interval(hours => private.config('retorno_resposta_horas', 48)))
  returning * into r;
  perform private.novo_evento(r.id,
    case when p_dinheiro then 'pediu_dinheiro' else 'pediu' end, eu);
  if (select situacao from public.pessoas where id = r.profissional_id)
     in ('suspensa', 'banida') then
    perform private.retorno_do_suspenso(r.id);                 -- RN-235
  else
    perform private.avisar_retorno(r,
      case when p_dinheiro then 'pediu_dinheiro' else 'pediu' end);
  end if;
  select * into r from public.retornos where id = r.id;
  return private.retorno_json(r, eu);
end $$;

-- RN-235: suspenso ou banido: resolução automática na hora. O que já foi
-- feito (conferindo) ou está com o Tatu segue.
create function private.retorno_do_suspenso(p_retorno uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos;
begin
  select * into r from public.retornos where id = p_retorno for update;
  if r.situacao not in ('aguardando', 'dinheiro_pedido', 'escolhendo',
                        'marcado', 'a_caminho', 'no_local', 'arrumando') then
    return;
  end if;
  r.antes := null;
  r := private.terminar_retorno(r, 'devolvido', 'suspenso', 'cliente', true, true);
  r.aviso_guardado := 'suspenso';
  r := private.gravar_retorno(r);
  perform private.novo_evento(r.id, 'suspenso', null);
  perform private.valer_retorno(r.id);
end $$;

create function private.ao_suspender() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  x uuid;
begin
  for x in select id from public.retornos
           where profissional_id = new.id and terminado_em is null loop
    perform private.retorno_do_suspenso(x);
  end loop;
  return null;
end $$;
create trigger retornos_do_suspenso after update of situacao on public.pessoas
  for each row when (new.situacao in ('suspensa', 'banida')
                     and old.situacao is distinct from new.situacao)
  execute function private.ao_suspender();

-- ---------------------------------------------------------------------
-- 8. Agir: uma função só. [p_versao] é a que a pessoa estava vendo: se o
--    retorno mudou, nada acontece e o app atualiza (RN-368).
-- ---------------------------------------------------------------------
create function public.agir_no_retorno(
  p_retorno uuid, p_acao text, p_versao int, p_dados jsonb default '{}'
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  r public.retornos;
  velho jsonb;
  cliente boolean;
  st text;
  evento text;               -- o que fica em "O que aconteceu"
  aviso text;                -- o que o outro recebe
  desfaz boolean := false;
  quando timestamptz;
  novas jsonb;
  dados jsonb := '{}'::jsonb;
  horas_escolha interval := make_interval(hours => private.config('retorno_escolha_horas', 48));
begin
  if not exists (select 1 from public.retornos
                 where id = p_retorno and eu in (cliente_id, profissional_id)) then
    raise exception 'retorno_nao_encontrado';
  end if;
  perform private.conferir_retorno(p_retorno);
  select * into r from public.retornos where id = p_retorno for update;
  if r.versao is distinct from p_versao then
    raise exception 'retorno_mudou';
  end if;
  cliente := r.cliente_id = eu;
  st := r.situacao;

  -- "Desfazer" (RN-366): só quem fez, só no tempo.
  if p_acao = 'desfazer' then
    if r.antes is null or r.desfazer_por is distinct from eu
       or r.desfazer_ate <= now() then
      raise exception 'tempo_passou';
    end if;
    velho := r.antes;
    r.situacao := velho->>'situacao';
    r.prazo := (velho->>'prazo')::timestamptz;
    r.marcado_para := (velho->>'marcado_para')::timestamptz;
    r.marcado_em := (velho->>'marcado_em')::timestamptz;
    r.atrasado_em := (velho->>'atrasado_em')::timestamptz;
    r.dinheiro_pedido_em := (velho->>'dinheiro_pedido_em')::timestamptz;
    r.mudanca := nullif(velho->'mudanca', 'null'::jsonb);
    r.fim := null; r.terminado_em := null; r.cobre := null;
    r.dinheiro_para := null; r.contou_falta := false;
    r.antes := null; r.desfazer_ate := null; r.desfazer_por := null;
    r.aviso_guardado := null;
    r := private.gravar_retorno(r);
    update public.eventos_retorno set desfeito_em = now()
      where id = (velho->>'evento')::bigint;
    return private.retorno_json(r, eu);
  end if;

  -- O outro lado agiu dentro do tempo do "Desfazer": passa a valer.
  if r.antes is not null then
    perform private.valer_retorno(r.id);
    select * into r from public.retornos where id = p_retorno;
  end if;
  velho := jsonb_build_object('situacao', r.situacao, 'prazo', r.prazo,
    'marcado_para', r.marcado_para, 'marcado_em', r.marcado_em,
    'atrasado_em', r.atrasado_em, 'dinheiro_pedido_em', r.dinheiro_pedido_em,
    'mudanca', r.mudanca);

  if p_acao = 'marcar' then
    -- RN-263/RN-264: escolheu a hora = marcado, num passo só.
    quando := (p_dados->>'quando')::timestamptz;
    if not ((not cliente and st = 'aguardando'
             and private.hora_oferecida(r.horarios, quando))
         or (cliente and st = 'escolhendo'
             and private.hora_oferecida(r.horarios_profissional, quando))) then
      raise exception 'horario_invalido';
    end if;
    r.situacao := 'marcado'; r.prazo := null;
    r.marcado_para := quando; r.marcado_em := now();
    r.codigo := lpad(floor(random() * 10000)::int::text, 4, '0');
    r.codigo_erros := 0; r.atrasado_em := null; r.vai_esperar := false;
    r.saiu_em := null; r.chegou_em := null; r.iniciado_em := null;
    evento := 'marcou'; dados := jsonb_build_object('quando', quando);
    aviso := case when cliente then 'marcou_cliente' else 'marcou_profissional' end;

  elsif p_acao = 'mandar_horarios' and not cliente and st = 'aguardando' then
    r.horarios_profissional := private.horarios_certos(p_dados->'horarios');
    r.situacao := 'escolhendo'; r.prazo := now() + horas_escolha;
    evento := 'mandou_horarios'; aviso := evento;

  elsif p_acao = 'voltar_outro_dia' and not cliente and st = 'arrumando'
        and not r.volta_extra then                             -- RN-365
    r.horarios_profissional := private.horarios_certos(p_dados->'horarios');
    r.volta_extra := true; r.marcado_para := null; r.mudanca := null;
    r.situacao := 'escolhendo'; r.prazo := now() + horas_escolha;
    evento := 'voltar_outro_dia'; aviso := evento;

  elsif p_acao = 'nenhum_serve' and cliente and st = 'escolhendo' then
    -- "Nenhum serve, quero meu dinheiro": sem falta.
    r := private.terminar_retorno(r, 'devolvido', 'sem_horario', 'cliente', false, true);
    evento := 'sem_horario'; aviso := evento; desfaz := true;

  elsif p_acao = 'devolver' and not cliente
        and st in ('aguardando', 'dinheiro_pedido', 'marcado') then
    -- Sem saldo, o Tatu paga outro (RN-188).
    r := private.terminar_retorno(r, 'devolvido', 'devolveu', 'cliente', false, true);
    evento := 'devolveu'; aviso := evento; desfaz := true;

  elsif p_acao = 'servico_certo' and not cliente
        and st in ('aguardando', 'dinheiro_pedido') then       -- RN-267
    if char_length(trim(coalesce(p_dados->>'texto', ''))) not between 1 and 1000 then
      raise exception 'texto_obrigatorio';
    end if;
    r.explicacao := trim(p_dados->>'texto');
    r.fotos_explicacao := private.fotos_certas(r.pedido_id, p_dados->'fotos', 3);
    r.situacao := 'tatu_decide'; r.mediacao_desde := now();
    r.prazo := private.mais_dias_uteis(now(), 3);
    evento := 'explicou'; aviso := evento;

  elsif p_acao = 'quero_dinheiro' and cliente and st = 'marcado'
        and r.atrasado_em is not null then
    -- RN-364: atrasou e o cliente não quer mais esperar: não veio.
    r := private.terminar_retorno(r, 'devolvido', 'nao_veio', 'cliente', true, true);
    evento := 'nao_veio'; aviso := evento; desfaz := true;

  elsif p_acao = 'quero_dinheiro' and cliente
        and st in ('aguardando', 'marcado') then               -- RN-366
    r.situacao := 'dinheiro_pedido'; r.dinheiro_pedido_em := now();
    r.marcado_para := null; r.mudanca := null;
    r.prazo := now() + make_interval(hours => private.config('retorno_resposta_horas', 48));
    evento := 'pediu_dinheiro'; aviso := evento; desfaz := true;

  elsif p_acao = 'cancelar' and cliente
        and st in ('aguardando', 'dinheiro_pedido', 'escolhendo', 'marcado') then
    r := private.terminar_retorno(r, 'cancelado', 'cancelou', 'profissional');
    evento := 'cancelou'; aviso := evento; desfaz := true;

  elsif p_acao = 'pedir_mudar' and st = 'marcado' and r.mudanca is null
        and not (case when cliente then r.remarcou_cliente
                      else r.remarcou_profissional end) then   -- RN-214
    r.mudanca := jsonb_build_object('do_cliente', cliente, 'resposta', false,
      'horarios', private.horarios_certos(p_dados->'horarios'));
    if cliente then r.remarcou_cliente := true;
    else r.remarcou_profissional := true; end if;
    evento := 'pediu_mudar';
    aviso := case when cliente then 'pediu_mudar_cliente' else 'pediu_mudar_profissional' end;

  elsif p_acao in ('mudar', 'manter', 'mudar_outros') and st = 'marcado'
        and r.mudanca is not null
        and (r.mudanca->>'do_cliente')::boolean <> cliente then
    if p_acao = 'mudar' then
      quando := (p_dados->>'quando')::timestamptz;
      if not private.hora_oferecida(r.mudanca->'horarios', quando) then
        raise exception 'horario_invalido';
      end if;
      r.marcado_para := quando; r.marcado_em := now(); r.mudanca := null;
      r.atrasado_em := null; r.vai_esperar := false;
      evento := 'mudou'; dados := jsonb_build_object('quando', quando);
      aviso := case when cliente then 'marcou_cliente' else 'marcou_profissional' end;
    elsif p_acao = 'manter' and cliente then
      r.mudanca := null;
      evento := 'manteve'; aviso := 'manteve_cliente';
    elsif p_acao = 'mudar_outros' and not cliente then
      -- Nenhum serve para o profissional: ele marca os dele; o cliente
      -- escolhe um ou mantém o antigo. Não gasta a vez dele.
      r.mudanca := jsonb_build_object('do_cliente', false, 'resposta', true,
        'horarios', private.horarios_certos(p_dados->'horarios'));
      evento := 'mandou_horarios'; aviso := 'pediu_mudar_profissional';
    end if;

  elsif p_acao = 'vou_esperar' and cliente and st = 'marcado'
        and r.atrasado_em is not null then
    r.vai_esperar := true;
    evento := 'vai_esperar';

  elsif p_acao = 'a_caminho' and not cliente and st = 'marcado' then
    if now() < r.marcado_para
         - make_interval(mins => private.config('retorno_sair_minutos', 120)) then
      raise exception 'cedo_demais';
    end if;
    r.situacao := 'a_caminho'; r.saiu_em := now(); r.mudanca := null;
    evento := 'saiu'; aviso := evento;

  elsif p_acao = 'cheguei' and not cliente and st = 'a_caminho' then
    r.situacao := 'no_local'; r.chegou_em := now();
    evento := 'chegou'; aviso := evento;

  elsif p_acao = 'codigo' and not cliente and st = 'no_local' then
    -- RN-39/RN-167: errado 3 vezes, bloqueia. O erro é gravado, por isso
    -- a resposta volta sem exceção.
    if r.codigo_erros >= 3 then
      raise exception 'codigo_bloqueado';
    end if;
    if r.codigo is distinct from p_dados->>'codigo' then
      r.codigo_erros := r.codigo_erros + 1;
      r := private.gravar_retorno(r);
      return private.retorno_json(r, eu) || jsonb_build_object('codigo_errado', true);
    end if;
    r.situacao := 'arrumando'; r.iniciado_em := now();
    evento := 'comecou';

  elsif p_acao = 'ninguem_atende' and not cliente and st = 'no_local' then
    if now() < r.chegou_em
         + make_interval(mins => private.config('retorno_espera_minutos', 10)) then
      raise exception 'cedo_demais';                           -- RN-81
    end if;
    r := private.terminar_retorno(r, 'ausente', 'ausente', 'profissional');
    evento := 'ausente'; aviso := evento;

  elsif p_acao = 'terminei' and not cliente and st = 'arrumando' then
    novas := private.fotos_certas(r.pedido_id, p_dados->'fotos', 1);
    if jsonb_array_length(novas) <> 1 then
      raise exception 'foto_obrigatoria';                      -- RN-40
    end if;
    r.foto_pronto := novas->0; r.terminou_em := now();
    r.situacao := 'conferindo';
    r.prazo := now() + make_interval(hours => private.config('retorno_conferir_horas', 48));
    evento := 'terminou'; aviso := evento;

  elsif p_acao = 'ficou' and cliente and st = 'conferindo' then
    r := private.terminar_retorno(r, 'resolvido', 'ficou', 'profissional');
    evento := 'ficou'; aviso := evento; desfaz := true;

  elsif p_acao = 'ainda_nao' and cliente and st = 'conferindo' then
    r.situacao := 'tatu_decide'; r.mediacao_desde := now();
    r.prazo := private.mais_dias_uteis(now(), 3);
    evento := 'ainda_nao'; aviso := evento;

  elsif p_acao = 'foto_agora' and st = 'tatu_decide' then
    novas := private.fotos_certas(r.pedido_id, p_dados->'fotos', 1);
    if jsonb_array_length(novas) <> 1
       or (select count(*) from jsonb_array_elements(r.fotos_agora) f
           where (f->>'do_cliente')::boolean = cliente) >= 5 then
      raise exception 'fotos_invalidas';
    end if;
    -- Não muda o estado: a versão fica, para não travar o outro lado.
    update public.retornos set fotos_agora = fotos_agora
        || jsonb_build_array(novas->0 || jsonb_build_object('do_cliente', cliente))
      where id = r.id returning * into r;
    return private.retorno_json(r, eu);

  elsif p_acao = 'pedir_revisao' and private.posso_pedir_revisao(r, eu) then
    update public.retornos set revisao_pedida_em = now(),
        revisao_texto = nullif(left(trim(coalesce(p_dados->>'texto', '')), 1000), ''),
        revisao_prazo = private.mais_dias_uteis(now(), 3)
      where id = r.id returning * into r;
    perform private.novo_evento(r.id, 'pediu_revisao', eu);
    return private.retorno_json(r, eu);
  end if;

  if evento is null then
    raise exception 'etapa_invalida';
  end if;
  perform private.novo_evento(r.id, evento, eu, dados);
  r.aviso_guardado := aviso;
  if desfaz then
    r.antes := velho || jsonb_build_object('evento',
      (select max(id) from public.eventos_retorno where retorno_id = r.id));
    r.desfazer_por := eu;
    r.desfazer_ate := now()
      + make_interval(secs => private.config('retorno_desfazer_segundos', 5));
  end if;
  r := private.gravar_retorno(r);
  if not desfaz then
    perform private.valer_retorno(r.id);
  end if;
  select * into r from public.retornos where id = r.id;
  return private.retorno_json(r, eu);
end $$;

-- ---------------------------------------------------------------------
-- 9. Painel do time: a decisão do Tatu e a revisão (RN-191, RN-198,
--    RN-266)
-- ---------------------------------------------------------------------
create function private.retorno_na_fila(r public.retornos) returns boolean
language sql immutable set search_path = '' as $$
  select r.situacao = 'tatu_decide'
    or (r.revisao_pedida_em is not null and r.revisao_feita_em is null)
$$;

-- Caso novo na fila: e-mail ao time (o mesmo avisar-time da Revisão).
create function private.avisar_time_retorno() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
begin
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/avisar-time',
    body := jsonb_build_object('retorno', new.id, 'pessoa_id', new.cliente_id,
      'tipo', case when new.situacao = 'tatu_decide' then 'decisao' else 'revisao' end),
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 10000);
  return new;
end $$;
create trigger avisar_time_retorno after update on public.retornos
  for each row when (private.retorno_na_fila(new) and not private.retorno_na_fila(old))
  execute function private.avisar_time_retorno();

create function public.painel_retornos() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', r.id, 'tipo', case when r.situacao = 'tatu_decide'
        then 'decisao' else 'revisao' end,
      'prazo', coalesce(r.prazo, r.revisao_prazo),
      'profissao', d.profissao, 'motivo', r.motivo, 'fim', r.fim,
      'cliente', private.nome_curto(c.nome),
      'profissional', private.nome_curto(s.nome),
      'valor_centavos', r.valor_centavos)
      order by coalesce(r.prazo, r.revisao_prazo))
    from public.retornos r
    join public.pedidos d on d.id = r.pedido_id
    join public.pessoas c on c.id = r.cliente_id
    join public.pessoas s on s.id = r.profissional_id
    where private.retorno_na_fila(r)), '[]'::jsonb);
end $$;

create function public.painel_retorno(p_retorno uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  r public.retornos;
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  select * into r from public.retornos where id = p_retorno;
  -- Só o que está na fila: a conversa dos outros não abre.
  if r.id is null or not private.retorno_na_fila(r) then
    raise exception 'caso_nao_encontrado';
  end if;
  return (select jsonb_build_object(
      'id', r.id, 'versao', r.versao, 'situacao', r.situacao, 'fim', r.fim,
      'prazo', coalesce(r.prazo, r.revisao_prazo),
      'cliente', private.nome_curto(c.nome),
      'profissional', private.nome_curto(s.nome),
      'profissao', d.profissao, 'descricao_servico', d.descricao,
      'anexos_servico', coalesce(d.anexos, '[]'::jsonb),
      'concluido_em', d.concluido_em, 'valor_centavos', r.valor_centavos,
      -- Conferido agora: é o que a decisão vai usar.
      'cobre', private.retorno_cobre(r),
      'motivo', r.motivo, 'descricao', r.descricao, 'fotos', r.fotos,
      'explicacao', r.explicacao, 'fotos_explicacao', r.fotos_explicacao,
      'foto_pronto', r.foto_pronto, 'fotos_agora', r.fotos_agora,
      'revisao_texto', r.revisao_texto,
      -- RN-266: sem foto do problema, "Não dá para saber" não existe.
      'pode_dividir', jsonb_array_length(r.fotos) > 0,
      'faltas_90_dias', (select count(*) from public.faltas_retorno f
        where f.profissional_id = r.profissional_id and f.anulada_em is null
          and f.em > now() - interval '90 days'),
      'sem_defeito_6_meses', (select count(*) from public.retornos x
        where x.cliente_id = r.cliente_id and x.decisao = 'sem_defeito'
          and x.decidido_em > now() - interval '6 months'),
      'eventos', coalesce((select jsonb_agg(jsonb_build_object(
          'tipo', v.tipo, 'em', v.em, 'dados', v.dados,
          'desfeito', v.desfeito_em is not null,
          'autor', case v.autor_id when r.cliente_id then 'cliente'
                     when r.profissional_id then 'profissional'
                     else 'tatu' end) order by v.em, v.id)
        from public.eventos_retorno v where v.retorno_id = r.id), '[]'::jsonb),
      'conversa', coalesce((select jsonb_agg(m order by m.em) from (
          select x.criada_em as em, x.texto, x.anexo,
                 case x.autor_id when r.cliente_id then 'cliente'
                   when r.profissional_id then 'profissional' else 'tatu' end as autor
            from public.mensagens x where x.pedido_id = r.pedido_id
            order by x.criada_em desc limit 300) m), '[]'::jsonb))
    from public.pedidos d, public.pessoas c, public.pessoas s
    where d.id = r.pedido_id and c.id = r.cliente_id and s.id = r.profissional_id);
end $$;

-- 'tem_defeito', 'nao_da_para_saber', 'sem_defeito'; na revisão também
-- 'manter'.
create function public.painel_decidir_retorno(
  p_retorno uuid, p_versao int, p_decisao text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.retornos;
  revisao boolean;
begin
  if not private.sou_do_time() then
    raise exception 'sem_acesso';
  end if;
  select * into r from public.retornos where id = p_retorno for update;
  if r.id is null or not private.retorno_na_fila(r) or r.versao <> p_versao then
    raise exception 'caso_ja_decidido';
  end if;
  revisao := r.situacao <> 'tatu_decide';
  if p_decisao not in ('tem_defeito', 'nao_da_para_saber', 'sem_defeito', 'manter')
     or p_decisao is null
     or (p_decisao = 'manter' and not revisao)
     or (p_decisao = 'nao_da_para_saber' and jsonb_array_length(r.fotos) = 0) then
    raise exception 'decisao_invalida';
  end if;
  if revisao then
    update public.retornos set revisao_feita_em = now() where id = r.id;
  end if;
  if p_decisao = 'manter' then
    update public.retornos set decidido_por = lower(auth.jwt() ->> 'email'),
        versao = versao + 1 where id = r.id;
    perform private.novo_evento(r.id, 'revisao_mantida', null);
    return;
  end if;
  update public.faltas_retorno set anulada_em = now()
    where retorno_id = r.id and p_decisao <> 'tem_defeito';
  r := private.terminar_retorno(r, 'decidido', p_decisao,
    case p_decisao when 'tem_defeito' then 'cliente'
                   when 'sem_defeito' then 'profissional' else 'metade' end,
    p_decisao = 'tem_defeito');
  if p_decisao = 'tem_defeito' and not r.cobre then
    r.dinheiro_para := 'tatu_paga';                            -- RN-188
  end if;
  r.decisao := p_decisao; r.decidido_em := now();
  r.decidido_por := lower(auth.jwt() ->> 'email');
  r.dinheiro_em := null;
  r.aviso_guardado := 'decidiu';
  r := private.gravar_retorno(r);
  perform private.novo_evento(r.id, 'decidiu', null,
    jsonb_build_object('decisao', p_decisao));
  perform private.valer_retorno(r.id);
end $$;

-- ---------------------------------------------------------------------
-- 10. Fotos: pasta própria (`pedidos/` é vista por quem só recebeu o
--     chamado). Veem os dois do retorno e, com o caso na fila, o time.
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('retornos', 'retornos', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic'])
on conflict (id) do nothing;

create function private.cabe_no_retorno(nome text) returns boolean
language sql stable security definer set search_path = '' as $$
  select count(*) < 30 from storage.objects
    where bucket_id = 'retornos' and name like split_part(nome, '/', 1) || '/%'
$$;
create function private.time_ve_o_retorno(p_pedido uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.sou_do_time() and exists (select 1 from public.retornos r
    where r.pedido_id = p_pedido and private.retorno_na_fila(r))
$$;

create policy retornos_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'retornos'
              and private.papel_no_pedido(private.pasta(name)) is not null
              and private.cabe_no_retorno(name));
create policy retornos_ver on storage.objects for select to authenticated
  using (bucket_id = 'retornos'
         and private.papel_no_pedido(private.pasta(name)) is not null);
create policy retornos_time_ver on storage.objects for select to authenticated
  using (bucket_id in ('retornos', 'pedidos', 'chat')
         and private.time_ve_o_retorno(private.pasta(name)));

-- ---------------------------------------------------------------------
-- 11. O que já existia e passa a valer também no retorno
-- ---------------------------------------------------------------------
create function private.retorno_a_caminho(p_pedido uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.retornos
                 where pedido_id = p_pedido and situacao = 'a_caminho')
$$;

do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    -- RN-363: a posição de verdade no caminho do retorno.
    ('public.enviar_posicao_atendimento(uuid, double precision, double precision)',
     'and d.situacao in (''valor_confirmado'', ''a_caminho'')',
     'and (d.situacao in (''valor_confirmado'', ''a_caminho'')
                        or private.retorno_a_caminho(d.id))'),
    ('public.onde_esta_profissional(uuid)',
     'and d.situacao = ''a_caminho''',
     'and (d.situacao = ''a_caminho'' or private.retorno_a_caminho(d.id))'),
    -- RN-41: depois do retorno resolvido, mais 7 dias para mudar a nota.
    ('public.avaliar(uuid, integer, text[], text)',
     'and a.criada_em > now() - interval ''7 days''',
     'and (a.criada_em > now() - interval ''7 days''
        or exists (select 1 from public.retornos x
                   where x.pedido_id = p_pedido and x.situacao = ''resolvido''
                     and x.terminado_em > now() - interval ''7 days''))')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado em %', t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- 12. Retornos já abertos no fluxo antigo: o estado novo mais próximo,
--     sem perder prazo.
-- ---------------------------------------------------------------------
do $$
declare
  r public.retornos;
  velha text;
  h48 interval := interval '48 hours';
begin
  for r in select * from public.retornos for update loop
    velha := r.situacao;
    -- As fotos antigas são só datas, sem arquivo.
    update public.retornos set fotos = coalesce((
        select jsonb_agg(jsonb_build_object('caminho', null, 'em', f))
          from jsonb_array_elements_text(r.fotos) f), '[]'::jsonb)
      where id = r.id;
    perform private.novo_evento(r.id, 'pediu', r.cliente_id);
    update public.eventos_retorno set em = r.pedido_em where retorno_id = r.id;

    if velha = 'aguardando' then
      r.prazo := r.pedido_em + h48;
    elsif velha = 'dinheiro_pedido' then
      r.prazo := r.dinheiro_pedido_em + h48;
    elsif velha = 'aceito' and r.marcado_para > now() then
      r.situacao := 'marcado';
      r.marcado_em := coalesce(r.aceito_em, r.pedido_em);
      r.codigo := lpad(floor(random() * 10000)::int::text, 4, '0');
      if r.remarcacao is not null then
        r.mudanca := jsonb_build_object(
          'do_cliente', (r.remarcacao->>'do_cliente')::boolean, 'resposta', false,
          'horarios', jsonb_build_array(jsonb_build_object(
            'dia', r.remarcacao->>'dia', 'periodo', r.remarcacao->>'periodo')));
      end if;
      perform private.novo_evento(r.id, 'marcou', r.profissional_id,
        jsonb_build_object('quando', r.marcado_para));
    elsif velha = 'aceito' then
      -- Sem horário marcado (o profissional nunca mandava horários no
      -- fluxo antigo), ou marcado para uma hora que já passou: a volta
      -- não ficava no servidor, então ninguém leva falta por ela.
      r.situacao := 'aguardando';
      r.marcado_para := null;
      r.prazo := now() + h48;
    elsif velha = 'em_mediacao' then
      r.situacao := 'tatu_decide';
      r.prazo := private.mais_dias_uteis(r.mediacao_desde, 3);
    elsif velha = 'devolvido' then
      r := private.terminar_retorno(r, 'devolvido', 'devolveu', 'cliente');
    elsif velha = 'resolvido_automatico' then
      r := private.terminar_retorno(r, 'devolvido',
        case r.falha when 'sem_horario_que_sirva' then 'sem_horario'
                     else 'nao_respondeu' end, 'cliente', r.contou_falta, true);
    elsif velha = 'encerrado' then
      r := private.terminar_retorno(r, 'encerrado', 'nao_escolheu', 'profissional');
    end if;
    if r.terminado_em is not null then
      r.terminado_em := coalesce(r.decidido_em, r.aceito_em + h48, r.pedido_em);
      r.dinheiro_em := r.terminado_em;
      perform private.novo_evento(r.id, r.fim, null);
      update public.eventos_retorno set em = r.terminado_em
        where retorno_id = r.id and tipo = r.fim;
      if r.contou_falta then
        insert into public.faltas_retorno (retorno_id, profissional_id, motivo, em)
          values (r.id, r.profissional_id, r.fim, r.terminado_em);
      end if;
    else
      -- O padrão antigo era "conta falta" em todos.
      r.contou_falta := false;
    end if;
    perform private.gravar_retorno(r);
  end loop;
end $$;

alter table public.retornos
  drop column falha, drop column urgente, drop column historico,
  drop column aceito_em, drop column remarcacao,
  add constraint retornos_situacao_check check (situacao in (
    'aguardando', 'dinheiro_pedido', 'escolhendo', 'marcado', 'a_caminho',
    'no_local', 'arrumando', 'conferindo', 'tatu_decide',
    'resolvido', 'devolvido', 'tatu_paga', 'ausente', 'encerrado',
    'cancelado', 'decidido')),
  add constraint retornos_descricao_check
    check (char_length(descricao) <= 1000),
  add constraint retornos_horarios_check check (
    jsonb_typeof(horarios) = 'array' and jsonb_array_length(horarios) <= 21
    and jsonb_typeof(horarios_profissional) = 'array'
    and jsonb_array_length(horarios_profissional) <= 21);
create index retornos_abertos on public.retornos (id)
  where antes is not null or terminado_em is null;

-- ---------------------------------------------------------------------
-- 13. Quem pode chamar o quê, e o relógio
-- ---------------------------------------------------------------------
do $$
declare
  f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p
           join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'private' and p.proname in (
             'reais_curto', 'com_artigo', 'quando_perto', 'mais_dias_uteis',
             'periodo_livre', 'horarios_certos', 'hora_oferecida', 'fotos_certas',
             'retorno_cobre', 'novo_evento', 'voltou_e_resolveu', 'avisar_retorno',
             'gravar_retorno', 'terminar_retorno', 'valer_retorno',
             'conferir_retorno', 'lembrar_retorno', 'vigiar_retornos',
             'retorno_json', 'posso_pedir_revisao', 'retorno_do_suspenso',
             'ao_suspender', 'retorno_na_fila', 'cabe_no_retorno',
             'time_ve_o_retorno', 'retorno_a_caminho', 'avisar_time_retorno')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end $$;
-- As regras do Storage rodam com o papel de quem chama.
grant execute on function private.cabe_no_retorno(text),
  private.time_ve_o_retorno(uuid) to authenticated;

revoke execute on function public.ver_retornos(),
  public.pedir_retorno(uuid, text, text, jsonb, jsonb, boolean),
  public.agir_no_retorno(uuid, text, int, jsonb),
  public.painel_retornos(), public.painel_retorno(uuid),
  public.painel_decidir_retorno(uuid, int, text) from public, anon;
grant execute on function public.ver_retornos(),
  public.pedir_retorno(uuid, text, text, jsonb, jsonb, boolean),
  public.agir_no_retorno(uuid, text, int, jsonb),
  public.painel_retornos(), public.painel_retorno(uuid),
  public.painel_decidir_retorno(uuid, int, text) to authenticated;

select cron.schedule('tatu-vigiar-retornos', '10 seconds',
  'select private.vigiar_retornos()');

commit;
notify pgrst, 'reload schema';
