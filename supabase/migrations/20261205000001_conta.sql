-- Fase 1: dados da conta e excluir conta (RN-01, RN-15, RN-110, RN-111).
-- O app chama estas funções pela API (/rest/v1/rpc/...). Os erros saem com
-- um código curto (ex.: 'cpf_em_uso') que o app traduz para português.

-- CPF, nascimento e nome, gravados uma vez (RN-01: um CPF, uma conta).
-- PROVISÓRIO: sem a consulta à Receita (RN-111, Serpro), o servidor guarda
-- o que a pessoa digitou. A maioridade vem da data (trigger
-- exigir_maioridade, RN-110); sem data, fica sem conferir até o Serpro.
create function public.salvar_meus_dados(
  p_cpf text,
  p_nascimento date default null,
  p_nome text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if p_cpf is null or p_cpf !~ '^[0-9]{11}$' then
    raise exception 'cpf_invalido';
  end if;
  if exists (select 1 from public.pessoas where cpf = p_cpf and id <> eu) then
    raise exception 'cpf_em_uso';
  end if;
  update public.pessoas set
    cpf = p_cpf,
    nascimento = coalesce(p_nascimento, nascimento),
    nome = coalesce(nome, nullif(trim(p_nome), ''))
  where id = eu and (cpf is null or cpf = p_cpf);
  if not found then
    raise exception 'cpf_ja_definido';
  end if;
end $$;

-- RN-15: excluir a conta apaga os dois perfis e o login.
-- PENDENTE: com histórico (pedidos, pagamentos, avaliações), o Tatu guarda
-- só o que a lei exige e apaga o resto (LGPD art. 16). Até existir esse
-- tratamento, a exclusão com histórico é recusada ('tem_historico').
create function public.excluir_minha_conta() returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  if exists (select 1 from public.pedidos
             where (cliente_id = eu or profissional_id = eu)
               and situacao not in ('concluido', 'cancelado', 'sem_acordo')) then
    raise exception 'pedido_em_andamento';
  end if;
  if exists (select 1 from public.pedidos
             where cliente_id = eu or profissional_id = eu) then
    raise exception 'tem_historico';
  end if;
  delete from auth.users
    where id in (select auth_id from public.acessos where pessoa_id = eu);
  delete from public.pessoas where id = eu;
end $$;

revoke execute on function public.salvar_meus_dados(text, date, text),
  public.excluir_minha_conta() from public, anon;
grant execute on function public.salvar_meus_dados(text, date, text),
  public.excluir_minha_conta() to authenticated;
