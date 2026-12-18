-- #288 (RN-119): foto e documento no chat, dos dois lados.
-- 1. minhas_conversas traz o arquivo de cada mensagem (antes só o texto).
-- 2. O aviso no celular diz "documento" quando o arquivo é um PDF.
do $$
declare
  def text;
  t record;
begin
  for t in select * from (values
    ('public.minhas_conversas()',
     '''id'', t.id, ''texto'', t.texto,',
     '''id'', t.id, ''texto'', t.texto, ''anexo'', t.anexo,', 1),
    ('private.aviso_mensagem()',
     'when new.anexo is not null then ''Enviou uma foto.''',
     'when new.anexo ilike ''%.pdf'' then ''Enviou um documento.''
           when new.anexo is not null then ''Enviou uma foto.''', 2)
  ) v(funcao, antigo, troca, vezes) loop
    def := pg_get_functiondef(t.funcao::regprocedure);
    if (length(def) - length(replace(def, t.antigo, ''))) / length(t.antigo)
       <> t.vezes then
      raise exception 'trecho não encontrado em %', t.funcao;
    end if;
    execute replace(def, t.antigo, t.troca);
  end loop;
end $$;

notify pgrst, 'reload schema';
