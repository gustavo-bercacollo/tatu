-- 09/12/2026: os tempos do chamado numa configuração única (RN-247).
-- RN-18: o chamado fica 90 s com o profissional (antes, 45 s fixos em três
-- lugares). RN-19: cada etapa do raio tem o próprio tempo (30 s), sem
-- depender do tempo do chamado. RN-339: "Só no começo" toca 30 s.

create table public.configuracoes (
  chave text primary key,
  valor integer not null,
  sobre text not null default ''
);
alter table public.configuracoes enable row level security;
-- O app lê (o relógio do card usa o mesmo número do servidor); só o
-- painel do Supabase muda.
create policy "todos leem" on public.configuracoes for select using (true);
grant select on public.configuracoes to anon, authenticated;

insert into public.configuracoes (chave, valor, sobre) values
  ('chamado_segundos', 90, 'RN-18: tempo do chamado com o profissional'),
  ('raio_etapa_segundos', 30, 'RN-19: tempo de cada etapa do raio (1, 2 e 3 km)'),
  ('som_comeco_segundos', 30, 'RN-339: "Só no começo" toca por este tempo');

create function private.config(p_chave text, p_padrao integer) returns integer
language sql stable security definer set search_path = '' as $$
  select coalesce((select valor from public.configuracoes where chave = p_chave),
                  p_padrao)
$$;
revoke execute on function private.config(text, integer) from public;

-- RN-19: 1 km, depois 2 km e 3 km, cada etapa com o próprio tempo.
create or replace function private.raio_da_busca(criado timestamptz)
returns double precision
language sql stable set search_path = '' as $$
  select case
    when now() - criado < make_interval(secs => private.config('raio_etapa_segundos', 30))
      then 1000.0
    when now() - criado < make_interval(secs => 2 * private.config('raio_etapa_segundos', 30))
      then 2000.0
    else 3000.0 end
$$;

-- RN-18: os chamados de agora, com os segundos que ainda faltam
-- ('restante') para o relógio do card começar do ponto certo.
create or replace function public.meus_chamados() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p uuid;
  prazo integer := private.config('chamado_segundos', 90);
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  update public.profissionais f set online = true
    where f.pessoa_id = eu and not f.online and f.verificacao = 'aprovada'
      and f.posicao is not null
      and f.posicao_em > now() - interval '15 minutes'
      and exists (select 1 from public.pessoas s
                  where s.id = eu and s.situacao = 'ativa');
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
                       where a.avaliado_id = d.cliente_id and a.conta_na_nota),
      'segundos', prazo,
      'restante', greatest(prazo - extract(epoch from now() - c.enviado_em)::integer, 1)
    ) order by c.enviado_em)
    from public.chamados c
    join public.pedidos d on d.id = c.pedido_id
    join public.pessoas s on s.id = d.cliente_id
    where c.profissional_id = eu and c.situacao = 'enviado'
      and d.situacao = 'buscando'
      and c.enviado_em > now() - make_interval(secs => prazo)), '[]'::jsonb);
end $$;

-- RN-336/RN-339: o aviso vale o tempo do chamado.
create or replace function private.aviso_novo_chamado() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
begin
  select * into d from public.pedidos where id = new.pedido_id;
  perform private.avisar(new.profissional_id, 'profissional', 'novo',
    'Novo chamado · ' || d.profissao
      || case when new.distancia_km is not null
           then ' · ' || replace(new.distancia_km::text, '.', ',') || ' km'
           else '' end,
    'Toque para ver o chamado.',
    jsonb_build_object('tela', 'chamado', 'pedido', d.id),
    private.config('chamado_segundos', 90));
  return null;
end $$;

-- RN-340: tira o aviso de quem ainda está com o chamado no prazo.
create or replace function private.aviso_chamado_fim() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  p uuid;
begin
  for p in select c.profissional_id from public.chamados c
           where c.pedido_id = new.id and c.situacao = 'enviado'
             and c.enviado_em > now()
               - make_interval(secs => private.config('chamado_segundos', 90))
             and c.profissional_id is distinct from new.profissional_id loop
    perform private.avisar(p, 'profissional', 'novo',
      'Este chamado não está mais disponível', '',
      jsonb_build_object('tela', 'chamado_fim', 'pedido', new.id), 60);
  end loop;
  return null;
end $$;
