-- 16/12/2026 (issue #217): avisa o profissional, com o app fechado, quando
-- a verificação muda (RN-357): aprovado, pedir nova selfie ou recusado.
-- Usa a mesma fila dos outros avisos (`private.avisar`, issue #87).

create function private.aviso_verificacao() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.verificacao is not distinct from old.verificacao then
    return new;
  end if;
  if new.verificacao = 'aprovada' then
    perform private.avisar(new.pessoa_id, 'profissional', 'conta',
      'Cadastro aprovado!',
      'Você já pode ficar online e receber chamados.',
      jsonb_build_object('tela', 'inicio'));
  elsif new.verificacao = 'recusada_corrigivel' then
    perform private.avisar(new.pessoa_id, 'profissional', 'conta',
      'Falta uma nova selfie',
      'Abra o Tatu para tirar outra foto e terminar o cadastro.',
      jsonb_build_object('tela', 'inicio'));
  elsif new.verificacao = 'recusada_definitiva' then
    perform private.avisar(new.pessoa_id, 'profissional', 'conta',
      'Não conseguimos verificar seu cadastro',
      'Abra o Tatu para ver o motivo.',
      jsonb_build_object('tela', 'inicio'));
  end if;
  return new;
end $$;
revoke execute on function private.aviso_verificacao() from public;

create trigger aviso_verificacao
  after update of verificacao on public.profissionais
  for each row execute function private.aviso_verificacao();
