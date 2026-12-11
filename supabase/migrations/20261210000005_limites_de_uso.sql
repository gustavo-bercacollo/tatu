-- 10/12/2026 · Limites de uso contra abuso e excesso (regras v82: RN-344 a
-- RN-353; docs/seguranca/limites-de-uso.md).
--
-- Princípios (RN-344): o limite vale aqui no servidor; o app só avisa
-- antes. Todo número fica em `public.configuracoes` (RN-247). Segurança
-- nunca é limitada. Passar do limite não pune: a pessoa espera.
--
-- Como o aviso chega ao app: `raise` com sqlstate 'PT429' (o PostgREST
-- devolve HTTP 429), a mensagem é o código do aviso (ex.: 'muitos_pedidos')
-- e o detalhe é {"libera_em": "<ISO>"} (nulo quando não libera sozinho).
--
-- Os limites ficam em gatilhos nas tabelas (valem para qualquer caminho
-- de escrita) e só contam o que a própria pessoa faz: o que o servidor
-- faz sozinho (pg_cron, offline automático) nunca é recusado.
--
-- Fora desta migração (anotado no PROGRESSO.md): e-mail do código (Edge
-- Function `enviar-email`), apagar arquivo não usado em 24 h (precisa da
-- API do Storage), erros e consultas de CPF (chegam com a Receita, #90),
-- alerta ao time (ainda não há canal do time).

-- ---------------------------------------------------------------------
-- 1. Números (RN-247). Valor negativo desliga o limite.
-- ---------------------------------------------------------------------
insert into public.configuracoes (chave, valor, sobre) values
  ('limite_pedidos_hora', 5, 'RN-248/RN-346: pedidos novos por hora'),
  ('limite_pedidos_abertos', 3, 'RN-346: pedidos abertos ao mesmo tempo'),
  ('limite_mensagens_minuto', 20, 'RN-347: mensagens por minuto na mesma conversa'),
  ('limite_mensagens_dia', 500, 'RN-347: mensagens por dia, todas as conversas'),
  ('limite_arquivos_10min', 10, 'RN-347: arquivos a cada 10 min na mesma conversa'),
  ('limite_arquivos_chat', 100, 'RN-347: arquivos no chat de um pedido'),
  ('limite_enderecos_hora', 30, 'RN-350: endereços salvos ou mudados por hora'),
  ('limite_contatos_dia', 10, 'RN-349: contatos de confiança adicionados por dia'),
  ('limite_sms_mesma_pessoa_dias', 30, 'RN-349: dias entre SMS de aviso da mesma pessoa ao mesmo número'),
  ('limite_sms_numero_dia', 3, 'RN-349: SMS do Tatu por dia para o mesmo número'),
  ('limite_trocas_online_hora', 30, 'RN-350: trocas entre online e offline por hora'),
  ('limite_posicao_segundos', 60, 'RN-350: intervalo mínimo entre posições'),
  ('limite_cadastro_hora', 20, 'RN-350: cadastro de profissional salvo por hora'),
  ('limite_verificacao_dia', 5, 'RN-350: envios de documento e selfie por dia'),
  ('limite_fotos_perfil_dia', 10, 'RN-350: fotos do perfil por dia'),
  ('limite_aparelhos_push', 10, 'RN-350: aparelhos para aviso por pessoa'),
  ('limite_distribuir_segundos', 5, 'RN-352: intervalo mínimo da busca de profissionais do pedido'),
  ('limite_avisos_mensagem_segundos', 10, 'RN-347: intervalo mínimo entre avisos da mesma conversa'),
  ('limite_arquivos_dia', 60, 'RN-351: arquivos enviados por pessoa por dia'),
  ('limite_megas_dia', 300, 'RN-351: megabytes enviados por pessoa por dia'),
  ('limite_arquivos_pedido', 15, 'RN-351: arquivos na pasta do pedido (5 + 10 do retorno)'),
  ('limite_geral_conta_minuto', 300, 'RN-352: chamadas por minuto por conta'),
  ('limite_geral_aparelho_minuto', 60, 'RN-353: chamadas por minuto por aparelho, sem conta'),
  ('limite_geral_ip_minuto', 600, 'RN-353: chamadas por minuto por IP, sem conta'),
  ('limite_cache_regiao_segundos', 30, 'RN-353: mesma região repete a resposta')
on conflict (chave) do nothing;

-- ---------------------------------------------------------------------
-- 2. Contador
-- ---------------------------------------------------------------------
create table private.limites_uso (
  acao text not null,
  chave text not null,
  em timestamptz not null default now()
);
create index on private.limites_uso (acao, chave, em);

-- Meia-noite de hoje em Brasília ("no dia" = 00:00 a 23:59).
create function private.inicio_do_dia() returns timestamptz
language sql stable set search_path = '' as $$
  select date_trunc('day', now() at time zone 'America/Sao_Paulo')
         at time zone 'America/Sao_Paulo'
$$;

-- O aviso de limite: código + quando libera (nulo = não libera sozinho).
create function private.recusar(p_codigo text, p_libera timestamptz)
returns void
language plpgsql set search_path = '' as $$
begin
  raise exception using
    errcode = 'PT429',
    message = p_codigo,
    detail = jsonb_build_object('libera_em', p_libera)::text;
end $$;

-- Confere um limite sem contar. Janela em segundos; 0 = "no dia".
-- Passou: recusa com a hora em que a ação mais antiga sai da janela.
create function private.checar_limite(
  p_acao text, p_chave text, p_maximo integer, p_janela integer, p_codigo text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  inicio timestamptz;
  n integer;
  libera timestamptz;
begin
  if p_chave is null or p_maximo < 0 then
    return;
  end if;
  perform pg_advisory_xact_lock(hashtext(p_acao || ':' || p_chave));
  inicio := case when p_janela > 0 then now() - make_interval(secs => p_janela)
                 else private.inicio_do_dia() end;
  select count(*) into n from private.limites_uso
    where acao = p_acao and chave = p_chave and em > inicio;
  if n < p_maximo then
    return;
  end if;
  if p_janela > 0 then
    select em + make_interval(secs => p_janela) into libera
      from private.limites_uso
      where acao = p_acao and chave = p_chave and em > inicio
      order by em offset (n - p_maximo) limit 1;
  else
    libera := private.inicio_do_dia() + interval '1 day';
  end if;
  perform private.recusar(p_codigo, libera);
end $$;

create function private.contar_uso(p_acao text, p_chave text) returns void
language sql security definer set search_path = '' as $$
  insert into private.limites_uso (acao, chave) values (p_acao, p_chave)
$$;

-- Limpeza: o maior limite olha 1 dia para trás.
select cron.schedule('tatu-limpar-limites', '17 * * * *',
  $$delete from private.limites_uso where em < now() - interval '2 days'$$);

-- Quem fez a ação é a própria pessoa logada (o servidor sozinho não conta).
create function private.sou(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(p = private.minha_pessoa(), false)
$$;

-- ---------------------------------------------------------------------
-- 3. Limites por ação (gatilhos)
-- ---------------------------------------------------------------------

-- RN-248/RN-346: 5 pedidos por hora e até 3 abertos.
create function private.limitar_pedido() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou(new.cliente_id) then
    return new;
  end if;
  if (select count(*) from public.pedidos
      where cliente_id = new.cliente_id
        and situacao not in ('concluido', 'cancelado', 'sem_acordo'))
     >= private.config('limite_pedidos_abertos', 3)
     and private.config('limite_pedidos_abertos', 3) >= 0 then
    perform private.recusar('pedidos_abertos', null);
  end if;
  perform private.checar_limite('pedido', new.cliente_id::text,
    private.config('limite_pedidos_hora', 5), 3600, 'muitos_pedidos');
  perform private.contar_uso('pedido', new.cliente_id::text);
  return new;
end $$;
create trigger limitar_pedido before insert on public.pedidos
  for each row execute function private.limitar_pedido();

-- RN-347: mensagens (20/min na conversa, 500/dia) e arquivos (10 a cada
-- 10 min na conversa, 100 no chat do pedido).
create function private.limitar_mensagem() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  conversa text := new.autor_id::text || ':' || new.conversa_id::text;
begin
  if not private.sou(new.autor_id) then
    return new;
  end if;
  if new.anexo is null then
    perform private.checar_limite('mensagem_conversa', conversa,
      private.config('limite_mensagens_minuto', 20), 60, 'muitas_mensagens');
    perform private.checar_limite('mensagem', new.autor_id::text,
      private.config('limite_mensagens_dia', 500), 0, 'mensagens_do_dia');
    perform private.contar_uso('mensagem_conversa', conversa);
    perform private.contar_uso('mensagem', new.autor_id::text);
  else
    if new.pedido_id is not null
       and private.config('limite_arquivos_chat', 100) >= 0
       and (select count(*) from public.mensagens
            where pedido_id = new.pedido_id and anexo is not null)
           >= private.config('limite_arquivos_chat', 100) then
      perform private.recusar('arquivos_do_chat', null);
    end if;
    perform private.checar_limite('arquivo_conversa', conversa,
      private.config('limite_arquivos_10min', 10), 600, 'muitos_arquivos');
    perform private.contar_uso('arquivo_conversa', conversa);
  end if;
  return new;
end $$;
create trigger limitar_mensagem before insert on public.mensagens
  for each row execute function private.limitar_mensagem();

-- RN-350: 30 gravações de endereço por hora.
create function private.limitar_endereco() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou(new.pessoa_id) then
    return new;
  end if;
  perform private.checar_limite('endereco', new.pessoa_id::text,
    private.config('limite_enderecos_hora', 30), 3600, 'muitos_enderecos');
  perform private.contar_uso('endereco', new.pessoa_id::text);
  return new;
end $$;
create trigger limitar_endereco before insert or update on public.enderecos
  for each row execute function private.limitar_endereco();

-- RN-349: 10 contatos adicionados por dia (mesmo se removidos depois).
create function private.limitar_contato() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou(new.pessoa_id) then
    return new;
  end if;
  perform private.checar_limite('contato', new.pessoa_id::text,
    private.config('limite_contatos_dia', 10), 0, 'muitos_contatos');
  perform private.contar_uso('contato', new.pessoa_id::text);
  return new;
end $$;
create trigger limitar_contato before insert on public.contatos_confianca
  for each row execute function private.limitar_contato();

-- RN-349: SMS. O mesmo número recebe no máximo 1 SMS de aviso da mesma
-- pessoa a cada 30 dias (tirar e pôr de novo não manda outro) e 3 do Tatu
-- por dia. Sem aviso: o contato é salvo e o SMS só não sai. O registro
-- fica à parte porque apagar o contato apaga o `sms_saida` dele.
create table private.sms_registro (
  pessoa_id uuid not null,
  celular_hash text not null,
  em timestamptz not null default now()
);
create index on private.sms_registro (celular_hash, em);

create function private.limitar_sms() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  quem uuid;
  h text := private.hash_celular(new.celular);
begin
  select pessoa_id into quem from public.contatos_confianca
    where id = new.contato_id;
  if exists (select 1 from private.sms_registro
             where celular_hash = h and pessoa_id = quem
               and em > now() - make_interval(days =>
                 private.config('limite_sms_mesma_pessoa_dias', 30))) then
    return null;
  end if;
  if (select count(*) from private.sms_registro
      where celular_hash = h and em > private.inicio_do_dia())
     >= private.config('limite_sms_numero_dia', 3) then
    return null;
  end if;
  insert into private.sms_registro (pessoa_id, celular_hash) values (quem, h);
  return new;
end $$;
create trigger limitar_sms before insert on public.sms_saida
  for each row execute function private.limitar_sms();

-- RN-350: profissional. 30 trocas online/offline por hora; posição no
-- máximo 1 por minuto (a mais nova é ignorada, sem aviso).
create function private.limitar_online() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou(new.pessoa_id) then
    return new;
  end if;
  if old.online is distinct from new.online then
    perform private.checar_limite('online', new.pessoa_id::text,
      private.config('limite_trocas_online_hora', 30), 3600,
      'muitas_trocas_online');
    perform private.contar_uso('online', new.pessoa_id::text);
  elsif old.online and new.online and old.posicao_em is not null
        and old.posicao_em > now() - make_interval(secs =>
          private.config('limite_posicao_segundos', 60)) then
    new.posicao := old.posicao;
    new.posicao_em := old.posicao_em;
  end if;
  return new;
end $$;
create trigger limitar_online before update of online, posicao
  on public.profissionais
  for each row execute function private.limitar_online();

-- RN-350: cadastro de profissional salvo 20 vezes por hora.
create function private.limitar_cadastro() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou(new.pessoa_id) then
    return new;
  end if;
  perform private.checar_limite('cadastro', new.pessoa_id::text,
    private.config('limite_cadastro_hora', 20), 3600,
    'muitas_alteracoes_cadastro');
  perform private.contar_uso('cadastro', new.pessoa_id::text);
  return new;
end $$;
create trigger limitar_cadastro before insert or update of pix_tipo, chave_pix
  on public.profissionais
  for each row execute function private.limitar_cadastro();

-- RN-350: documento e selfie, 5 envios por dia.
create function private.limitar_verificacao() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou(new.pessoa_id) then
    return new;
  end if;
  perform private.checar_limite('verificacao', new.pessoa_id::text,
    private.config('limite_verificacao_dia', 5), 0,
    'muitos_envios_verificacao');
  perform private.contar_uso('verificacao', new.pessoa_id::text);
  return new;
end $$;
create trigger limitar_verificacao
  before update of documento_frente, documento_verso, selfie
  on public.profissionais
  for each row execute function private.limitar_verificacao();

-- RN-350: foto do perfil, 10 trocas por dia.
create function private.limitar_foto_perfil() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not private.sou(new.id) or new.foto_url is null
     or new.foto_url is not distinct from old.foto_url then
    return new;
  end if;
  perform private.checar_limite('foto_perfil', new.id::text,
    private.config('limite_fotos_perfil_dia', 10), 0, 'muitas_fotos_perfil');
  perform private.contar_uso('foto_perfil', new.id::text);
  return new;
end $$;
create trigger limitar_foto_perfil before update of foto_url on public.pessoas
  for each row execute function private.limitar_foto_perfil();

-- RN-350: até 10 aparelhos para aviso; o 11º tira o mais antigo.
create function private.limitar_aparelhos() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.aparelhos_push
  where pessoa_id = new.pessoa_id
    and endpoint not in (
      select endpoint from public.aparelhos_push
      where pessoa_id = new.pessoa_id
      order by criado_em desc
      limit greatest(private.config('limite_aparelhos_push', 10), 1));
  return null;
end $$;
create trigger limitar_aparelhos after insert or update on public.aparelhos_push
  for each row execute function private.limitar_aparelhos();

-- ---------------------------------------------------------------------
-- 4. Busca de profissionais do pedido: no máximo 1 vez a cada 5 s
--    (o app acompanha a cada 3 s; RN-352).
-- ---------------------------------------------------------------------
alter table public.pedidos add column distribuido_em timestamptz;

alter function private.distribuir(uuid) rename to distribuir_agora;
revoke execute on function private.distribuir_agora(uuid) from public, authenticated;

create function private.distribuir(p uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.pedidos set distribuido_em = now()
    where id = p
      and (distribuido_em is null
           or distribuido_em <= now() - make_interval(secs =>
                private.config('limite_distribuir_segundos', 5)));
  if found then
    perform private.distribuir_agora(p);
  end if;
end $$;
revoke execute on function private.distribuir(uuid) from public;
grant execute on function private.distribuir(uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 5. Avisos de mensagem: no máximo 1 a cada 10 s por conversa; as outras
--    entram no mesmo aviso ("Luiza mandou 3 mensagens"; RN-347).
-- ---------------------------------------------------------------------
create or replace function private.aviso_mensagem() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  c public.conversas;
  para uuid;
  modo text;
  ultimo public.avisos_push;
  n integer;
begin
  if new.autor_id is null then
    return null;
  end if;
  select * into c from public.conversas where id = new.conversa_id;
  para := case when new.autor_id = c.cliente_id then c.profissional_id
               else c.cliente_id end;
  modo := case when para = c.profissional_id then 'profissional' else 'cliente' end;
  select * into ultimo from public.avisos_push
    where pessoa_id = para
      and dados->>'tela' = 'chat'
      and dados->>'pedido' = new.pedido_id::text
      and criado_em > now() - make_interval(secs =>
        private.config('limite_avisos_mensagem_segundos', 10))
    order by criado_em desc limit 1;
  if ultimo.id is null then
    perform private.avisar(para, modo,
      case when modo = 'profissional' then 'respondeu' else 'mensagens' end,
      private.primeiro_nome(new.autor_id, 'Mensagem nova'),
      case when new.anexo is not null then 'Enviou uma foto.'
           else left(new.texto, 120) end,
      jsonb_build_object('tela', 'chat', 'pedido', new.pedido_id));
  elsif ultimo.enviado_em is null then
    -- Ainda na fila: junta no mesmo aviso.
    n := coalesce((ultimo.dados->>'n')::integer, 1) + 1;
    update public.avisos_push set
      corpo = private.primeiro_nome(new.autor_id, 'Alguém')
              || ' mandou ' || n || ' mensagens',
      dados = dados || jsonb_build_object('n', n)
    where id = ultimo.id;
  else
    -- O último já saiu há menos de 10 s: este espera na fila e sai na
    -- revisão de cada minuto (as próximas entram nele).
    insert into public.avisos_push (pessoa_id, titulo, corpo, dados)
      values (para, left(private.primeiro_nome(new.autor_id, 'Mensagem nova'), 120),
              case when new.anexo is not null then 'Enviou uma foto.'
                   else left(new.texto, 120) end,
              jsonb_build_object('tela', 'chat', 'pedido', new.pedido_id,
                                 'modo', modo));
  end if;
  return null;
end $$;

-- ---------------------------------------------------------------------
-- 6. Chave única (RN-352): o mesmo toque (ou a internet que voltou) nunca
--    cria duas coisas. A função recebe `p_chave`; se já existe, devolve o
--    mesmo resultado. As funções de antes ficam como "_base" (privadas).
-- ---------------------------------------------------------------------
alter table public.pedidos add column chave uuid;
alter table public.pedidos add constraint pedidos_chave_unica unique (cliente_id, chave);
alter table public.mensagens add column chave uuid;
alter table public.mensagens add constraint mensagens_chave_unica unique (autor_id, chave);
alter table public.propostas add column chave uuid;
alter table public.propostas add constraint propostas_chave_unica unique (autor_id, chave);
alter table public.contatos_confianca add column chave uuid;
alter table public.contatos_confianca add constraint contatos_chave_unica unique (pessoa_id, chave);

-- A chave do toque passa da função para a linha nova pelo ajuste
-- `tatu.chave` (vale só nesta transação).
create function private.por_chave() returns trigger
language plpgsql set search_path = '' as $$
declare
  ch text := nullif(current_setting('tatu.chave', true), '');
begin
  if ch is not null and new.chave is null then
    new.chave := ch::uuid;
  end if;
  return new;
end $$;
create trigger por_chave before insert on public.pedidos
  for each row execute function private.por_chave();
create trigger por_chave before insert on public.mensagens
  for each row execute function private.por_chave();
create trigger por_chave before insert on public.propostas
  for each row execute function private.por_chave();
create trigger por_chave before insert on public.contatos_confianca
  for each row execute function private.por_chave();

-- criar_pedido
alter function public.criar_pedido(text, text, text, text, text, text,
  double precision, double precision) set schema private;
alter function private.criar_pedido(text, text, text, text, text, text,
  double precision, double precision) rename to criar_pedido_base;
revoke execute on function private.criar_pedido_base(text, text, text, text,
  text, text, double precision, double precision) from public, anon, authenticated;

create function public.criar_pedido(
  p_profissao text,
  p_descricao text,
  p_modo text,
  p_bairro text,
  p_rua text,
  p_complemento text,
  p_lat double precision,
  p_lng double precision,
  p_chave uuid default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v uuid;
begin
  if p_chave is not null then
    select id into v from public.pedidos
      where cliente_id = private.minha_pessoa() and chave = p_chave;
    if v is not null then
      return v;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  return private.criar_pedido_base(p_profissao, p_descricao, p_modo, p_bairro,
    p_rua, p_complemento, p_lat, p_lng);
end $$;
revoke execute on function public.criar_pedido(text, text, text, text, text,
  text, double precision, double precision, uuid) from anon;

-- enviar_mensagem
alter function public.enviar_mensagem(uuid, text) set schema private;
alter function private.enviar_mensagem(uuid, text) rename to enviar_mensagem_base;
revoke execute on function private.enviar_mensagem_base(uuid, text)
  from public, anon, authenticated;

create function public.enviar_mensagem(p_pedido uuid, p_texto text,
                                       p_chave uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_chave is not null then
    if exists (select 1 from public.mensagens
               where autor_id = private.minha_pessoa() and chave = p_chave) then
      return;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  perform private.enviar_mensagem_base(p_pedido, p_texto);
end $$;
revoke execute on function public.enviar_mensagem(uuid, text, uuid) from anon;

-- enviar_foto
alter function public.enviar_foto(uuid, text) set schema private;
alter function private.enviar_foto(uuid, text) rename to enviar_foto_base;
revoke execute on function private.enviar_foto_base(uuid, text)
  from public, anon, authenticated;

create function public.enviar_foto(p_pedido uuid, p_caminho text,
                                   p_chave uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_chave is not null then
    if exists (select 1 from public.mensagens
               where autor_id = private.minha_pessoa() and chave = p_chave) then
      return;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  perform private.enviar_foto_base(p_pedido, p_caminho);
end $$;
revoke execute on function public.enviar_foto(uuid, text, uuid) from anon;

-- enviar_valor
alter function public.enviar_valor(uuid, integer, integer) set schema private;
alter function private.enviar_valor(uuid, integer, integer) rename to enviar_valor_base;
revoke execute on function private.enviar_valor_base(uuid, integer, integer)
  from public, anon, authenticated;

create function public.enviar_valor(
  p_pedido uuid,
  p_visita_centavos integer,
  p_servico_centavos integer,
  p_chave uuid default null
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_chave is not null then
    if exists (select 1 from public.propostas
               where autor_id = private.minha_pessoa() and chave = p_chave) then
      return;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  perform private.enviar_valor_base(p_pedido, p_visita_centavos,
                                    p_servico_centavos);
end $$;
revoke execute on function public.enviar_valor(uuid, integer, integer, uuid)
  from anon;

-- adicionar_contato
alter function public.adicionar_contato(text, text, text) set schema private;
alter function private.adicionar_contato(text, text, text)
  rename to adicionar_contato_base;
revoke execute on function private.adicionar_contato_base(text, text, text)
  from public, anon, authenticated;

create function public.adicionar_contato(
  p_nome text, p_celular text, p_relacao text, p_chave uuid default null
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  c public.contatos_confianca;
begin
  if p_chave is not null then
    select * into c from public.contatos_confianca
      where pessoa_id = private.minha_pessoa() and chave = p_chave;
    if c.id is not null then
      return private.contato_json(c);
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  return private.adicionar_contato_base(p_nome, p_celular, p_relacao);
end $$;
revoke execute on function public.adicionar_contato(text, text, text, uuid)
  from anon;

-- ---------------------------------------------------------------------
-- 7. Funções abertas (sem conta): a mesma região repete a resposta por
--    30 s (RN-353). Passam a "volatile" para o limite geral contar.
-- ---------------------------------------------------------------------
create table private.cache_respostas (
  chave text primary key,
  resposta jsonb not null,
  em timestamptz not null default now()
);

alter function public.perto_de_mim(double precision, double precision)
  set schema private;
alter function private.perto_de_mim(double precision, double precision)
  rename to perto_de_mim_calculo;
revoke execute on function private.perto_de_mim_calculo(double precision,
  double precision) from public, anon, authenticated;

create function public.perto_de_mim(p_lat double precision, p_lng double precision)
returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  ch text := 'perto:' || round(p_lat::numeric, 3) || ':' || round(p_lng::numeric, 3);
  r jsonb;
begin
  select resposta into r from private.cache_respostas
    where chave = ch and em > now() - make_interval(secs =>
      private.config('limite_cache_regiao_segundos', 30));
  if r is not null then
    return r;
  end if;
  r := private.perto_de_mim_calculo(p_lat, p_lng);
  begin
    insert into private.cache_respostas (chave, resposta) values (ch, r)
      on conflict (chave) do update set resposta = excluded.resposta, em = now();
  exception when others then
    null; -- leitura pura (GET): só não guarda.
  end;
  return r;
end $$;
grant execute on function public.perto_de_mim(double precision, double precision)
  to anon, authenticated;

alter function public.a_distancia_agora(text) set schema private;
alter function private.a_distancia_agora(text) rename to a_distancia_calculo;
revoke execute on function private.a_distancia_calculo(text)
  from public, anon, authenticated;

create function public.a_distancia_agora(p_profissao text default null)
returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  ch text := 'distancia:' || coalesce(p_profissao, '');
  r jsonb;
begin
  select resposta into r from private.cache_respostas
    where chave = ch and em > now() - make_interval(secs =>
      private.config('limite_cache_regiao_segundos', 30));
  if r is not null then
    return r;
  end if;
  r := private.a_distancia_calculo(p_profissao);
  begin
    insert into private.cache_respostas (chave, resposta) values (ch, r)
      on conflict (chave) do update set resposta = excluded.resposta, em = now();
  exception when others then
    null; -- leitura pura (GET): só não guarda.
  end;
  return r;
end $$;
grant execute on function public.a_distancia_agora(text) to anon, authenticated;

select cron.schedule('tatu-limpar-cache', '*/10 * * * *',
  $$delete from private.cache_respostas where em < now() - interval '10 minutes'$$);

-- ---------------------------------------------------------------------
-- 8. Limite geral (RN-352/RN-353): roda antes de toda chamada da API.
--    300/min por conta; sem conta, 60/min por aparelho (cabeçalho
--    x-aparelho) e 600/min por IP. Leitura pura (GET e função stable) roda
--    só para leitura e não conta. Qualquer erro aqui que não seja o limite
--    é ignorado: o limite nunca derruba o app.
-- ---------------------------------------------------------------------
create table private.uso_minuto (
  chave text not null,
  minuto timestamptz not null,
  n integer not null default 1,
  primary key (chave, minuto)
);

create function private.contar_minuto(p_chave text, p_maximo integer)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  m timestamptz := date_trunc('minute', now());
  n integer;
begin
  if p_chave is null or p_maximo < 0 then
    return;
  end if;
  insert into private.uso_minuto (chave, minuto) values (p_chave, m)
    on conflict (chave, minuto) do update set n = private.uso_minuto.n + 1
    returning private.uso_minuto.n into n;
  if n > p_maximo then
    perform private.recusar('muitas_acoes', m + interval '1 minute');
  end if;
end $$;

create function public.limite_geral() returns void
language plpgsql security definer set search_path = '' as $$
declare
  h jsonb;
  eu uuid;
  aparelho text;
  ip text;
begin
  if current_setting('transaction_read_only', true) = 'on' then
    return;
  end if;
  begin
    h := nullif(current_setting('request.headers', true), '')::jsonb;
    eu := auth.uid();
    if eu is not null then
      perform private.contar_minuto('conta:' || eu,
        private.config('limite_geral_conta_minuto', 300));
    else
      aparelho := left(nullif(h->>'x-aparelho', ''), 80);
      ip := nullif(btrim(split_part(coalesce(h->>'x-forwarded-for', ''), ',', 1)), '');
      if aparelho is not null then
        perform private.contar_minuto('aparelho:' || aparelho,
          private.config('limite_geral_aparelho_minuto', 60));
      end if;
      if ip is not null then
        perform private.contar_minuto('ip:' || ip,
          private.config('limite_geral_ip_minuto', 600));
      end if;
    end if;
  exception when others then
    if sqlstate = 'PT429' then
      raise;
    end if;
  end;
end $$;
revoke execute on function public.limite_geral() from public, anon, authenticated;
-- Roda com o papel de cada chamada: os do app e o da chave de serviço
-- (Edge Functions). Sem o último, as funções do servidor são barradas.
grant execute on function public.limite_geral()
  to authenticator, anon, authenticated, service_role;

select cron.schedule('tatu-limpar-uso-minuto', '*/5 * * * *',
  $$delete from private.uso_minuto where minuto < now() - interval '5 minutes'$$);

alter role authenticator set pgrst.db_pre_request = 'public.limite_geral';
notify pgrst, 'reload config';

-- ---------------------------------------------------------------------
-- 9. Storage (RN-351): 60 arquivos e 300 MB por pessoa por dia; 15 na
--    pasta do pedido; chat com 25 MB, PDF e vídeo curto.
--    (Perfil 2 e verificação 6 por pessoa ficam para quando houver a
--    limpeza de arquivo não usado; sem ela, a pessoa travaria.)
-- ---------------------------------------------------------------------
create function private.posso_enviar_arquivo(p_bucket text, p_nome text)
returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  n integer;
  bytes bigint;
begin
  select count(*), coalesce(sum((metadata->>'size')::bigint), 0)
    into n, bytes
    from storage.objects
    where owner_id = auth.uid()::text and created_at >= private.inicio_do_dia();
  if n >= private.config('limite_arquivos_dia', 60)
     or bytes >= private.config('limite_megas_dia', 300)::bigint * 1048576 then
    perform private.recusar('arquivos_do_dia',
      private.inicio_do_dia() + interval '1 day');
  end if;
  if p_bucket = 'pedidos'
     and (select count(*) from storage.objects
          where bucket_id = 'pedidos'
            and name like split_part(p_nome, '/', 1) || '/%')
         >= private.config('limite_arquivos_pedido', 15) then
    return false;
  end if;
  if p_bucket = 'chat'
     and (select count(*) from storage.objects
          where bucket_id = 'chat'
            and name like split_part(p_nome, '/', 1) || '/%')
         >= private.config('limite_arquivos_chat', 100) then
    perform private.recusar('arquivos_do_chat', null);
  end if;
  return true;
end $$;
grant execute on function private.posso_enviar_arquivo(text, text) to authenticated;
grant execute on function private.inicio_do_dia() to authenticated;
grant execute on function private.recusar(text, timestamptz) to authenticated;

create policy limite_de_arquivos on storage.objects as restrictive
  for insert to authenticated
  with check (private.posso_enviar_arquivo(bucket_id, name));

update storage.buckets
  set file_size_limit = 26214400,
      allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp',
        'image/heic', 'application/pdf', 'video/mp4', 'video/quicktime']
  where id = 'chat';

-- ---------------------------------------------------------------------
-- 10. `enviar-avisos` passa a exigir um segredo que só o banco conhece
--     (no Vault). A função recusa sem ele assim que o segredo
--     AVISOS_SEGREDO estiver nas Edge Functions (passo do Gustavo).
-- ---------------------------------------------------------------------
select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'),
                           'avisos_segredo',
                           'Cabeçalho x-tatu-segredo da Edge Function enviar-avisos')
where not exists (select 1 from vault.secrets where name = 'avisos_segredo');

create or replace function private.mandar_avisos() returns void
language plpgsql security definer set search_path = '' as $$
declare
  segredo text;
begin
  select decrypted_secret into segredo from vault.decrypted_secrets
    where name = 'avisos_segredo';
  perform net.http_post(
    url := 'https://qtnbnzkitctrywskjlcj.supabase.co/functions/v1/enviar-avisos',
    body := '{}'::jsonb,
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-tatu-segredo', coalesce(segredo, '')),
    timeout_milliseconds := 10000);
end $$;
revoke execute on function private.mandar_avisos() from public;

-- ---------------------------------------------------------------------
-- 11. Código por e-mail (RN-345): o gancho de envio de e-mail (Edge
--     Function `enviar-email`) conta aqui os envios por endereço.
--     Só a chave de serviço chama.
-- ---------------------------------------------------------------------
insert into public.configuracoes (chave, valor, sobre) values
  ('limite_codigos_15min', 3, 'RN-345: códigos pedidos a cada 15 min por e-mail'),
  ('limite_codigos_dia', 10, 'RN-345: códigos pedidos por dia por e-mail')
on conflict (chave) do nothing;

create function public.contar_codigo_email(p_email text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  ch text := lower(btrim(p_email));
  detalhe text;
begin
  perform private.checar_limite('codigo_email', ch,
    private.config('limite_codigos_15min', 3), 900, 'muitos_codigos');
  perform private.checar_limite('codigo_email', ch,
    private.config('limite_codigos_dia', 10), 0, 'muitos_codigos');
  perform private.contar_uso('codigo_email', ch);
  return jsonb_build_object('ok', true);
exception when sqlstate 'PT429' then
  get stacked diagnostics detalhe = pg_exception_detail;
  return jsonb_build_object('ok', false,
    'libera_em', detalhe::jsonb->>'libera_em');
end $$;
revoke execute on function public.contar_codigo_email(text)
  from public, anon, authenticated;
grant execute on function public.contar_codigo_email(text) to service_role;

-- O segredo do cabeçalho de `enviar-avisos`, lido só pela própria função
-- (chave de serviço). Nunca aparece no app.
create function public.segredo_avisos() returns text
language sql stable security definer set search_path = '' as $$
  select decrypted_secret from vault.decrypted_secrets where name = 'avisos_segredo'
$$;
revoke execute on function public.segredo_avisos() from public, anon, authenticated;
grant execute on function public.segredo_avisos() to service_role;
