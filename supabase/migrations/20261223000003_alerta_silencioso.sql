-- 23/12/2026 (issue #333, RN-51, RN-52): o alerta silencioso chega ao Tatu.
-- Antes ficava só na memória do celular. Agora entra aqui, avisa o time por
-- e-mail (avisar-time) e aparece no topo da aba Suporte do Painel, com a
-- posição de quem pediu ajuda enquanto o app estiver aberto.
--
-- Os contatos de confiança ainda NÃO recebem nada (o SMS é a #134): o app
-- não pode dizer que foram avisados.
--
-- RN-344 (3): segurança nunca é limitada, então aqui não há limite de uso.
-- Não vira caso de suporte de propósito: a resposta do suporte apita no
-- celular, e o alerta é silencioso.
begin;

create table public.alertas_seguranca (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  modo text not null check (modo in ('cliente', 'profissional')),
  pedido_id uuid references public.pedidos (id) on delete set null,
  latitude double precision,
  longitude double precision,
  posicao_em timestamptz,
  criado_em timestamptz not null default now(),
  -- A pessoa disse que está bem ou o atendimento dela acabou no app. O time
  -- continua vendo até tratar.
  encerrado_em timestamptz,
  tratado_em timestamptz,
  tratado_por text
);
create index alertas_seguranca_pessoa on public.alertas_seguranca (pessoa_id, criado_em desc);
create index alertas_seguranca_fila on public.alertas_seguranca (criado_em) where tratado_em is null;

alter table public.alertas_seguranca enable row level security;
revoke all on public.alertas_seguranca from anon, authenticated;
-- Tudo passa pelas funções abaixo (security definer).

insert into public.configuracoes (chave, valor, sobre) values
  ('alerta_posicao_horas', 4, 'RN-52: por quantas horas um alerta aceita posição'),
  ('alerta_posicao_dias', 30, 'RN-52: dias até apagar a posição de um alerta já tratado')
on conflict (chave) do nothing;

-- App: dispara (ou confirma) o alerta e devolve o número dele. Repetir não
-- abre outro enquanto o time não tratar o primeiro.
create function public.acionar_alerta(p_modo text, p_pedido uuid default null)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  alerta uuid;
  v_pedido uuid;
begin
  if eu is null then raise exception 'sem_conta'; end if;
  if p_modo is null or p_modo not in ('cliente', 'profissional') then
    raise exception 'dados_invalidos';
  end if;
  -- Dois toques juntos: um alerta só.
  perform pg_advisory_xact_lock(hashtextextended('alerta:' || eu || p_modo, 0));
  select id into alerta from public.alertas_seguranca
   where pessoa_id = eu and modo = p_modo
     and encerrado_em is null and tratado_em is null
     and criado_em > now() - make_interval(
           hours => private.config('alerta_posicao_horas', 4))
   order by criado_em desc limit 1;
  if alerta is not null then return alerta; end if;

  -- O pedido que o app disse, só se for da pessoa; senão, o que está aberto.
  select d.id into v_pedido from public.pedidos d
   where case p_modo when 'cliente' then d.cliente_id else d.profissional_id end = eu
     and (d.id = p_pedido
          or d.situacao in ('negociando', 'valor_confirmado', 'a_caminho',
                            'chegou', 'em_servico', 'aguardando_confirmacao'))
   order by (d.id is not distinct from p_pedido) desc,
            (d.situacao in ('a_caminho', 'chegou', 'em_servico')) desc,
            d.criado_em desc
   limit 1;
  insert into public.alertas_seguranca (pessoa_id, modo, pedido_id)
    values (eu, p_modo, v_pedido) returning id into alerta;
  return alerta;
end $$;

-- App: onde a pessoa está, enquanto o alerta vale. Falso = parar de mandar.
create function public.posicao_do_alerta(
  p_id uuid, p_lat double precision, p_lng double precision
) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  if p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'sem_localizacao';
  end if;
  update public.alertas_seguranca set
    latitude = p_lat, longitude = p_lng, posicao_em = now()
  where id = p_id and pessoa_id = private.minha_pessoa()
    and encerrado_em is null and tratado_em is null
    and criado_em > now() - make_interval(
          hours => private.config('alerta_posicao_horas', 4));
  return found;
end $$;

-- App: "Estou bem" ou o atendimento acabou.
create function public.encerrar_alerta(p_id uuid) returns void
language sql security definer set search_path = '' as $$
  update public.alertas_seguranca set encerrado_em = now()
   where id = p_id and pessoa_id = private.minha_pessoa()
     and encerrado_em is null
$$;

-- App: ao reabrir, os alertas que continuam valendo.
create function public.meus_alertas() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'modo', a.modo)
                            order by a.criado_em), '[]'::jsonb)
    from public.alertas_seguranca a
   where a.pessoa_id = private.minha_pessoa()
     and a.encerrado_em is null and a.tratado_em is null
     and a.criado_em > now() - make_interval(
           hours => private.config('alerta_posicao_horas', 4))
$$;

revoke execute on function public.acionar_alerta(text, uuid),
  public.posicao_do_alerta(uuid, double precision, double precision),
  public.encerrar_alerta(uuid), public.meus_alertas() from public, anon;
grant execute on function public.acionar_alerta(text, uuid),
  public.posicao_do_alerta(uuid, double precision, double precision),
  public.encerrar_alerta(uuid), public.meus_alertas() to authenticated;

-- ===== Painel do time (só quem está em time_tatu) =====

create function public.painel_alertas() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  return (select coalesce(jsonb_agg(x order by x.criado_em desc), '[]'::jsonb)
    from (
      select a.id, a.modo, a.criado_em, a.encerrado_em,
             a.latitude, a.longitude, a.posicao_em,
             p.nome, p.celular,
             o.nome as outro_nome, o.celular as outro_celular,
             d.profissao,
             concat_ws(', ', e.rua, e.numero, e.complemento, d.bairro, e.cidade)
               as endereco
        from public.alertas_seguranca a
        join public.pessoas p on p.id = a.pessoa_id
        left join public.pedidos d on d.id = a.pedido_id
        left join public.pessoas o on o.id =
          case a.modo when 'cliente' then d.profissional_id else d.cliente_id end
        left join public.enderecos_do_pedido e on e.pedido_id = d.id
       where a.tratado_em is null) x);
end $$;

create function public.painel_tratar_alerta(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  update public.alertas_seguranca set tratado_em = now(),
         tratado_por = lower(coalesce(auth.jwt() ->> 'email', ''))
   where id = p_id and tratado_em is null;
end $$;

revoke execute on function public.painel_alertas(),
  public.painel_tratar_alerta(uuid) from public, anon;
grant execute on function public.painel_alertas(),
  public.painel_tratar_alerta(uuid) to authenticated;

-- Alerta novo: e-mail ao time. Falha no e-mail nunca derruba o alerta.
create function private.avisar_time_alerta() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
begin
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/avisar-time',
    body := jsonb_build_object('alerta', new.id, 'pessoa_id', new.pessoa_id),
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 10000);
  return new;
exception when others then
  raise warning 'alerta %: e-mail ao time falhou: %', new.id, sqlerrm;
  return new;
end $$;
revoke execute on function private.avisar_time_alerta() from public;
create trigger avisar_time_alerta after insert on public.alertas_seguranca
  for each row execute function private.avisar_time_alerta();

-- Política: a posição do alerta fica por pouco tempo.
select cron.schedule('tatu-limpar-alertas', '50 4 * * *', $$
  update public.alertas_seguranca
     set latitude = null, longitude = null, posicao_em = null
   where latitude is not null and tratado_em < now() - make_interval(
           days => private.config('alerta_posicao_dias', 30))$$);

commit;
notify pgrst, 'reload schema';
