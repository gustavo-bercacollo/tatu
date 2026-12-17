-- 16/12/2026 (#181, RN-157 a RN-159): o time confere o registro no conselho
-- pelo Painel do time (aba Registros) e libera ou marca "não encontrado".
-- Até aqui nada mudava a situação para 'liberada', e profissão regulada não
-- recebia chamado (#176). A consulta automática por empresa vem depois.

alter table public.profissoes_do_profissional
  add column registro_desde timestamptz,        -- entrou em análise
  add column registro_decidido_em timestamptz,
  add column registro_decidido_por text,
  add column registro_motivo text;

update public.profissoes_do_profissional
   set registro_desde = now()
 where registro_conselho is not null and situacao = 'em_analise';

-- Registro novo ou trocado: guarda quando entrou na fila.
create function private.marcar_registro_desde() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.registro_conselho is not null and new.situacao = 'em_analise'
     and (tg_op = 'INSERT' or old.situacao is distinct from 'em_analise'
          or (new.registro_conselho, new.registro_uf, new.registro_numero)
             is distinct from (old.registro_conselho, old.registro_uf, old.registro_numero)) then
    new.registro_desde := now();
    new.registro_motivo := null;
  end if;
  return new;
end $$;
-- Depois do reanalisar_registro (ordem alfabética dos gatilhos).
create trigger zz_marcar_registro_desde before insert or update
  on public.profissoes_do_profissional
  for each row execute function private.marcar_registro_desde();

-- Painel: fila. p_aba: 'esperando' ou 'decididos' (últimos 30 dias).
create function public.painel_fila_registros(p_aba text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  return (select coalesce(jsonb_agg(x order by x.desde), '[]'::jsonb) from (
    select f.id, p.nome, private.cpf_mascarado(p.cpf) as cpf, f.profissao,
           f.registro_conselho as conselho, f.registro_uf as uf,
           f.registro_numero as numero, f.situacao,
           coalesce(f.registro_desde, now()) as desde,
           private.mais_um_dia_util(private.mais_um_dia_util(coalesce(f.registro_desde, now()))) as prazo,  -- RN-157: 2 dias úteis
           f.registro_decidido_em as decidido_em,
           f.registro_decidido_por as decidido_por, f.registro_motivo as motivo
      from public.profissoes_do_profissional f
      join public.pessoas p on p.id = f.profissional_id
     where f.registro_conselho is not null
       and case when p_aba = 'esperando' then f.situacao = 'em_analise'
                else f.situacao in ('liberada', 'nao_encontrada')
                     and f.registro_decidido_em > now() - interval '30 days' end
     limit 200) x);
end $$;

-- Painel: decisão. 'liberar' ou 'nao_encontrado' (motivo obrigatório).
create function public.painel_decidir_registro(p_id uuid, p_decisao text, p_motivo text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  quem text := lower(coalesce(auth.jwt() ->> 'email', ''));
  f public.profissoes_do_profissional;
begin
  if not private.sou_do_time() then raise exception 'sem_acesso'; end if;
  if p_decisao not in ('liberar', 'nao_encontrado') then raise exception 'dados_invalidos'; end if;
  if p_decisao = 'nao_encontrado' and length(trim(coalesce(p_motivo, ''))) = 0 then
    raise exception 'motivo_obrigatorio';
  end if;
  select * into f from public.profissoes_do_profissional where id = p_id;
  if f.id is null or f.registro_conselho is null then raise exception 'sem_registro'; end if;
  update public.profissoes_do_profissional
     set situacao = case p_decisao when 'liberar' then 'liberada' else 'nao_encontrada' end,
         registro_decidido_em = now(), registro_decidido_por = quem,
         registro_motivo = case when p_decisao = 'liberar' then null
                                else left(trim(p_motivo), 200) end
   where id = p_id;
  perform private.avisar(f.profissional_id, 'profissional', 'registro',
    case p_decisao when 'liberar' then 'Registro conferido' else 'Não encontramos seu registro' end,
    case p_decisao
      when 'liberar' then 'Você já recebe chamados de ' || f.profissao || '.'
      else 'Confira o número e o estado do registro de ' || f.profissao || ' no app.' end,
    jsonb_build_object('tela', 'registro', 'profissao', f.profissao));
end $$;

revoke execute on function public.painel_fila_registros(text),
  public.painel_decidir_registro(uuid, text, text) from public, anon;
grant execute on function public.painel_fila_registros(text),
  public.painel_decidir_registro(uuid, text, text) to authenticated;
