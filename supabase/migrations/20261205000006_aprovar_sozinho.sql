-- MODO DE TESTE (decidido com o Gustavo em 05/12/2026): enquanto não há
-- painel de análise nem as fotos do documento no servidor (Fase 5), o
-- cadastro de profissional é aprovado sozinho ao ir para análise.
-- DESLIGAR ANTES DE PUBLICAR (RN-06: a verificação é obrigatória):
--   update private.ajustes set ligado = false where nome = 'aprovar_sozinho';

create table private.ajustes (
  nome text primary key,
  ligado boolean not null
);
alter table private.ajustes enable row level security;
insert into private.ajustes values ('aprovar_sozinho', true);

create function private.aprovar_sozinho() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.verificacao = 'em_analise' and exists (
       select 1 from private.ajustes
       where nome = 'aprovar_sozinho' and ligado) then
    new.verificacao := 'aprovada';
  end if;
  return new;
end $$;

create trigger aprovar_sozinho
  before insert or update of verificacao on public.profissionais
  for each row execute function private.aprovar_sozinho();

-- Quem já está esperando a análise também entra.
update public.profissionais set verificacao = 'aprovada'
  where verificacao = 'em_analise';

revoke all on table private.ajustes from public, anon, authenticated;
revoke execute on function private.aprovar_sozinho() from public, anon, authenticated;
