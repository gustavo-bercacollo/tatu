-- 22/12/2026 (issue #323, RN-372): chat ao vivo. "digitando…" e risquinhos
-- de enviada, chegou e lida, entre cliente e profissional.
--
-- O canal ao vivo só diz "tem novidade, busque agora": o texto da mensagem
-- nunca passa por ele. A consulta de tempos em tempos (`minhas_conversas` e
-- `conversa_do_pedido`) continua valendo, de reserva. APK antigo continua
-- mandando e lendo mensagem: os parâmetros novos são opcionais.
begin;

-- ---------------------------------------------------------------------
-- 1. Até onde a conversa chegou e foi lida
-- ---------------------------------------------------------------------
alter table public.leituras_conversa add column recebida_ate timestamptz;

-- Quem leu, recebeu. Vazio = nada ainda ("-infinity" nunca sai daqui).
create function private.lida_ate(c uuid, p uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select nullif(l.lida_ate, '-infinity') from public.leituras_conversa l
  where l.conversa_id = c and l.pessoa_id = p
$$;
create function private.recebida_ate(c uuid, p uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select nullif(greatest(l.recebida_ate, l.lida_ate), '-infinity')
  from public.leituras_conversa l
  where l.conversa_id = c and l.pessoa_id = p
$$;

-- RN-155: leu até a última mensagem que o app mostrou (`p_ate`). Sem a hora
-- (APK antigo), até agora. Nunca anda para trás nem passa de agora.
drop function public.ler_conversa(uuid);
create function public.ler_conversa(p_conversa uuid, p_ate timestamptz default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  ate timestamptz := least(coalesce(p_ate, now()), now());
begin
  if not private.sou_da_conversa(p_conversa) then
    raise exception 'conversa_nao_encontrada';
  end if;
  insert into public.leituras_conversa as l
      (conversa_id, pessoa_id, lida_ate, recebida_ate)
    values (p_conversa, eu, ate, ate)
  on conflict (conversa_id, pessoa_id) do update set
    lida_ate = greatest(l.lida_ate, excluded.lida_ate),
    recebida_ate = greatest(l.recebida_ate, excluded.recebida_ate)
  where l.lida_ate < excluded.lida_ate
     or l.recebida_ate is null or l.recebida_ate < excluded.recebida_ate;
end $$;

-- "Chegou": o app recebeu as mensagens até a hora de cada conversa,
-- {"<conversa>": "<hora>"}. Não marca nada como lido. Conversa de outra
-- pessoa é ignorada.
create function public.recebi_mensagens(p_ate jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null or jsonb_typeof(p_ate) is distinct from 'object' then
    return;
  end if;
  insert into public.leituras_conversa as l
      (conversa_id, pessoa_id, lida_ate, recebida_ate)
    select v.id, eu, '-infinity', least(x.value::timestamptz, now())
    from (select key, value from jsonb_each_text(p_ate) limit 200) x
    join public.conversas v on v.id::text = x.key
      and eu in (v.cliente_id, v.profissional_id)
    where x.value is not null
    order by v.id
  on conflict (conversa_id, pessoa_id) do update set
    recebida_ate = excluded.recebida_ate
  where greatest(l.recebida_ate, l.lida_ate) < excluded.recebida_ate;
end $$;

-- ---------------------------------------------------------------------
-- 2. As consultas devolvem até onde a outra pessoa recebeu e leu. Muda só
--    o trecho na função que está no banco: as migrações 20261218000008 e
--    20261218000009 já mexeram nela, e reescrever apagaria o que fizeram.
-- ---------------------------------------------------------------------
do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    ('public.minhas_conversas()',
     '''nao_lidas'', (select count(*) from public.mensagens n',
     '''outro_recebida_ate'', private.recebida_ate(v.id,
          case when v.cliente_id = eu.id then v.profissional_id else v.cliente_id end),
        ''outro_lida_ate'', private.lida_ate(v.id,
          case when v.cliente_id = eu.id then v.profissional_id else v.cliente_id end),
        ''nao_lidas'', (select count(*) from public.mensagens n'),
    ('public.conversa_do_pedido(uuid, timestamptz)',
     '''situacao'', d.situacao,',
     '''situacao'', d.situacao,
    ''conversa'', private.conversa_do_pedido(p_pedido),
    ''outro_recebida_ate'', private.recebida_ate(private.conversa_do_pedido(p_pedido),
      case when papel = ''cliente'' then d.profissional_id else d.cliente_id end),
    ''outro_lida_ate'', private.lida_ate(private.conversa_do_pedido(p_pedido),
      case when papel = ''cliente'' then d.profissional_id else d.cliente_id end),')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só em %', t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- 3. Enviar devolve a hora em que o servidor gravou, também quando a mesma
--    chave chega de novo. O resto igual a 20261210000005.
-- ---------------------------------------------------------------------
drop function public.enviar_mensagem(uuid, text, uuid);
create function public.enviar_mensagem(p_pedido uuid, p_texto text,
                                       p_chave uuid default null)
returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare
  em timestamptz;
begin
  if p_chave is not null then
    select criada_em into em from public.mensagens
      where autor_id = private.minha_pessoa() and chave = p_chave;
    if em is not null then
      return em;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  perform private.enviar_mensagem_base(p_pedido, p_texto);
  return now(); -- `criada_em` nasce com a hora desta transação
end $$;

drop function public.enviar_foto(uuid, text, uuid);
create function public.enviar_foto(p_pedido uuid, p_caminho text,
                                   p_chave uuid default null)
returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare
  em timestamptz;
begin
  if p_chave is not null then
    select criada_em into em from public.mensagens
      where autor_id = private.minha_pessoa() and chave = p_chave;
    if em is not null then
      return em;
    end if;
    perform set_config('tatu.chave', p_chave::text, true);
  end if;
  perform private.enviar_foto_base(p_pedido, p_caminho);
  return now();
end $$;

-- ---------------------------------------------------------------------
-- 4. O canal ao vivo: `conversa:<id>`, sempre privado
-- ---------------------------------------------------------------------
-- Só os dois da conversa entram, ouvem e mandam. Nome que não é de uma
-- conversa: recusado, sem dar erro.
create function private.sou_do_canal(canal text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  if canal is null or canal !~
      '^conversa:[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
    return false;
  end if;
  return private.sou_da_conversa(substr(canal, 10)::uuid);
end $$;

create policy conversa_ouvir on realtime.messages for select to authenticated
  using (extension = 'broadcast'
         and (select private.sou_do_canal((select realtime.topic()))));
create policy conversa_mandar on realtime.messages for insert to authenticated
  with check (extension = 'broadcast'
              and (select private.sou_do_canal((select realtime.topic()))));

-- Avisa os dois. Leva só o tipo. Falhou? A mensagem é gravada do mesmo jeito.
create function private.avisar_ao_vivo() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.conversa_id is not null then
    begin
      perform realtime.send(jsonb_build_object('tipo', tg_argv[0]),
        'novidade', 'conversa:' || new.conversa_id, true);
    exception when others then
      raise warning 'ao vivo: %', sqlerrm;
    end;
  end if;
  return null;
end $$;
create trigger ao_vivo after insert on public.mensagens
  for each row execute function private.avisar_ao_vivo('mensagem');
create trigger ao_vivo after insert on public.propostas
  for each row execute function private.avisar_ao_vivo('proposta');
create trigger ao_vivo after insert on public.novos_valores
  for each row execute function private.avisar_ao_vivo('proposta');
create trigger ao_vivo after insert or update on public.leituras_conversa
  for each row execute function private.avisar_ao_vivo('leitura');

-- ---------------------------------------------------------------------
-- 5. Permissões
-- ---------------------------------------------------------------------
revoke execute on function
  private.lida_ate(uuid, uuid), private.recebida_ate(uuid, uuid),
  private.avisar_ao_vivo()
  from public, anon, authenticated;
revoke execute on function
  private.sou_do_canal(text),
  public.ler_conversa(uuid, timestamptz), public.recebi_mensagens(jsonb),
  public.enviar_mensagem(uuid, text, uuid), public.enviar_foto(uuid, text, uuid)
  from public, anon;
grant execute on function
  private.sou_do_canal(text),
  public.ler_conversa(uuid, timestamptz), public.recebi_mensagens(jsonb),
  public.enviar_mensagem(uuid, text, uuid), public.enviar_foto(uuid, text, uuid)
  to authenticated;

commit;
notify pgrst, 'reload schema';
