-- 16/12/2026 (#203, RN-59): cliente verificada. A selfie da cliente usa a
-- mesma conferência do profissional (verificar-identidade, cpf_selfie). O
-- app pergunta se a própria conta já tem a identidade conferida (selfie ou
-- documento aprovados); só então a preferência por mulheres liga.
create function public.minha_identidade_verificada() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.verificacoes v
     where v.pessoa_id = private.minha_pessoa()
       and v.tipo in ('cpf_selfie', 'documento_selfie')
       and v.situacao = 'aprovado')
$$;
revoke execute on function public.minha_identidade_verificada() from public, anon;
grant execute on function public.minha_identidade_verificada() to authenticated;
