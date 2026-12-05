-- Tatu: quem vê e grava o quê.
-- Regra geral: cada pessoa vê só o que é dela. Dinheiro, situação do pedido,
-- valores e decisões só o servidor (service_role) grava.

-- O Supabase libera tudo por padrão: fecha e abre só o necessário.
revoke all on
  public.pessoas, public.acessos, public.profissionais,
  public.profissoes_do_profissional, public.pedidos, public.enderecos_do_pedido,
  public.chamados, public.conversas, public.propostas, public.mensagens,
  public.pagamentos, public.avaliacoes, public.algo_errado
from anon, authenticated;

-- Funções de apoio ficam fora da API. "security definer" evita que uma
-- política dependa de outra em círculo.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create function private.minha_pessoa() returns uuid
language sql stable security definer set search_path = '' as $$
  select pessoa_id from public.acessos where auth_id = (select auth.uid())
$$;

create function private.sou_cliente_do_pedido(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pedidos
    where id = p and cliente_id = private.minha_pessoa())
$$;

create function private.sou_parte_do_pedido(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pedidos
    where id = p and private.minha_pessoa() in (cliente_id, profissional_id))
$$;

create function private.recebi_chamado(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1
    from public.chamados c join public.pedidos d on d.id = c.pedido_id
    where c.pedido_id = p and c.profissional_id = private.minha_pessoa()
      and c.situacao = 'enviado' and d.situacao = 'buscando')
$$;

create function private.sou_da_conversa(c uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.conversas
    where id = c and private.minha_pessoa() in (cliente_id, profissional_id))
$$;

-- Conta suspensa de qualquer lado deixa o chat só para leitura (RN-132).
create function private.posso_escrever(c uuid, p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.conversas v
    where v.id = c
      and private.minha_pessoa() in (v.cliente_id, v.profissional_id)
      and not exists (select 1 from public.pessoas x
        where x.id in (v.cliente_id, v.profissional_id)
          and x.situacao in ('suspensa','banida'))
      and (p is null or exists (select 1 from public.pedidos d
        where d.id = p and d.cliente_id = v.cliente_id
          and d.profissional_id = v.profissional_id)))
$$;

-- CPF conferido (RN-111) e conta sem pausa (RN-65).
create function private.posso_pedir() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pessoas
    where id = private.minha_pessoa() and cpf is not null and situacao = 'ativa')
$$;

create function private.posso_avaliar(p uuid, avaliado uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pedidos
    where id = p and situacao = 'concluido' and (
      (cliente_id = private.minha_pessoa() and profissional_id = avaliado) or
      (profissional_id = private.minha_pessoa() and cliente_id = avaliado)))
$$;

revoke execute on all functions in schema private from public;
grant execute on all functions in schema private to authenticated;

-- Pessoas: só a própria. CPF, nome, nascimento, celular e situação vêm do servidor.
grant select on public.pessoas to authenticated;
grant update (email, foto_url, avatar, genero) on public.pessoas to authenticated;
create policy ver_a_propria on public.pessoas for select to authenticated
  using (id = (select private.minha_pessoa()));
create policy editar_a_propria on public.pessoas for update to authenticated
  using (id = (select private.minha_pessoa()))
  with check (id = (select private.minha_pessoa()));

grant select on public.acessos to authenticated;
create policy ver_o_proprio on public.acessos for select to authenticated
  using (auth_id = (select auth.uid()));

-- Profissionais
grant select on public.profissionais to authenticated;
grant insert (pessoa_id, sobre, chave_pix, atende_so_mulheres)
  on public.profissionais to authenticated;
grant update (sobre, chave_pix, online, atende_so_mulheres)
  on public.profissionais to authenticated;
create policy ver_o_proprio on public.profissionais for select to authenticated
  using (pessoa_id = (select private.minha_pessoa()));
create policy criar_o_proprio on public.profissionais for insert to authenticated
  with check (pessoa_id = (select private.minha_pessoa()));
create policy editar_o_proprio on public.profissionais for update to authenticated
  using (pessoa_id = (select private.minha_pessoa()))
  with check (pessoa_id = (select private.minha_pessoa()));

grant select, delete on public.profissoes_do_profissional to authenticated;
grant insert (profissional_id, profissao, especialidades, modo,
              registro_conselho, registro_uf, registro_numero)
  on public.profissoes_do_profissional to authenticated;
grant update (especialidades, modo, ativa, registro_conselho, registro_uf, registro_numero)
  on public.profissoes_do_profissional to authenticated;
create policy so_as_minhas on public.profissoes_do_profissional for all to authenticated
  using (profissional_id = (select private.minha_pessoa()))
  with check (profissional_id = (select private.minha_pessoa()));

-- Até 3 profissões (RN-07).
create function private.limitar_profissoes() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from public.profissionais
    where pessoa_id = new.profissional_id for update; -- evita duas ao mesmo tempo
  if (select count(*) from public.profissoes_do_profissional
      where profissional_id = new.profissional_id) >= 3 then
    raise exception 'Até 3 profissões';
  end if;
  return new;
end $$;
create trigger limitar_profissoes before insert on public.profissoes_do_profissional
  for each row execute function private.limitar_profissoes();

-- Registro trocado volta para análise (RN-157).
create function private.reanalisar_registro() returns trigger
language plpgsql set search_path = '' as $$
begin
  if (new.registro_conselho, new.registro_uf, new.registro_numero)
     is distinct from (old.registro_conselho, old.registro_uf, old.registro_numero) then
    new.situacao := 'em_analise';
  end if;
  return new;
end $$;
create trigger reanalisar_registro before update on public.profissoes_do_profissional
  for each row execute function private.reanalisar_registro();

-- Só para maiores de 18 (RN-110).
create function private.exigir_maioridade() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.nascimento > current_date - interval '18 years' then
    raise exception 'O Tatu é para maiores de 18 anos';
  end if;
  return new;
end $$;
create trigger exigir_maioridade before insert or update of nascimento on public.pessoas
  for each row execute function private.exigir_maioridade();

-- Pedidos: o cliente cria; o resto é do servidor.
grant select on public.pedidos to authenticated;
grant insert (id, cliente_id, descricao, profissao, modo, bairro)
  on public.pedidos to authenticated;
create policy ver_os_meus on public.pedidos for select to authenticated
  using ((select private.minha_pessoa()) in (cliente_id, profissional_id)
         or private.recebi_chamado(id));
create policy cliente_cria on public.pedidos for insert to authenticated
  with check (cliente_id = (select private.minha_pessoa())
              and (select private.posso_pedir()));

-- Endereço: o profissional só depois do valor confirmado (RN-28).
grant select, insert on public.enderecos_do_pedido to authenticated;
create policy ver_endereco on public.enderecos_do_pedido for select to authenticated
  using (exists (select 1 from public.pedidos d where d.id = pedido_id and (
    d.cliente_id = (select private.minha_pessoa()) or (
      d.profissional_id = (select private.minha_pessoa())
      and d.modo = 'local'
      and d.situacao in ('valor_confirmado','a_caminho','chegou','em_servico',
                         'aguardando_confirmacao','concluido')))));
create policy cliente_informa on public.enderecos_do_pedido for insert to authenticated
  with check (private.sou_cliente_do_pedido(pedido_id));

-- Chamados: o profissional vê os dele; o cliente, só quem aceitou.
grant select on public.chamados to authenticated;
create policy ver_chamados on public.chamados for select to authenticated
  using (profissional_id = (select private.minha_pessoa())
         or (situacao = 'aceito' and private.sou_cliente_do_pedido(pedido_id)));

grant select on public.conversas to authenticated;
create policy ver_as_minhas on public.conversas for select to authenticated
  using ((select private.minha_pessoa()) in (cliente_id, profissional_id));

grant select on public.propostas to authenticated;
create policy ver_da_conversa on public.propostas for select to authenticated
  using (private.sou_da_conversa(conversa_id));

grant select on public.mensagens to authenticated;
grant insert (id, conversa_id, autor_id, pedido_id, texto) on public.mensagens to authenticated;
create policy ver_da_conversa on public.mensagens for select to authenticated
  using (private.sou_da_conversa(conversa_id));
create policy escrever on public.mensagens for insert to authenticated
  with check (autor_id = (select private.minha_pessoa())
              and private.posso_escrever(conversa_id, pedido_id));

-- Pagamentos: a tabela é só do cliente. O profissional usa meus_recebimentos().
grant select on public.pagamentos to authenticated;
create policy cliente_ve on public.pagamentos for select to authenticated
  using (cliente_id = (select private.minha_pessoa()));

-- Sem dados do cartão e sem recusas (RN-222).
create function public.meus_recebimentos()
returns table (id uuid, pedido_id uuid, situacao text, total_centavos integer,
               comissao_centavos integer, criado_em timestamptz,
               cobrado_em timestamptz, repassado_em timestamptz)
language sql stable security definer set search_path = '' as $$
  select id, pedido_id,
         case when situacao in ('recusado','pendente') and cobrado_em is null
              then 'aguardando'
              when situacao = 'pendente' then 'cobrado'  -- RN-226
              else situacao end,
         total_centavos, comissao_centavos, criado_em, cobrado_em, repassado_em
  from public.pagamentos
  where profissional_id = private.minha_pessoa()
$$;

-- Avaliações: quem escreveu e quem recebeu.
grant select on public.avaliacoes to authenticated;
grant insert (id, pedido_id, autor_id, avaliado_id, nota, comentario, elogios)
  on public.avaliacoes to authenticated;
grant update (nota, comentario, elogios) on public.avaliacoes to authenticated;
create policy ver_as_minhas on public.avaliacoes for select to authenticated
  using ((select private.minha_pessoa()) in (autor_id, avaliado_id));
create policy avaliar on public.avaliacoes for insert to authenticated
  with check (autor_id = (select private.minha_pessoa())
              and private.posso_avaliar(pedido_id, avaliado_id));
-- Só o cliente edita, por 7 dias (RN-41).
create policy editar on public.avaliacoes for update to authenticated
  using (autor_id = (select private.minha_pessoa())
         and criada_em > now() - interval '7 days'
         and private.sou_cliente_do_pedido(pedido_id))
  with check (autor_id = (select private.minha_pessoa()));

grant select on public.algo_errado to authenticated;
create policy ver_os_dois on public.algo_errado for select to authenticated
  using (private.sou_parte_do_pedido(pedido_id));

-- O que uma parte vê da outra: nunca CPF, telefone, e-mail ou gênero
-- (RN-74, RN-75). Só para quem tem conversa ou chamado em comum.
create function public.perfil_publico(pessoa uuid)
returns table (id uuid, primeiro_nome text, foto_url text, avatar text,
               verificado boolean, sobre text, nota numeric, avaliacoes bigint)
language sql stable security definer set search_path = '' as $$
  select p.id, split_part(p.nome, ' ', 1), p.foto_url, p.avatar,
         coalesce(f.verificacao = 'aprovada', false), f.sobre,
         (select round(avg(a.nota), 1) from public.avaliacoes a
           where a.avaliado_id = p.id and a.conta_na_nota),
         (select count(*) from public.avaliacoes a
           where a.avaliado_id = p.id and a.conta_na_nota)
  from public.pessoas p
  left join public.profissionais f on f.pessoa_id = p.id
  where p.id = pessoa and (
    exists (select 1 from public.conversas c
      where (c.cliente_id = p.id and c.profissional_id = private.minha_pessoa())
         or (c.profissional_id = p.id and c.cliente_id = private.minha_pessoa()))
    or exists (select 1 from public.pedidos d
      join public.chamados h on h.pedido_id = d.id
      where (d.cliente_id = p.id and h.profissional_id = private.minha_pessoa()
             and h.situacao in ('enviado','aceito'))
         or (h.profissional_id = p.id and d.cliente_id = private.minha_pessoa()
             and h.situacao = 'aceito')))
$$;

revoke execute on function public.meus_recebimentos(), public.perfil_publico(uuid)
  from public, anon;
grant execute on function public.meus_recebimentos(), public.perfil_publico(uuid)
  to authenticated;
