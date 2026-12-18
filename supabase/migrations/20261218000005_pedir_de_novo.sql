-- RN-177 a RN-179 (issue #270): "Pedir de novo" à mesma pessoa. O chamado é
-- só dela por 2 minutos; se ela recusar, desistir ou não responder, vai
-- para os outros por perto. Antes, o servidor não sabia e chamava todos.
alter table public.pedidos
  add column so_para_id uuid references public.profissionais (pessoa_id)
    on delete set null,
  add column so_para_ate timestamptz;

insert into public.configuracoes (chave, valor)
  values ('so_para_segundos', 120) on conflict do nothing;

-- Quem é passa de criar_pedido para a linha nova pelo ajuste
-- `tatu.so_para` (vale só nesta transação), como a chave do toque.
create function private.so_para() returns trigger
language plpgsql set search_path = '' as $$
declare
  quem text := nullif(current_setting('tatu.so_para', true), '');
begin
  new.so_para_id := quem::uuid;
  new.so_para_ate := case when quem is not null then
    now() + make_interval(secs => private.config('so_para_segundos', 120)) end;
  return new;
end $$;
create trigger so_para before insert on public.pedidos
  for each row execute function private.so_para();

-- Igual à de 20261210000005, com a conversa de quem é chamado de novo.
drop function public.criar_pedido(text, text, text, text, text, text,
  double precision, double precision, uuid);
create function public.criar_pedido(
  p_profissao text,
  p_descricao text,
  p_modo text,
  p_bairro text,
  p_rua text,
  p_complemento text,
  p_lat double precision,
  p_lng double precision,
  p_chave uuid default null,
  p_conversa uuid default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  v uuid;
  quem uuid;
begin
  if p_chave is not null then
    select id into v from public.pedidos
      where cliente_id = eu and chave = p_chave;
    if v is not null then
      return v;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  if p_conversa is not null then
    -- Só quem já conversou com este cliente; senão, pedido normal.
    select profissional_id into quem from public.conversas
      where id = p_conversa and cliente_id = eu;
  end if;
  perform set_config('tatu.so_para', coalesce(quem::text, ''), true);
  return private.criar_pedido_base(p_profissao, p_descricao, p_modo, p_bairro,
    p_rua, p_complemento, p_lat, p_lng);
end $$;
revoke execute on function public.criar_pedido(text, text, text, text, text,
  text, double precision, double precision, uuid, uuid) from public, anon;
grant execute on function public.criar_pedido(text, text, text, text, text,
  text, double precision, double precision, uuid, uuid) to authenticated;

-- Quem recebe: nos 2 min, só ela, e na região inteira dela (sem esperar as
-- etapas do raio).
do $$
declare
  f regprocedure := 'private.distribuir_agora(uuid)';
  def text := pg_get_functiondef(f);
  t record;
begin
  for t in select * from (values
    ('f.pessoa_id <> d.cliente_id',
     'f.pessoa_id <> d.cliente_id
    and (d.so_para_ate is null or d.so_para_ate <= now()
         or f.pessoa_id = d.so_para_id)'),
    ('private.alcance_m(d.criado_em, f.raio_km)',
     'case when f.pessoa_id = d.so_para_id
           then least(f.raio_km * 1000.0, private.raio_maximo())
           else private.alcance_m(d.criado_em, f.raio_km) end')
  ) v(antigo, troca) loop
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só: %', t.antigo;
    end if;
    def := replace(def, t.antigo, t.troca);
  end loop;
  execute def;
end $$;

-- Recusou ou desistiu: abre para os outros na hora.
create function private.abrir_para_todos(p uuid, quem uuid) returns void
language sql security definer set search_path = '' as $$
  update public.pedidos set so_para_ate = now()
    where id = p and so_para_id = quem and so_para_ate > now()
$$;
revoke execute on function private.abrir_para_todos(uuid, uuid) from public;

create or replace function public.recusar_chamado(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  update public.chamados set situacao = 'recusado'
    where pedido_id = p_pedido and profissional_id = eu
      and situacao = 'enviado';
  if found then
    perform private.abrir_para_todos(p_pedido, eu);
    perform private.distribuir(p_pedido);
  end if;
end $$;

create or replace function public.desistir_chamado(p_pedido uuid) returns void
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
    perform private.abrir_para_todos(p_pedido, eu);
    perform private.distribuir(p_pedido);
  end if;
end $$;

-- Igual à de 20261217000005, com o prazo e a data do "Pedir de novo".
create or replace function public.meus_chamados() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  p uuid;
  prazo integer := private.config('chamado_segundos', 90);
  so_dela integer := private.config('so_para_segundos', 120);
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
      'cliente_foto', private.foto_de(d.cliente_id),
      'cliente_genero', s.genero,
      'cliente_pedidos', (select count(*) from public.pedidos o
                          where o.cliente_id = d.cliente_id and o.situacao = 'concluido'),
      'cliente_nota', (select round(avg(a.nota)::numeric, 1) from public.avaliacoes a
                       where a.avaliado_id = d.cliente_id and a.conta_na_nota),
      -- RN-178: o último serviço que este profissional fez para o cliente.
      'de_novo_em', case when x.dele then
        (select max(o.concluido_em) from public.pedidos o
          where o.cliente_id = d.cliente_id and o.profissional_id = eu
            and o.situacao = 'concluido') end,
      'segundos', x.tempo,
      'restante', greatest(x.tempo - extract(epoch from now() - c.enviado_em)::integer, 1)
    ) order by c.enviado_em)
    from public.chamados c
    join public.pedidos d on d.id = c.pedido_id
    join public.pessoas s on s.id = d.cliente_id
    cross join lateral (select
      coalesce(d.so_para_id = eu and d.so_para_ate > now(), false) as dele,
      case when d.so_para_id = eu and d.so_para_ate > now()
           then so_dela else prazo end as tempo) x
    where c.profissional_id = eu and c.situacao = 'enviado'
      and d.situacao = 'buscando'
      and c.enviado_em > now() - make_interval(secs => x.tempo)), '[]'::jsonb);
end $$;

notify pgrst, 'reload schema';
