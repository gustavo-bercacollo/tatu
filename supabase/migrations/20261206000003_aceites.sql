-- RN-150/RN-151 (06/12/2026): o aceite dos Termos de Uso e da Política de
-- Privacidade fica guardado na conta, com as versões e a data e hora.
-- Antes ficava só na memória do app: cada vez que o app abria, a folha
-- "Atualizamos os Termos de uso" pedia o aceite de novo.

create table public.aceites (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoas (id) on delete cascade,
  tipo text not null check (tipo in ('cliente', 'profissional')),
  versao_termos text not null,
  versao_politica text not null,
  em timestamptz not null default now()
);
create index on public.aceites (pessoa_id);

-- Só pelas funções abaixo (o registro não se edita nem se apaga).
alter table public.aceites enable row level security;

-- Registra um aceite da pessoa logada. A data e hora são as do servidor.
create function public.registrar_aceite(
  p_tipo text, p_versao_termos text, p_versao_politica text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  eu uuid := private.minha_pessoa();
begin
  if eu is null then
    raise exception 'sem_conta';
  end if;
  insert into public.aceites (pessoa_id, tipo, versao_termos, versao_politica)
    values (eu, p_tipo, p_versao_termos, p_versao_politica);
end $$;

-- Os aceites da pessoa logada, do mais antigo ao mais novo.
create function public.meus_aceites() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'tipo', tipo,
      'versao_termos', versao_termos,
      'versao_politica', versao_politica,
      'em', em) order by em), '[]'::jsonb)
  from public.aceites
  where pessoa_id = private.minha_pessoa()
$$;

revoke execute on function
  public.registrar_aceite(text, text, text), public.meus_aceites()
  from public, anon;
grant execute on function
  public.registrar_aceite(text, text, text), public.meus_aceites()
  to authenticated;
