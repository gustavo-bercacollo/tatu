-- 25/12/2026 (issue #147): o dia da visita do plano fixo (RN-204, RN-206).
--
-- Até aqui a visita nunca saía de "agendada". Agora o profissional toca em
-- "Estou a caminho", "Cheguei", digita o código da porta (RN-39) e conclui.
-- A visita fica no plano: não vira pedido avulso (RN-203).
--
-- * Situações: as mesmas de antes. "Chegou" é `a_caminho` com `chegou_em`,
--   porque o APK antigo esconde o plano se vier uma situação nova.
-- * Concluir = "feita" na hora: as etapas da RN-206 não têm confirmação do
--   cliente, e o código prova que o profissional esteve lá.
-- * O dia acabou sem ele sair: "faltou" (RN-147). PROVISÓRIO: só conta como
--   abandono (RN-79) com plano_falta_conta = 1, quando os profissionais já
--   tiverem o app novo: no antigo não há botão para começar.
-- * A cobrança segue simulada, no fim do período (#89).
--
-- Pode ser aplicada antes do app novo.
begin;

insert into public.configuracoes (chave, valor, sobre) values
  ('plano_falta_conta', 0, 'RN-147: 1 = faltar à visita do plano conta como abandono. Ligar quando todos tiverem o app com "Estou a caminho" na visita')
on conflict (chave) do nothing;

alter table public.visitas_plano
  add column codigo text check (codigo ~ '^[0-9]{4}$'),
  add column codigo_erros smallint not null default 0,
  add column saiu_em timestamptz,
  add column chegou_em timestamptz,
  add column iniciado_em timestamptz,
  add column terminou_em timestamptz,
  add column chega_em timestamptz,            -- previsão, pela posição
  add column aviso_chegando_em timestamptz,
  add column ausente boolean not null default false;  -- ninguém atendeu
create index on public.visitas_plano (situacao, dia)
  where situacao in ('agendada', 'a_caminho', 'em_servico');

-- Aviso no celular do cliente; o toque abre o plano.
create function private.avisar_visita(
  p public.planos_fixos, p_titulo text, p_corpo text, p_vale integer default 7200)
returns void
language sql security definer set search_path = '' as $$
  select private.avisar(p.cliente_id, 'cliente', 'caminho', p_titulo, p_corpo,
    jsonb_build_object('tela', 'plano', 'plano', p.id), p_vale)
$$;

-- App do profissional: cada passo da visita. Devolve 'ok', 'errado' ou
-- 'bloqueado'. Repetir um passo já dado (sem internet) devolve 'ok'.
create function public.agir_na_visita(
  p_visita uuid, p_acao text, p_codigo text default null) returns text
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  v public.visitas_plano;
  p public.planos_fixos;
  nome text;
begin
  -- Uma ação por vez de cada profissional: duas visitas não começam juntas.
  perform 1 from public.profissionais where pessoa_id = eu for update;
  select * into v from public.visitas_plano where id = p_visita for update;
  select * into p from public.planos_fixos where id = v.plano_id;
  if v.id is null or eu is null or p.profissional_id is distinct from eu then
    raise exception 'visita_nao_encontrada';
  end if;
  nome := private.com_artigo(eu);

  if p_acao = 'sair' then
    if v.situacao = 'a_caminho' then return 'ok'; end if;
    if v.situacao <> 'agendada' or p.status <> 'ativo' then
      raise exception 'visita_encerrada';
    end if;
    if (v.dia at time zone 'America/Sao_Paulo')::date
       <> (now() at time zone 'America/Sao_Paulo')::date then
      raise exception 'visita_outro_dia';
    end if;
    if private.ocupado(eu) then raise exception 'em_outro_servico'; end if;
    update public.visitas_plano set situacao = 'a_caminho', saiu_em = now(),
        codigo = lpad(floor(random() * 10000)::int::text, 4, '0'),
        codigo_erros = 0
      where id = v.id;
    perform private.avisar_visita(p, nome || ' está a caminho',
      'Visita do plano fixo. Toque para acompanhar.');
    return 'ok';

  elsif p_acao = 'cheguei' then
    if v.situacao = 'a_caminho' and v.chegou_em is not null then return 'ok'; end if;
    if v.situacao <> 'a_caminho' then raise exception 'etapa_invalida'; end if;
    update public.visitas_plano set chegou_em = now(), chega_em = null
      where id = v.id;
    perform private.avisar_visita(p, nome || ' chegou',
      'Passe o código na porta. Toque para ver.');
    return 'ok';

  elsif p_acao = 'codigo' then
    if v.situacao = 'em_servico' then return 'ok'; end if;
    if v.situacao <> 'a_caminho' or v.chegou_em is null then
      raise exception 'etapa_invalida';
    end if;
    -- RN-167: 3 erros bloqueiam.
    if v.codigo_erros >= 3 then return 'bloqueado'; end if;
    if v.codigo is distinct from p_codigo then
      update public.visitas_plano set codigo_erros = codigo_erros + 1
        where id = v.id;
      return case when v.codigo_erros >= 2 then 'bloqueado' else 'errado' end;
    end if;
    update public.visitas_plano set situacao = 'em_servico', iniciado_em = now()
      where id = v.id;
    return 'ok';

  elsif p_acao = 'ninguem_atende' then
    if v.situacao = 'nao_vai' and v.ausente then return 'ok'; end if;
    if v.situacao <> 'a_caminho' or v.chegou_em is null then
      raise exception 'etapa_invalida';
    end if;
    -- RN-81: 10 minutos de espera; 5 s de folga, como no avulso.
    if now() < v.chegou_em + make_interval(
         secs => private.config('espera_minutos', 10) * 60 - 5) then
      raise exception 'espera_nao_acabou';
    end if;
    update public.visitas_plano set situacao = 'nao_vai', ausente = true
      where id = v.id;
    perform private.avisar_visita(p, nome || ' esteve aí e ninguém atendeu',
      'A visita de hoje não aconteceu e não foi cobrada.', 86400);
    return 'ok';

  elsif p_acao = 'concluir' then
    if v.situacao = 'feita' then return 'ok'; end if;
    if v.situacao <> 'em_servico' then raise exception 'etapa_invalida'; end if;
    update public.visitas_plano set situacao = 'feita', terminou_em = now()
      where id = v.id;
    -- RN-242: veio, então as semanas sem visita recomeçam.
    update public.planos_fixos set semanas_sem_visita = 0 where id = p.id;
    perform private.avisar_visita(p, nome || ' terminou a visita',
      'Visita do plano fixo feita. Toque para ver.', 86400);
    return 'ok';
  end if;
  raise exception 'etapa_invalida';
end $$;

-- App do profissional, a caminho: a posição vira só a previsão de chegada
-- (o cliente vê "8 min"). Devolve os metros até o endereço.
create function public.enviar_posicao_visita(
  p_visita uuid, p_lat double precision, p_lng double precision,
  p_segundos integer default null) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p public.planos_fixos;
  metros integer;
  falta numeric;
begin
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'sem_localizacao';
  end if;
  select x.* into p from public.planos_fixos x
    join public.visitas_plano v on v.plano_id = x.id
    where v.id = p_visita and x.profissional_id = eu
      and v.situacao = 'a_caminho' and v.chegou_em is null;
  if p.id is null then return null; end if;
  -- O endereço é o do serviço de onde o plano nasceu.
  select round(extensions.st_distance(
      extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography,
      extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography))
    into metros from public.pedidos d
    where d.id = p.pedido_id and d.latitude is not null;
  -- Sem rota, a linha reta a 25 km/h, como em onde_esta_profissional.
  falta := coalesce(greatest(p_segundos, 0), metros * 3.6 / 25);
  if falta is null then return metros; end if;
  update public.visitas_plano
    set chega_em = now() + make_interval(secs => least(falta, 86400)::int)
    where id = p_visita;
  -- RN-165: "está chegando", uma vez.
  if falta < 120 then
    update public.visitas_plano set aviso_chegando_em = now()
      where id = p_visita and aviso_chegando_em is null;
    if found then
      perform private.avisar_visita(p, private.com_artigo(eu) || ' está chegando',
        'Menos de 2 minutos. Deixe o código à mão.', 300);
    end if;
  end if;
  return metros;
end $$;

-- Visitas que ficaram abertas.
create function private.fechar_visitas() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v record;
begin
  for v in select x.id, x.dia, x.situacao, x.chegou_em,
                  p.id as plano_id, p.cliente_id, p.profissional_id
           from public.visitas_plano x
           join public.planos_fixos p on p.id = x.plano_id
           where (x.situacao = 'agendada' and p.status = 'ativo'
                  and (x.dia at time zone 'America/Sao_Paulo')::date
                      < (now() at time zone 'America/Sao_Paulo')::date)
              or (x.situacao in ('a_caminho', 'em_servico')
                  and x.saiu_em < now() - interval '24 hours')
           for update of x skip locked loop
    if v.situacao = 'em_servico' then
      -- Fez (o código prova) e esqueceu de concluir.
      update public.visitas_plano set situacao = 'feita', terminou_em = now()
        where id = v.id;
    elsif v.chegou_em is not null then
      -- Chegou e o código não foi digitado: sem falta para ninguém.
      update public.visitas_plano set situacao = 'nao_vai', ausente = true
        where id = v.id;
    else
      update public.visitas_plano set situacao = 'faltou' where id = v.id;
      -- As de antes desta mudança não avisam nem contam.
      continue when v.dia < now() - interval '3 days';
      perform private.avisar_tatu(v.cliente_id, 'cliente',
        'fixo-faltou-' || v.id, jsonb_build_object(
          'resumo', 'A visita de ' || private.dia_longo(v.dia) || ' não aconteceu',
          'texto', 'A visita do plano com ' ||
            lower(left(private.com_artigo(v.profissional_id), 1)) ||
            substr(private.com_artigo(v.profissional_id), 2) || ', ' ||
            private.dia_longo(v.dia) || ', ' || private.dia_mes(v.dia) ||
            ', não foi registrada no app. Ela não será cobrada.'));
      if private.config('plano_falta_conta', 0) = 1 then
        insert into public.abandonos (profissional_id) values (v.profissional_id);
        -- RN-79: 3 abandonos em 30 dias pausam a conta (como liberar_parados).
        if (select count(*) from public.abandonos
            where profissional_id = v.profissional_id
              and em > now() - interval '30 days') >= 3 then
          update public.pessoas set situacao = 'pausada'
            where id = v.profissional_id and situacao = 'ativa';
          update public.profissionais set online = false
            where pessoa_id = v.profissional_id;
        end if;
      end if;
    end if;
  end loop;
end $$;
select cron.schedule('tatu-fechar-visitas', '*/5 * * * *',
                     'select private.fechar_visitas()');

-- Na visita do plano ele não recebe chamado. O resto igual à de
-- 20261206000002_ocupado_e_parados.sql.
create or replace function private.ocupado(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pedidos d
    where d.profissional_id = p and (
      (d.situacao = 'aguardando_cliente'
         and d.aceito_em > now() - interval '3 minutes')
      or (d.situacao = 'negociando'
         and private.ultima_atividade(d.id) > now() - interval '30 minutes')
      or (d.situacao in ('valor_confirmado','a_caminho','chegou','em_servico')
         and d.modo = 'local')))
  or exists (select 1 from public.planos_fixos f
    join public.visitas_plano v on v.plano_id = f.id
    where f.profissional_id = p and v.situacao in ('a_caminho', 'em_servico'))
$$;

do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    -- O código vai só para o cliente; o complemento, só para quem vai.
    ('public.meus_planos()',
     '''id'', v.id, ''dia'', v.dia, ''situacao'', v.situacao)',
     '''id'', v.id, ''dia'', v.dia, ''situacao'', v.situacao,
              ''chega_em'', v.chega_em, ''chegou_em'', v.chegou_em,
              ''iniciado_em'', v.iniciado_em,
              ''codigo_erros'', v.codigo_erros,
              ''codigo'', case when p.cliente_id = eu
                and v.situacao = ''a_caminho'' then v.codigo end)'),
    ('public.meus_planos()',
     '''endereco'', p.endereco,',
     '''endereco'', p.endereco,
        ''local'', case when p.profissional_id = eu and p.status = ''ativo''
          then (select jsonb_build_object(''complemento'', e.complemento,
                                          ''cidade'', e.cidade)
                from public.enderecos_do_pedido e
                where e.pedido_id = p.pedido_id) end,'),
    -- Já a caminho e não consegue mais ir: também avisa por aqui.
    ('public.nao_vou_visita(uuid)',
     'v.situacao <> ''agendada''',
     'not (v.situacao = ''agendada''
          or (v.situacao = ''a_caminho'' and v.chegou_em is null))'),
    -- O período não fecha no meio de uma visita.
    ('private.avancar_plano(uuid)',
     'exit when now() < fim;',
     'exit when now() < fim;
    exit when exists (select 1 from public.visitas_plano
      where plano_id = p.id and situacao in (''a_caminho'', ''em_servico''));')
  ) x(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado em %', t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

revoke all on function
  private.avisar_visita(public.planos_fixos, text, text, integer),
  private.fechar_visitas()
  from public, anon, authenticated;
revoke all on function
  public.agir_na_visita(uuid, text, text),
  public.enviar_posicao_visita(uuid, double precision, double precision, integer)
  from public, anon;
grant execute on function
  public.agir_na_visita(uuid, text, text),
  public.enviar_posicao_visita(uuid, double precision, double precision, integer)
  to authenticated;

commit;
notify pgrst, 'reload schema';
