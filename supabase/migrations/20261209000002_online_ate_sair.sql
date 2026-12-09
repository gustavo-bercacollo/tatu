-- 09/12/2026 (decisão do Gustavo, regras v75): o profissional fica online
-- até tocar em "Ficar offline" (RN-10). Fechar o app não o tira do ar, e o
-- chamado vai a todo profissional online pela última localização
-- conhecida, por mais antiga que seja (RN-338). A contagem que o cliente
-- vê ("profissionais ativos", RN-272/RN-273) continua só com quem mandou
-- a localização nos últimos 15 minutos (private.online_agora, sem mudar).

-- Online para receber chamados: aprovado, online e com alguma localização.
create function private.recebe_chamados(f public.profissionais) returns boolean
language sql stable set search_path = '' as $$
  select f.online and f.verificacao = 'aprovada' and f.posicao is not null
$$;
revoke execute on function private.recebe_chamados(public.profissionais) from public;

-- Igual à de 20261205000004_pedido.sql, trocando online_agora por
-- recebe_chamados (RN-338).
create or replace function private.distribuir(p uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.chamados (pedido_id, profissional_id, distancia_km)
  select d.id, f.pessoa_id,
         case when d.modo = 'local' then round((extensions.st_distance(f.posicao,
           extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography)
           / 1000.0)::numeric, 1) end
  from public.pedidos d
  join public.profissoes_do_profissional x on x.profissao = d.profissao and x.ativa
    and x.situacao <> 'pausada'
  join public.profissionais f on f.pessoa_id = x.profissional_id
  join public.pessoas s on s.id = f.pessoa_id and s.situacao = 'ativa'
  where d.id = p and d.situacao = 'buscando'
    and f.pessoa_id <> d.cliente_id
    and private.recebe_chamados(f)
    and not private.ocupado(f.pessoa_id)
    and (
      (d.modo = 'local' and x.modo <> 'distancia' and d.latitude is not null
       and extensions.st_dwithin(f.posicao,
         extensions.st_setsrid(extensions.st_makepoint(d.longitude, d.latitude), 4326)::extensions.geography,
         private.raio_da_busca(d.criado_em)))
      or (d.modo = 'distancia' and x.modo <> 'local'))
  on conflict (pedido_id, profissional_id) do nothing
$$;

-- RN-10: conta pausada ou suspensa sai do ar na hora (antes, só a pausa
-- por abandonos fazia isso).
create function private.offline_se_parada() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.profissionais set online = false
    where pessoa_id = new.id and online;
  return null;
end $$;

create trigger offline_se_parada after update of situacao on public.pessoas
  for each row when (new.situacao <> 'ativa' and old.situacao = 'ativa')
  execute function private.offline_se_parada();
