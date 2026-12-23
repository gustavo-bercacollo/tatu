-- 23/12/2026 (issue #336, RN-31, RN-171, RN-172): sem resposta do cliente em
-- 2 horas, é o servidor que confirma a conclusão. Antes esse relógio só
-- existia no celular do cliente, com o app aberto.
--
-- Com retorno pedido não confirma: quem conclui é o fim do retorno (RN-207).
-- O que já estiver esperando há mais de 2 horas é confirmado no 1º minuto.
-- Pode ser aplicada antes do app novo.
begin;

insert into public.configuracoes (chave, valor, sobre) values
  ('confirmar_conclusao_minutos', 120,
   'RN-31: minutos sem resposta até confirmar a conclusão sozinho (o app mostra 2 horas: mudar os dois juntos)')
on conflict (chave) do nothing;

-- Foi o tempo que confirmou, não o cliente.
alter table public.pedidos
  add column confirmado_sozinho boolean not null default false;

create index pedidos_a_confirmar on public.pedidos (profissional_concluiu_em)
  where situacao = 'aguardando_confirmacao';

create function private.confirmar_sozinho() returns void
language plpgsql security definer set search_path = '' as $$
declare
  x uuid;
begin
  for x in select id from public.pedidos
           where situacao = 'aguardando_confirmacao'
             and profissional_concluiu_em <= now()
               - make_interval(mins => private.config('confirmar_conclusao_minutos', 120))
           for update skip locked
  loop
    begin
      -- Com o pedido travado, confere de novo se o cliente não acabou de
      -- pedir o retorno (pedir_retorno trava o mesmo pedido).
      update public.pedidos set situacao = 'concluido', concluido_em = now(),
          confirmado_sozinho = true
        where id = x and situacao = 'aguardando_confirmacao'
          and not exists (select 1 from public.retornos r where r.pedido_id = x);
    exception when others then
      -- Um pedido com problema não para os outros.
      raise warning 'confirmar_sozinho %: %', x, sqlerrm;
    end;
  end loop;
end $$;
revoke all on function private.confirmar_sozinho() from public, anon, authenticated;

-- O cliente tocou em "Sim, confirmar" quando o tempo tinha acabado de
-- confirmar (ou tocou duas vezes): já está feito, não é erro.
create or replace function public.confirmar_conclusao(p_pedido uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.papel_no_pedido(p_pedido) is distinct from 'cliente' then
    raise exception 'pedido_nao_encontrado';
  end if;
  update public.pedidos set situacao = 'concluido', concluido_em = now()
    where id = p_pedido and situacao = 'aguardando_confirmacao';
  if not found and not exists (select 1 from public.pedidos
      where id = p_pedido and situacao = 'concluido') then
    raise exception 'etapa_invalida';
  end if;
end $$;

-- Os dois ficam sabendo, e o app recebe a hora em que o profissional
-- concluiu (a contagem não recomeça ao reabrir). Muda só o trecho na função
-- que está no banco, como em 20261222000008.
do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    ('private.aviso_pedido()',
     '''Confirme o serviço de '' || pro, ''Toque para confirmar.'', dados);',
     '''Confirme o serviço de '' || pro, ''Toque para confirmar.'', dados);
  -- RN-31: ninguém respondeu e o tempo confirmou.
  elsif new.situacao = ''concluido'' and new.confirmado_sozinho then
    perform private.avisar(new.cliente_id, ''cliente'', ''pagamento'',
      ''Serviço de '' || pro || '' confirmado'',
      ''Confirmamos porque não houve resposta. Algo errado? Avise pelo app.'', dados);
    perform private.avisar(new.profissional_id, ''profissional'', ''pagamento'',
      ''Serviço de '' || cli || '' confirmado'',
      ''O tempo de resposta acabou e o serviço foi confirmado.'', dados);'),
    ('public.minhas_conversas()',
     '''iniciado_em'', d.iniciado_em,',
     '''iniciado_em'', d.iniciado_em,
          ''profissional_concluiu_em'', d.profissional_concluiu_em,'),
    ('public.conversa_do_pedido(uuid, timestamptz)',
     '''situacao'', d.situacao,',
     '''situacao'', d.situacao,
    ''profissional_concluiu_em'', d.profissional_concluiu_em,')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só em %', t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

select cron.schedule('tatu-confirmar-sozinho', '* * * * *',
                     'select private.confirmar_sozinho()');

commit;
notify pgrst, 'reload schema';
