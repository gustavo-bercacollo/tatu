-- 25/12/2026 (issue #147, 2ª parte): a visita do plano fixo termina como o
-- atendimento avulso.
--
-- * RN-40: a foto do serviço pronto vai com "Concluir visita", para uma pasta
--   própria e privada (RN-199: só o suporte vê). PROVISÓRIO: só é exigida
--   aqui com plano_foto_obrigatoria = 1, quando todos tiverem o app novo; o
--   antigo não manda foto.
-- * RN-81/RN-250: "Ninguém atende" cobra só o deslocamento, 100% do
--   profissional, e conta como ausência do cliente (RN-82). Só perto do
--   endereço (RN-253): guarda a distância, nunca a posição.
-- * RN-146: o valor de cada visita fica registrado quando ela acaba. A
--   cobrança em si segue simulada, como no app todo (#89).
-- * RN-204: lembrete na véspera e 1 hora antes, para os dois.
--
-- Pode ser aplicada antes do app novo.
begin;

insert into public.configuracoes (chave, valor, sobre) values
  ('plano_foto_obrigatoria', 0, 'RN-40: 1 = o servidor só conclui a visita do plano com a foto. Ligar quando todos tiverem o app que manda a foto')
on conflict (chave) do nothing;

alter table public.visitas_plano
  add column foto text,
  add column foto_em timestamptz,
  add column km numeric,                 -- da saída até o endereço (RN-250)
  add column metros integer,             -- distância na última posição
  add column cobrado_centavos integer check (cobrado_centavos >= 0),
  add column lembretes text[] not null default '{}';

-- As já feitas valem o combinado.
update public.visitas_plano v set cobrado_centavos = p.valor_centavos
  from public.planos_fixos p where p.id = v.plano_id and v.situacao = 'feita';

-- A ausência agora também pode ser de uma visita do plano.
alter table public.ausencias drop constraint ausencias_pkey;
alter table public.ausencias
  alter column pedido_id drop not null,
  add column id uuid primary key default gen_random_uuid(),
  add column visita_id uuid unique references public.visitas_plano (id) on delete cascade,
  add constraint ausencias_pedido_unico unique (pedido_id),
  add constraint ausencias_de_uma_coisa check (num_nonnulls(pedido_id, visita_id) = 1);

-- ---------------------------------------------------------------------
-- A foto
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('visitas', 'visitas', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic'])
on conflict (id) do nothing;

-- Só o profissional do plano, com a visita em serviço, e poucas por visita.
create function private.envio_foto_da_visita(nome text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.visitas_plano v
      join public.planos_fixos p on p.id = v.plano_id
      where v.id = private.pasta(nome) and v.situacao = 'em_servico'
        and p.profissional_id = private.minha_pessoa())
    and (select count(*) from storage.objects
         where bucket_id = 'visitas'
           and name like split_part(nome, '/', 1) || '/%') < 5
$$;
create policy visitas_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'visitas' and private.envio_foto_da_visita(name));
create policy visitas_time_ver on storage.objects for select to authenticated
  using (bucket_id = 'visitas' and private.sou_do_time());

-- ---------------------------------------------------------------------
-- As funções do dia da visita, trocando só o que muda
-- ---------------------------------------------------------------------
do $$
declare
  def text;
  t record;
begin
  -- `agir_na_visita` ganha a foto: a de 3 campos sai, a nova aceita os dois.
  def := pg_get_functiondef('public.agir_na_visita(uuid, text, text)'::regprocedure);
  drop function public.agir_na_visita(uuid, text, text);
  def := replace(def, 'p_codigo text DEFAULT NULL::text)',
                      'p_codigo text DEFAULT NULL::text, p_foto text DEFAULT NULL::text)');
  execute def;

  -- A coluna nova se chama `metros`: a variável muda de nome.
  def := pg_get_functiondef('public.enviar_posicao_visita(uuid, double precision, double precision, integer)'::regprocedure);
  execute regexp_replace(def, '\mmetros\M', 'metros_agora', 'g');

  for t in select * from (values
    ('public.agir_na_visita(uuid, text, text, text)',
     'nome text;
begin',
     'nome text;
  custo integer;
  quando timestamptz;
begin'),
    -- RN-81: só o deslocamento, pela distância de quando ele saiu.
    ('public.agir_na_visita(uuid, text, text, text)',
     'update public.visitas_plano set situacao = ''nao_vai'', ausente = true
      where id = v.id;',
     'if v.metros > private.config(''espera_raio_metros'', 200) then
      raise exception ''longe_do_endereco'';
    end if;
    custo := private.taxa_deslocamento(coalesce(v.km, 0), p.valor_centavos);
    update public.visitas_plano set situacao = ''nao_vai'', ausente = true,
        terminou_em = now(), cobrado_centavos = custo
      where id = v.id;
    insert into public.ausencias (visita_id, cliente_id, profissional_id)
      values (v.id, p.cliente_id, p.profissional_id);'),
    ('public.agir_na_visita(uuid, text, text, text)',
     '''A visita de hoje não aconteceu e não foi cobrada.''',
     '''Você paga só o deslocamento: '' || private.reais_curto(custo) || ''.'''),
    -- RN-40 e RN-146.
    ('public.agir_na_visita(uuid, text, text, text)',
     'update public.visitas_plano set situacao = ''feita'', terminou_em = now()
      where id = v.id;',
     'if p_foto is not null then
      select o.created_at into quando from storage.objects o
        where o.bucket_id = ''visitas'' and o.name = p_foto
          and o.owner_id = (select auth.uid())::text
          and split_part(p_foto, ''/'', 1) = v.id::text;
      if not found then raise exception ''fotos_invalidas''; end if;
    elsif private.config(''plano_foto_obrigatoria'', 0) = 1 then
      raise exception ''falta_foto'';
    end if;
    update public.visitas_plano set situacao = ''feita'', terminou_em = now(),
        foto = p_foto, foto_em = quando, cobrado_centavos = p.valor_centavos
      where id = v.id;'),
    ('public.agir_na_visita(uuid, text, text, text)',
     '''Visita do plano fixo feita. Toque para ver.''',
     '''Visita do plano fixo · '' || private.reais_curto(p.valor_centavos) || ''. Toque para ver.'''),
    -- RN-250: a distância da 1ª posição depois de sair, que não muda mais.
    ('public.enviar_posicao_visita(uuid, double precision, double precision, integer)',
     '-- Sem rota,',
     'update public.visitas_plano x set metros = metros_agora,
      km = coalesce(x.km, metros_agora / 1000.0)
    where x.id = p_visita and metros_agora is not null;
  -- Na porta: a posição só serve para "Ninguém atende".
  if exists (select 1 from public.visitas_plano x
             where x.id = p_visita and x.chegou_em is not null) then
    return metros_agora;
  end if;
  -- Sem rota,'),
    ('public.enviar_posicao_visita(uuid, double precision, double precision, integer)',
     'and v.situacao = ''a_caminho'' and v.chegou_em is null',
     'and v.situacao = ''a_caminho'''),
    -- Fez e esqueceu de concluir: vale a visita.
    ('private.fechar_visitas()',
     'set situacao = ''feita'', terminou_em = now()',
     'set situacao = ''feita'', terminou_em = now(),
          cobrado_centavos = v.valor_centavos'),
    ('private.fechar_visitas()',
     'p.id as plano_id,',
     'p.id as plano_id, p.valor_centavos,'),
    -- A conta do período soma o que cada visita valeu. A comissão é só das
    -- feitas: o deslocamento vai inteiro para o profissional (RN-250).
    ('private.avancar_plano(uuid)',
     'total int;', 'total int;
  das_feitas int;'),
    ('private.avancar_plano(uuid)',
     'total := feitas * p.valor_centavos;',
     'select coalesce(sum(cobrado_centavos), 0),
           coalesce(sum(cobrado_centavos) filter (where situacao = ''feita''), 0)
      into total, das_feitas from public.visitas_plano
      where plano_id = p.id and dia >= p.inicio_periodo and dia < fim;'),
    ('private.avancar_plano(uuid)',
     'round(total * 0.10)', 'round(das_feitas * 0.10)'),
    ('private.avancar_plano(uuid)',
     'case when v.situacao = ''feita''
                           then p.valor_centavos end)',
     'v.cobrado_centavos, ''deslocamento'', v.ausente)'),
    ('public.meus_planos()',
     '''codigo_erros'', v.codigo_erros,',
     '''codigo_erros'', v.codigo_erros,
              ''cobrado_centavos'', v.cobrado_centavos,
              ''ausente'', v.ausente,')
  ) x(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado em %: %', t.funcao, t.antigo;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- RN-204: véspera e 1 hora antes, para os dois, como no retorno (RN-215).
-- Um de cada; plano confirmado em cima da hora não recebe o atrasado.
-- ---------------------------------------------------------------------
create function private.lembrar_visitas() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v record;
  qual text;
  titulo text;
begin
  for v in select x.id, x.dia, x.lembretes, p.id as plano_id, p.ativado_em,
                  p.horario, p.cliente_id, p.profissional_id
           from public.visitas_plano x
           join public.planos_fixos p on p.id = x.plano_id
           where x.situacao = 'agendada' and p.status = 'ativo'
             and x.dia > now() and x.dia <= now() + interval '24 hours'
           for update of x skip locked loop
    if v.dia <= now() + interval '1 hour' then
      qual := 'hora';
      continue when v.ativado_em > v.dia - interval '1 hour';
      titulo := 'em 1 hora';
    else
      qual := 'vespera';
      continue when v.ativado_em > v.dia - interval '24 hours';
      titulo := case when (v.dia at time zone 'America/Sao_Paulo')::date
                       = (now() at time zone 'America/Sao_Paulo')::date
                     then 'hoje' else 'amanhã' end
                || ' às ' || private.hora_curta(v.horario);
    end if;
    continue when qual = any (v.lembretes);
    update public.visitas_plano set lembretes = lembretes || qual where id = v.id;
    perform private.avisar(v.cliente_id, 'cliente', 'caminho',
      private.com_artigo(v.profissional_id) || ' vem ' || titulo,
      'Visita do plano fixo. Toque para ver.',
      jsonb_build_object('tela', 'plano', 'plano', v.plano_id),
      greatest(60, extract(epoch from v.dia - now())::int));
    perform private.avisar(v.profissional_id, 'profissional', 'caminho',
      'Visita ' || titulo,
      private.com_artigo(v.cliente_id) || ' espera você. Não vai? Avise pelo plano.',
      -- Outra tela: o app antigo abriria a do cliente.
      jsonb_build_object('tela', 'plano_profissional', 'plano', v.plano_id),
      greatest(60, extract(epoch from v.dia - now())::int));
  end loop;
end $$;
select cron.schedule('tatu-lembrar-visitas', '*/5 * * * *',
                     'select private.lembrar_visitas()');

revoke all on function private.lembrar_visitas() from public, anon, authenticated;
revoke all on function private.envio_foto_da_visita(text) from public, anon;
grant execute on function private.envio_foto_da_visita(text) to authenticated;
revoke all on function public.agir_na_visita(uuid, text, text, text) from public, anon;
grant execute on function public.agir_na_visita(uuid, text, text, text) to authenticated;

commit;
notify pgrst, 'reload schema';
