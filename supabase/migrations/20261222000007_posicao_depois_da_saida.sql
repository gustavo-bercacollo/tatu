-- 22/12/2026: logo que o profissional saía, o cliente via o tempo de
-- chegada pela posição de antes da saída ("1 min" a mais de 1 km). Só vale
-- posição mandada depois de sair, no serviço e no retorno. Até ela chegar,
-- a resposta é nula, como já era sem posição. Pode ser aplicada a qualquer
-- hora.
begin;

do $$
declare
  def text := pg_get_functiondef('public.onde_esta_profissional(uuid)'::regprocedure);
  antigo text := 'and f.posicao_em > now() - interval ''2 minutes''';
begin
  if (length(def) - length(replace(def, antigo, ''))) / length(antigo) <> 1 then
    raise exception 'trecho não encontrado uma vez só';
  end if;
  execute replace(def, antigo, antigo || '
    and f.posicao_em >= coalesce(
      case when d.situacao = ''a_caminho'' then d.saiu_em
           else (select x.saiu_em from public.retornos x
                 where x.pedido_id = d.id and x.situacao = ''a_caminho'') end,
      ''-infinity'')');
end $$;

commit;
notify pgrst, 'reload schema';
