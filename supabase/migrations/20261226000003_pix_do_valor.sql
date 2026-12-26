-- #451 e #452: ao reabrir o app, o cliente continua vendo como pagou o
-- valor (Pix ou cartão) e a hora em que ele foi enviado.

-- Fica fora de `propostas`, que os dois lados leem: a forma de pagamento é
-- assunto só do cliente. Provisório: com o provedor (#89), quem sabe é
-- `pagamentos`.
create table private.forma_do_valor (
  proposta_id uuid primary key references public.propostas (id) on delete cascade,
  pix boolean not null
);
alter table private.forma_do_valor enable row level security;
revoke all on private.forma_do_valor from public, anon, authenticated;

do $$
declare
  t record;
  def text;
begin
  -- confirmar_valor ganha `p_pix` (nulo = app antigo, não sabemos).
  def := pg_get_functiondef('public.confirmar_valor(uuid)'::regprocedure);
  for t in select * from (values
    ('confirmar_valor(p_pedido uuid)',
     'confirmar_valor(p_pedido uuid, p_pix boolean default null)'),
    ('update public.propostas set situacao = ''confirmada'' where id = v.id;',
     'update public.propostas set situacao = ''confirmada'' where id = v.id;
  if papel = ''cliente'' and p_pix is not null then
    insert into private.forma_do_valor (proposta_id, pix) values (v.id, p_pix)
      on conflict (proposta_id) do update set pix = excluded.pix;
  end if;')
  ) v(antigo, troca) loop
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só: %', t.antigo;
    end if;
    def := replace(def, t.antigo, t.troca);
  end loop;
  drop function public.confirmar_valor(uuid);
  execute def;

  for t in select * from (values
    -- #453: novo valor pelo chat (RN-181) à distância começa o trabalho,
    -- como no primeiro valor.
    ('public.confirmar_novo_valor(uuid)',
     'a.bairro, a.latitude, a.longitude, ''valor_confirmado'', now(), now(),',
     'a.bairro, a.latitude, a.longitude,
      case when a.modo = ''distancia'' then ''negociando''
           else ''valor_confirmado'' end, now(), now(),'),
    ('public.confirmar_novo_valor(uuid)',
     'update public.novos_valores set situacao = ''confirmada'', pedido_id = novo',
     'if a.modo = ''distancia'' then
    perform private.comecar_a_distancia(novo, 0);
  end if;
  update public.novos_valores set situacao = ''confirmada'', pedido_id = novo'),
    ('public.conversa_do_pedido(uuid, timestamp with time zone)',
     '''vale_ate'', v.vale_ate)',
     '''vale_ate'', v.vale_ate, ''criada_em'', v.criada_em)'),
    ('public.minhas_conversas()',
     'select x.visita_centavos, x.servico_centavos',
     'select x.id, x.criada_em, x.visita_centavos, x.servico_centavos'),
    ('public.minhas_conversas()',
     '''servico_centavos'', p.servico_centavos',
     '''servico_centavos'', p.servico_centavos,
          ''valor_em'', p.criada_em,
          ''pix'', case when d.cliente_id = eu.id then
            (select f.pix from private.forma_do_valor f
             where f.proposta_id = p.id) end')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só: % em %', t.antigo, t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

revoke execute on function public.confirmar_valor(uuid, boolean) from public, anon;
grant execute on function public.confirmar_valor(uuid, boolean) to authenticated;

notify pgrst, 'reload schema';
