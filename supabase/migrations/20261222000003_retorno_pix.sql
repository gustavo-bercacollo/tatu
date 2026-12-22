-- 22/12/2026 (#296, RN-36/RN-269): o retorno diz ao cliente por onde o
-- dinheiro volta. `forma_pagamento` é 'pix' ou 'cartao'; fica vazio enquanto
-- o pagamento de verdade (#89) não gravar em `pagamentos`. O profissional
-- não recebe. Pode ser aplicada antes ou depois do app.
begin;

do $$
declare
  def text := pg_get_functiondef('private.retorno_json(public.retornos, uuid)'::regprocedure);
  antigo text := '''dinheiro_para'', r.dinheiro_para,';
begin
  if (length(def) - length(replace(def, antigo, ''))) / length(antigo) <> 1 then
    raise exception 'trecho não encontrado uma vez só';
  end if;
  execute replace(def, antigo, antigo || '
    ''forma_pagamento'', case when r.cliente_id = eu then (
      select g.metodo from public.pagamentos g
        where g.pedido_id = r.pedido_id
          and g.situacao not in (''aguardando'', ''recusado'')
        order by g.criado_em desc limit 1) end,');
end $$;

commit;
notify pgrst, 'reload schema';
