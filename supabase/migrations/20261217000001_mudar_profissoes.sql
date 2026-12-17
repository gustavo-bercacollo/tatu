-- 17/12/2026 (#229, RN-359): o profissional pode remover uma profissão (e
-- adicionar outra), com limite: até 3 mudanças a cada 30 dias, somando o que
-- adiciona e o que tira (configurável). Quem barra é o servidor. A primeira
-- escolha (cadastro) não conta. Não remove profissão com serviço em
-- andamento. Avaliações recebidas ficam no perfil.

insert into public.configuracoes (chave, valor, sobre) values
  ('profissoes_mudancas_30d', 3,
   'RN-359: mudanças de profissão (adicionar ou remover) a cada 30 dias')
on conflict (chave) do nothing;

create function private.limitar_mudancas_profissoes(eu uuid, p jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  antigas text[];
  novas text[];
  tiradas text[];
  n int;
begin
  select coalesce(array_agg(profissao), '{}') into antigas
    from public.profissoes_do_profissional where profissional_id = eu;
  -- Cadastro (ainda sem profissão): não conta.
  if cardinality(antigas) = 0 then return; end if;
  select coalesce(array_agg(e ->> 'profissao'), '{}') into novas
    from jsonb_array_elements(coalesce(p, '[]'::jsonb)) e;
  tiradas := array(select unnest(antigas) except select unnest(novas));
  n := cardinality(tiradas)
     + cardinality(array(select unnest(novas) except select unnest(antigas)));
  if n = 0 then return; end if;
  -- Serviço em andamento daquela profissão: não remove.
  if exists (select 1 from public.pedidos d
              where d.profissional_id = eu and d.profissao = any(tiradas)
                and d.situacao in ('negociando', 'valor_confirmado', 'a_caminho',
                                   'chegou', 'em_servico', 'aguardando_confirmacao')) then
    perform private.recusar('profissao_em_servico', null);
  end if;
  for i in 1..n loop
    perform private.checar_limite('profissoes', eu::text,
      private.config('profissoes_mudancas_30d', 3), 30 * 86400,
      'muitas_mudancas_profissoes');
    perform private.contar_uso('profissoes', eu::text);
  end loop;
end $$;
revoke execute on function private.limitar_mudancas_profissoes(uuid, jsonb) from public;

-- Confere antes de apagar, nas duas funções que gravam as profissões (a
-- definição vem do próprio banco, como na 20261215000002).
do $$
declare
  t record;
  def text;
begin
  for t in select * from (values
    ('public.salvar_cadastro_profissional(text, text, jsonb)',
     'delete from public.profissoes_do_profissional where profissional_id = eu;'),
    ('public.salvar_perfil_profissional(text, text, text, integer, jsonb)',
     'delete from public.profissoes_do_profissional x')
  ) v(f, antigo) loop
    def := pg_get_functiondef(t.f::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo) <> 1 then
      raise exception 'trecho antigo não encontrado uma vez só em %', t.f;
    end if;
    execute replace(def, t.antigo,
      'perform private.limitar_mudancas_profissoes(eu, p_profissoes);' || chr(10)
      || '    ' || t.antigo);
  end loop;
end $$;
