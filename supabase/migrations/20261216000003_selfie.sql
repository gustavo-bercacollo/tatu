-- 16/12/2026 (#200, RN-357): preço da prova de vida (Didit, centavos de US$),
-- cobrada junto da selfie comparada com a base oficial.
insert into public.configuracoes (chave, valor, sobre) values
  ('verif_preco_vida', 10, 'RN-357: prova de vida da selfie (centavos de US$)')
on conflict (chave) do nothing;
