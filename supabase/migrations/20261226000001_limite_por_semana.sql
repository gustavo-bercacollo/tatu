-- 26/12/2026 (#147, P-41, RN-145; decisão do Gustavo): o mesmo cliente com o
-- mesmo profissional, no máximo 2 DIAS por semana (segunda a domingo, horário
-- de Brasília), em qualquer endereço, somando plano fixo e avulsos. Antes, só
-- o celular do cliente conferia, contando visitas por endereço.
-- * Voltar no mesmo dia não gasta outro dia.
-- * À distância não conta: ninguém vai à casa.
-- * O dia do retorno conta, mas o retorno nunca é bloqueado (é a garantia).

insert into public.configuracoes (chave, valor)
  values ('dias_por_semana', 2) on conflict do nothing;

-- Os dias da semana de [p_dia] em que o profissional foi, está indo ou tem
-- visita marcada com este cliente.
create function private.dias_na_semana(p_cliente uuid, p_prof uuid, p_dia date)
returns date[]
language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(distinct x.dia), '{}')
  from (
    select (coalesce(d.chegou_em, d.aceito_em, d.concluido_em, d.criado_em)
            at time zone 'America/Sao_Paulo')::date as dia
    from public.pedidos d
    where d.cliente_id = p_cliente and d.profissional_id = p_prof
      and d.modo = 'local'
      and (d.situacao in ('negociando', 'valor_confirmado', 'a_caminho',
             'chegou', 'em_servico', 'aguardando_confirmacao', 'concluido')
           -- RN-251: foi, olhou e recebeu a visita.
           or (d.situacao = 'cancelado' and d.encerramento = 'so_visita'))
    union all
    select (v.dia at time zone 'America/Sao_Paulo')::date
    from public.visitas_plano v
    join public.planos_fixos p on p.id = v.plano_id
    where p.cliente_id = p_cliente and p.profissional_id = p_prof
      and (v.situacao in ('a_caminho', 'em_servico', 'feita')
           or (v.situacao = 'agendada' and p.status = 'ativo'))
    union all
    select (coalesce(t.chegou_em, t.marcado_para)
            at time zone 'America/Sao_Paulo')::date
    from public.retornos t
    where t.cliente_id = p_cliente and t.profissional_id = p_prof
      and (t.chegou_em is not null or t.situacao in ('marcado', 'a_caminho'))
  ) x
  where x.dia >= date_trunc('week', p_dia::timestamp)::date
    and x.dia < date_trunc('week', p_dia::timestamp)::date + 7
$$;

-- Cabe uma ida em [p_dia]? Sim se já é um dos dias ou se ainda sobra dia.
create function private.cabe_na_semana(p_cliente uuid, p_prof uuid, p_dia date)
returns boolean
language sql stable security definer set search_path = '' cost 1000 as $$
  select p_dia = any(s.dias)
      or cardinality(s.dias) < private.config('dias_por_semana', 2)
  from (select private.dias_na_semana(p_cliente, p_prof, p_dia) as dias) s
$$;

revoke execute on function private.dias_na_semana(uuid, uuid, date),
  private.cabe_na_semana(uuid, uuid, date) from public;

-- Onde vale. Muda só o trecho, na função que está no banco:
-- * busca: quem já chegou ao limite com este cliente não recebe o chamado;
-- * "Pedir de novo": a folha mostra o motivo, e o pedido direto é recusado;
-- * plano fixo: dia que passaria do limite fica para a semana seguinte.
do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    ('private.distribuir_agora(uuid)',
     'and not private.bloqueados(f.pessoa_id, d.cliente_id)',
     'and not private.bloqueados(f.pessoa_id, d.cliente_id)
    and (d.modo = ''distancia'' or private.cabe_na_semana(d.cliente_id,
         f.pessoa_id, (now() at time zone ''America/Sao_Paulo'')::date))'),
    ('public.da_para_chamar(uuid, double precision, double precision)',
     'when private.ocupado(f.pessoa_id) then ''ocupado''',
     'when p_lat is not null and not private.cabe_na_semana(c.cliente_id,
        c.profissional_id, (now() at time zone ''America/Sao_Paulo'')::date)
        then ''limite''
      when private.ocupado(f.pessoa_id) then ''ocupado'''),
    ('public.criar_pedido(text, text, text, text, text, text, double precision, double precision, uuid, uuid)',
     'perform set_config(''tatu.so_para'',',
     'if quem is not null and p_modo = ''local''
     and not private.cabe_na_semana(eu, quem,
           (now() at time zone ''America/Sao_Paulo'')::date) then
    raise exception ''limite_da_semana'';
  end if;
  perform set_config(''tatu.so_para'','),
    ('private.agendar_plano(uuid, timestamptz)',
     'continue when s = 0 and dia < p_inicio;',
     'continue when s = 0 and dia < p_inicio;
      continue when not private.cabe_na_semana(p.cliente_id,
        p.profissional_id, (dia at time zone ''America/Sao_Paulo'')::date);')
  ) v(funcao, antigo, troca) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho não encontrado uma vez só: % em %', t.antigo, t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

notify pgrst, 'reload schema';
