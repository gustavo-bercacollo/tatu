-- 09/12/2026: o aviso do chamado chama a atenção (RN-336, RN-339, RN-340).
--
-- No Android, o aviso do chamado vai como mensagem só de dados: o próprio
-- app monta a notificação no tipo "Chamados" (som do chamado repetindo,
-- vibração longa, botões "Ver chamado" e "Recusar", some em 45 s). A Edge
-- Function `enviar-avisos` reconhece pelos dados (`tela` = 'chamado' ou
-- 'chamado_fim').

-- RN-336: a notificação diz só profissão e distância. Descrição, fotos e
-- bairro ficam dentro do app.
create or replace function private.aviso_novo_chamado() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  d public.pedidos;
begin
  select * into d from public.pedidos where id = new.pedido_id;
  perform private.avisar(new.profissional_id, 'profissional', 'novo',
    'Novo chamado · ' || d.profissao
      || case when new.distancia_km is not null
           then ' · ' || replace(new.distancia_km::text, '.', ',') || ' km'
           else '' end,
    'Toque para ver o chamado.',
    jsonb_build_object('tela', 'chamado', 'pedido', d.id), 45);
  return null;
end $$;

-- RN-340: o pedido deixou de buscar (alguém aceitou, o cliente cancelou):
-- quem ainda tem o chamado na tela recebe o "chamado_fim", que tira o
-- aviso do celular.
create function private.aviso_chamado_fim() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  p uuid;
begin
  for p in select c.profissional_id from public.chamados c
           where c.pedido_id = new.id and c.situacao = 'enviado'
             and c.enviado_em > now() - interval '2 minutes'
             and c.profissional_id is distinct from new.profissional_id loop
    perform private.avisar(p, 'profissional', 'novo',
      'Este chamado não está mais disponível', '',
      jsonb_build_object('tela', 'chamado_fim', 'pedido', new.id), 60);
  end loop;
  return null;
end $$;

create trigger aviso_chamado_fim after update of situacao on public.pedidos
  for each row when (old.situacao = 'buscando' and new.situacao <> 'buscando')
  execute function private.aviso_chamado_fim();

revoke execute on function private.aviso_chamado_fim() from public;
