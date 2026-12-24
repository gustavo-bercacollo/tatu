-- #116 · RN-44, RN-321: aviso no celular quando o outro lado cancela.
-- Os outros avisos do pedido já existem (RN-304, RN-308, RN-343).
begin;

create function private.aviso_cancelamento() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  dados jsonb := jsonb_build_object('tela', 'encerrado', 'pedido', new.id);
  custo integer := coalesce(new.deslocamento_centavos, 0);
begin
  -- "Sair agora" (RN-55) bloqueia antes de encerrar: a pessoa ainda pode
  -- estar perto do outro, então nada apita no celular dele.
  if private.bloqueados(new.cliente_id, new.profissional_id) then
    return null;
  end if;
  if new.cancelado_por = 'cliente' then
    perform private.avisar(new.profissional_id, 'profissional', 'novo',
      private.com_artigo(new.cliente_id) || ' cancelou',
      case when old.situacao = 'a_caminho'
           then 'Pode parar o deslocamento. ' else '' end
        || case when custo > 0
           then 'Você recebe ' || replace(private.reais(custo), ',00', '')
                || ' de deslocamento.'
           else 'Não conta contra você.' end,
      dados);
  else
    perform private.avisar(new.cliente_id, 'cliente', 'caminho',
      private.com_artigo(new.profissional_id) || ' teve um imprevisto',
      'O atendimento foi cancelado. Nada foi cobrado.', dados);
  end if;
  return null;
end $$;
revoke execute on function private.aviso_cancelamento()
  from public, anon, authenticated;

-- Encerrado sem concluir (só a visita, não apareceu, longe) tem o aviso dele.
create trigger aviso_cancelamento after update of situacao on public.pedidos
  for each row when (new.situacao = 'cancelado'
                     and old.situacao in ('negociando', 'valor_confirmado',
                                          'a_caminho', 'chegou', 'em_servico')
                     and new.profissional_id is not null
                     and new.encerramento is null
                     and new.cancelado_por in ('cliente', 'profissional'))
  execute function private.aviso_cancelamento();

commit;
