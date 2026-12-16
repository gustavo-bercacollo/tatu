-- 16/12/2026 (#199): contas que guardaram o CPF antes da consulta na Receita
-- (RN-111) são conferidas no "Chamar" com o CPF e a data já guardados. Se
-- não baterem, a pessoa corrige no "Quase lá": enquanto o CPF não foi
-- conferido (nenhuma verificação `cpf_receita` aprovada), dá para trocá-lo.
-- Depois de conferido, fica travado (RN-09).
create or replace function public.salvar_meus_dados(
  p_cpf text,
  p_nascimento date default null,
  p_nome text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
  conferido boolean;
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
  conferido := exists (select 1 from public.verificacoes
                       where pessoa_id = eu and tipo = 'cpf_receita'
                         and situacao = 'aprovado');
  update public.pessoas set
    cpf = p_cpf,
    -- Conferido: a data é a da Receita (guardada pelo servidor).
    nascimento = case when conferido then nascimento
                      else coalesce(p_nascimento, nascimento) end,
    -- Corrigindo um CPF não conferido: o nome passa a ser o da Receita.
    nome = case when cpf is distinct from p_cpf
                then coalesce(nullif(trim(p_nome), ''), nome)
                else coalesce(nome, nullif(trim(p_nome), '')) end
  where id = eu and (cpf is null or cpf = p_cpf or not conferido);
  if not found then
    raise exception 'cpf_ja_definido';
  end if;
end $$;

-- #199 (RN-111): só pede quem tem o CPF conferido na Receita. O servidor
-- trava, não só o app.
create or replace function private.posso_pedir() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pessoas p
    where p.id = private.minha_pessoa() and p.cpf is not null
      and p.situacao = 'ativa'
      and exists (select 1 from public.verificacoes v
                  where v.pessoa_id = p.id and v.tipo = 'cpf_receita'
                    and v.situacao = 'aprovado'))
$$;
