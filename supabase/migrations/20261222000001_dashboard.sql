-- 22/12/2026 (#268, RN-361): aba Dashboard do Painel do time.
-- Só quem é gestor recebe os números; o suporte entra no mesmo painel e
-- leva 'sem_acesso', também chamando a função direto. Só saem somas e
-- médias: nenhum nome, CPF, contato nem id de ninguém.

-- ---------------------------------------------------------------------
-- 1. Papel no time: suporte (padrão) ou gestor.
-- ---------------------------------------------------------------------
alter table public.time_tatu add column papel text not null default 'suporte'
  check (papel in ('suporte', 'gestor'));
update public.time_tatu set papel = 'gestor' where email = 'gustavo@apptatu.com.br';

create function private.sou_gestor() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.time_tatu t
                 where t.email = lower(coalesce(auth.jwt() ->> 'email', ''))
                   and t.papel = 'gestor')
$$;
revoke execute on function private.sou_gestor() from public, anon, authenticated;

-- O painel só usa 'gestor' para mostrar ou não a aba.
create or replace function public.painel_quem_sou() returns jsonb
language sql stable security definer set search_path = '' as $$
  select case when private.sou_do_time() then
    (select jsonb_build_object('time', true, 'nome', t.nome, 'email', t.email,
                               'gestor', t.papel = 'gestor')
       from public.time_tatu t
      where t.email = lower(auth.jwt() ->> 'email'))
  else jsonb_build_object('time', false) end
$$;

-- ---------------------------------------------------------------------
-- 2. Contas de teste: por e-mail. As do time já contam como teste.
-- ---------------------------------------------------------------------
create table public.contas_teste (
  email text primary key check (email = lower(btrim(email))),
  desde timestamptz not null default now()
);
alter table public.contas_teste enable row level security;
revoke all on public.contas_teste from anon, authenticated;

create function private.pessoas_teste() returns setof uuid
language sql stable security definer set search_path = '' as $$
  with e as (select email from public.contas_teste
             union select email from public.time_tatu)
  select p.id from public.pessoas p
   where lower(btrim(p.email)) in (select email from e)
  union
  select a.pessoa_id from public.acessos a
    join auth.users u on u.id = a.auth_id
   where lower(u.email) in (select email from e)
$$;
revoke execute on function private.pessoas_teste() from public, anon, authenticated;

insert into public.configuracoes (chave, valor, sobre) values
  ('comissao_porcento', 10, 'RN-34: comissão do Tatu (valor de exemplo), usada na conta do Dashboard'),
  ('emails_dia_gratis', 100, '#268: e-mails grátis por dia no Resend (só para o Dashboard)')
on conflict (chave) do nothing;

-- Os números olham os pedidos por data.
create index if not exists pedidos_criado_em on public.pedidos (criado_em);
create index if not exists pedidos_concluido_em on public.pedidos (concluido_em);

-- ---------------------------------------------------------------------
-- 3. Os números de um intervalo (o painel compara dois). Conta que não dá
--    para fazer (sem dados) sai nula, nunca zero inventado.
-- ---------------------------------------------------------------------
create function private.numeros_periodo(
  ini timestamptz, fim timestamptz, p_teste boolean
) returns jsonb
language sql stable security definer set search_path = '' as $$
  with teste as (
    select id from private.pessoas_teste() as t(id) where not p_teste
  ), todos as (
    select d.*,
           -- Serviço combinado depois, na conversa (RN-181): já nasce aceito.
           exists (select 1 from public.novos_valores n
                    where n.pedido_id = d.id) as pelo_chat,
           -- Quem aceitou pode ter sido liberado depois (RN-305, RN-308).
           (d.aceito_em is not null or exists (
              select 1 from public.chamados c where c.pedido_id = d.id
                 and c.situacao in ('aceito', 'liberado'))) as aceito,
           (d.valor_confirmado_em is not null or d.situacao in (
              'valor_confirmado', 'a_caminho', 'chegou', 'em_servico',
              'aguardando_confirmacao', 'concluido')) as confirmado
      from public.pedidos d
     where ((d.criado_em >= ini and d.criado_em < fim)
            or (d.concluido_em >= ini and d.concluido_em < fim))
       and d.cliente_id not in (select id from teste)
       and (d.profissional_id is null
            or d.profissional_id not in (select id from teste))
  ), ped as (
    select * from todos
     where criado_em >= ini and criado_em < fim and not pelo_chat
  ), canc as (
    select coalesce(cancelado_por, 'cliente') as por,  -- na busca só o cliente cancela
           case when chegou_em is not null then 'chegou'
                when saiu_em is not null then 'a_caminho'
                when valor_confirmado_em is not null then 'valor_confirmado'
                when cancelado_por is not null then 'conversa'
                else 'busca' end as etapa
      from ped where situacao = 'cancelado'
  ), feitos as (
    select t.id, t.cliente_id, t.profissional_id, v.total
      from todos t
      left join lateral (
        select x.visita_centavos + x.servico_centavos as total
          from public.propostas x
         where x.pedido_id = t.id and x.situacao = 'confirmada'
         order by x.criada_em desc limit 1) v on true
     where t.situacao = 'concluido'
       and t.concluido_em >= ini and t.concluido_em < fim
  ), notas as (
    select a.nota from public.avaliacoes a
      join public.pedidos d on d.id = a.pedido_id and d.cliente_id = a.autor_id
     where a.criada_em >= ini and a.criada_em < fim and a.conta_na_nota
       and a.autor_id not in (select id from teste)
       and a.avaliado_id not in (select id from teste)
  ), sup as (
    select extract(epoch from r.em - c.criado_em) / 60 as minutos
      from public.casos_suporte c
      cross join lateral (select min(m.criada_em) as em
                            from public.mensagens_suporte m
                           where m.caso_id = c.id and m.de = 'time') r
     where c.criado_em >= ini and c.criado_em < fim and r.em is not null
       and c.pessoa_id not in (select id from teste)
  )
  select jsonb_build_object(
    'cadastros', (select count(*) from public.pessoas p
       where p.criada_em >= ini and p.criada_em < fim
         and p.id not in (select id from teste)),
    'novos_profissionais', (select count(*) from public.profissionais f
       where f.criado_em >= ini and f.criado_em < fim
         and f.pessoa_id not in (select id from teste)),
    'clientes_ativos', (select count(distinct cliente_id) from todos
       where criado_em >= ini and criado_em < fim),
    'pedidos', (select count(*) from ped),
    'aceitos', (select count(*) from ped where aceito),
    'confirmados', (select count(*) from ped where aceito and confirmado),
    'concluidos', (select count(*) from ped where situacao = 'concluido'),
    -- Ninguém aceitou: cancelado na busca ou procurando há mais de 5 min
    -- (as quatro etapas do raio somam 2 min, RN-19).
    'sem_ninguem', (select count(*) from ped where not aceito
       and (situacao = 'cancelado' or criado_em < now() - interval '5 minutes')),
    'aceite_minutos', (select round((percentile_cont(0.5) within group (
         order by extract(epoch from aceito_em - criado_em) / 60))::numeric, 1)
       from ped where aceito_em is not null),
    'cancelados', (select count(*) from canc),
    'cancelados_por', (select coalesce(jsonb_object_agg(por, n), '{}'::jsonb)
       from (select por, count(*) as n from canc group by por) x),
    'cancelados_etapa', (select coalesce(jsonb_object_agg(etapa, n), '{}'::jsonb)
       from (select etapa, count(*) as n from canc group by etapa) x),
    'servicos', (select count(*) from feitos),
    'valor_centavos', (select coalesce(sum(total), 0) from feitos),
    'comissao_centavos', (select coalesce(sum(round(
         total * private.config('comissao_porcento', 10) / 100.0)), 0) from feitos),
    'medio_centavos', (select round(avg(total)) from feitos where total > 0),
    'nota', (select round(avg(nota), 1) from notas),
    'avaliacoes', (select count(*) from notas),
    'servicos_avaliados', (select count(*) from feitos f where exists (
       select 1 from public.avaliacoes a
        where a.pedido_id = f.id and a.autor_id = f.cliente_id)),
    'suporte_minutos', (select round((percentile_cont(0.5) within group (
         order by minutos))::numeric, 0) from sup)
  )
$$;
revoke execute on function private.numeros_periodo(timestamptz, timestamptz, boolean)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 4. O que o painel chama. p_periodo: hoje, 7d ou 30d (dias inteiros de
--    Brasília, com hoje). O período anterior tem o mesmo tamanho e para na
--    mesma hora: hoje até 15h compara com ontem até 15h.
-- ---------------------------------------------------------------------
create function public.painel_dashboard(
  p_periodo text default '7d', p_teste boolean default false
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  dias integer := case p_periodo when 'hoje' then 1 when '7d' then 7 when '30d' then 30 end;
  hoje timestamptz := private.inicio_do_dia();
  ini timestamptz;
  passo interval;
  teste uuid[];
begin
  if not private.sou_gestor() then
    raise exception 'sem_acesso';
  end if;
  if dias is null then
    raise exception 'dados_invalidos';
  end if;
  p_teste := coalesce(p_teste, false);
  passo := make_interval(days => dias);
  ini := hoje - make_interval(days => dias - 1);
  teste := case when p_teste then '{}'::uuid[]
                else array(select private.pessoas_teste()) end;

  return jsonb_build_object(
    'periodo', p_periodo,
    'em', now(),
    'atual', private.numeros_periodo(ini, now(), p_teste),
    'anterior', private.numeros_periodo(ini - passo, now() - passo, p_teste),

    -- Situação de agora: não muda com o filtro.
    'agora', jsonb_build_object(
      'pessoas', (select count(*) from public.pessoas p where p.id <> all (teste)),
      'profissionais', (select count(*) from public.profissionais f
         where f.pessoa_id <> all (teste)),
      'online', (select count(*) from public.profissionais f
         where f.online and f.pessoa_id <> all (teste)),
      'verificacao', (select coalesce(jsonb_object_agg(x.verificacao, x.n), '{}'::jsonb)
         from (select f.verificacao, count(*) as n from public.profissionais f
                where f.pessoa_id <> all (teste) group by 1) x),
      'em_andamento', (select count(*) from public.pedidos d
         where d.situacao not in ('concluido', 'cancelado', 'sem_acordo')
           and d.cliente_id <> all (teste)
           and (d.profissional_id is null or d.profissional_id <> all (teste))),
      'suporte_abertos', (select count(*) from public.casos_suporte c
         where c.situacao <> 'encerrado' and c.pessoa_id <> all (teste)),
      -- Atrasado: sem a primeira resposta depois do prazo (RN-334).
      'suporte_atrasados', (select count(*) from public.casos_suporte c
         where c.situacao = 'esperando' and c.pessoa_id <> all (teste)
           and private.prazo_suporte(c.prioridade, c.criado_em) < now()
           and not exists (select 1 from public.mensagens_suporte m
                            where m.caso_id = c.id and m.de = 'time'))),

    -- Só a última vez online fica guardada: sem período anterior.
    'profissionais_ativos', (select count(*) from public.profissionais f
       where f.pessoa_id <> all (teste)
         and (f.online or f.posicao_em >= ini or exists (
           select 1 from public.pedidos d where d.profissional_id = f.pessoa_id
              and d.aceito_em >= ini))),

    -- Quem terminou um serviço entre 60 e 30 dias atrás: quantos pediram de
    -- novo nos 30 dias seguintes.
    'volta', (select jsonb_build_object('base', count(*),
                'voltaram', count(*) filter (where exists (
                  select 1 from public.pedidos n
                   where n.cliente_id = b.cliente_id
                     and n.criado_em > b.em
                     and n.criado_em <= b.em + interval '30 days')))
       from (select d.cliente_id, min(d.concluido_em) as em from public.pedidos d
              where d.situacao = 'concluido'
                and d.concluido_em >= now() - interval '60 days'
                and d.concluido_em < now() - interval '30 days'
                and d.cliente_id <> all (teste)
                and (d.profissional_id is null or d.profissional_id <> all (teste))
              group by d.cliente_id) b),

    -- Pedidos por dia (em "hoje", os últimos 7 dias).
    'por_dia', (select jsonb_agg(jsonb_build_object('dia', g.dia, 'pedidos', (
                  select count(*) from public.pedidos d
                   where d.criado_em >= g.dia::timestamp at time zone 'America/Sao_Paulo'
                     and d.criado_em < (g.dia + 1)::timestamp at time zone 'America/Sao_Paulo'
                     and d.cliente_id <> all (teste)
                     and (d.profissional_id is null or d.profissional_id <> all (teste))
                     and not exists (select 1 from public.novos_valores n
                                      where n.pedido_id = d.id))) order by g.dia)
       from (select (now() at time zone 'America/Sao_Paulo')::date - i as dia
               from generate_series(0, greatest(dias, 7) - 1) i) g),

    -- Onde falta profissional: pedidos × sem ninguém × online agora.
    'profissoes', (select coalesce(jsonb_agg(to_jsonb(x) order by x.pedidos desc,
                                             x.online desc, x.nome), '[]'::jsonb)
       from (select coalesce(q.nome, o.nome) as nome,
                    coalesce(q.pedidos, 0) as pedidos,
                    coalesce(q.sem_ninguem, 0) as sem_ninguem,
                    coalesce(o.online, 0) as online
               from (select d.profissao as nome, count(*) as pedidos,
                            count(*) filter (where d.sem_ninguem) as sem_ninguem
                       from private.pedidos_contados(ini, teste) d group by 1) q
               full join (select pp.profissao as nome, count(*) as online
                       from public.profissoes_do_profissional pp
                       join public.profissionais f on f.pessoa_id = pp.profissional_id
                      where f.online and pp.ativa and pp.situacao = 'liberada'
                        and f.pessoa_id <> all (teste) group by 1) o
                 on o.nome = q.nome
              order by 2 desc, 4 desc, 1 limit 8) x),
    'bairros', (select coalesce(jsonb_agg(to_jsonb(x) order by x.pedidos desc,
                                          x.nome), '[]'::jsonb)
       from (select d.bairro as nome, count(*) as pedidos,
                    count(*) filter (where d.sem_ninguem) as sem_ninguem
               from private.pedidos_contados(ini, teste) d
              where nullif(btrim(d.bairro), '') is not null
              group by 1 order by 2 desc, 1 limit 8) x),

    -- Uso do dia (contas de teste também gastam: entram sempre).
    'uso', jsonb_build_object(
      'rotas', coalesce((select r.quantas from private.rotas_por_dia r
         where r.dia = (now() at time zone 'America/Sao_Paulo')::date), 0),
      'rotas_limite', private.config('rotas_dia_total', 0),
      'emails', (select count(*) from private.limites_uso u
         where u.acao = 'codigo_email' and u.em >= hoje),
      'emails_limite', private.config('emails_dia_gratis', 100),
      'sms', (select count(*) from public.sms_saida s
         where s.situacao = 'enviado' and s.criado_em >= hoje),
      'ia', (select count(*) from private.limites_uso u
         where u.acao = 'ia_haiku_total' and u.em >= hoje),
      'ia_limite', private.config('ia_haiku_dia_total', 0),
      'ia_ligada', private.config('ia_haiku_ligada', 0) = 1,
      'verificacao_mes_centavos_usd', private.custo_verificacao_mes(),
      'verificacao_alerta_centavos_usd', private.config('verif_alerta_mes', 5000)),
    -- Pagamento ainda simulado: vira falso quando houver cobrança de verdade.
    'dinheiro_teste', not exists (select 1 from public.pagamentos g
       where g.situacao in ('cobrado', 'liberado', 'repassado')));
end $$;

-- Pedidos feitos desde `ini`, com a mesma conta de "sem ninguém" do item 3.
create function private.pedidos_contados(ini timestamptz, teste uuid[])
returns table (profissao text, bairro text, sem_ninguem boolean)
language sql stable security definer set search_path = '' as $$
  select d.profissao, d.bairro,
         d.aceito_em is null
           and (d.situacao = 'cancelado' or d.criado_em < now() - interval '5 minutes')
           and not exists (select 1 from public.chamados c
                            where c.pedido_id = d.id
                              and c.situacao in ('aceito', 'liberado'))
    from public.pedidos d
   where d.criado_em >= ini
     and d.cliente_id <> all (teste)
     and (d.profissional_id is null or d.profissional_id <> all (teste))
     and not exists (select 1 from public.novos_valores n where n.pedido_id = d.id)
$$;
revoke execute on function private.pedidos_contados(timestamptz, uuid[])
  from public, anon, authenticated;

revoke execute on function public.painel_dashboard(text, boolean) from public, anon;
grant execute on function public.painel_dashboard(text, boolean) to authenticated;
