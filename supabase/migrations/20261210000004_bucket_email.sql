-- 10/12/2026: imagens do e-mail do código de acesso (RN-02).
-- Bucket público: o Gmail e o app de e-mail do iPhone baixam as imagens
-- sem sessão. Só leitura pública; quem sobe é o painel do Supabase.
-- Arquivos: tatu-codigo.jpg e tatu-logo-96.png (docs/email/imagens).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('email', 'email', true, 1048576, array['image/jpeg', 'image/png'])
on conflict (id) do nothing;
