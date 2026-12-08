-- Cria o bucket PRIVADO "fotos" no Supabase Storage e as policies de acesso
-- em storage.objects. Cobre as duas frentes do beta:
--   - foto da criança:  {crianca_id}/perfil/{timestamp}.jpg
--   - fotos do Diário:  {crianca_id}/diario/{post_id}/{timestamp}.jpg
--
-- Regras:
--   - Ler (gerar URL assinada / baixar): qualquer membro ativo da família.
--   - Enviar/apagar foto de PERFIL: só Responsável Principal.
--   - Enviar foto no DIÁRIO: qualquer membro ativo da família.
--   - Apagar foto do DIÁRIO: só quem enviou (owner_id).
--   - Não há policy de UPDATE: nunca sobrescrevemos arquivo; troca = novo
--     arquivo + delete do antigo (evita cache servindo foto velha).
--
-- As colunas criancas.foto_url e posts_diario.foto_url (já existentes)
-- passam a guardar o CAMINHO do arquivo no bucket, não uma URL. A URL é
-- assinada na hora de exibir, com validade curta.
--
-- Checagem de família sempre via funções SECURITY DEFINER já existentes
-- (minhas_criancas / sou_responsavel_principal_de), para não recursar em RLS.

-- ── Bucket ──────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'fotos',
  'fotos',
  false,                                   -- NUNCA público
  5242880,                                 -- 5 MB (o app comprime antes; isso é só a trava)
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

-- ── Leitura: membro ativo da família ────────────────────────────────────
create policy "fotos_select_familia"
on storage.objects for select
to authenticated
using (
  bucket_id = 'fotos'
  and (storage.foldername(name))[1] in (select public.minhas_criancas()::text)
);

-- ── Perfil: só Responsável Principal envia ──────────────────────────────
-- O CASE garante que o cast ::uuid só roda se a pasta tiver formato de uuid
-- (um caminho malformado vira "negado", não erro).
create policy "fotos_insert_perfil_responsavel"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'fotos'
  and (storage.foldername(name))[2] = 'perfil'
  and case
        when (storage.foldername(name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        then public.sou_responsavel_principal_de(((storage.foldername(name))[1])::uuid)
        else false
      end
);

create policy "fotos_delete_perfil_responsavel"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'fotos'
  and (storage.foldername(name))[2] = 'perfil'
  and case
        when (storage.foldername(name))[1] ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        then public.sou_responsavel_principal_de(((storage.foldername(name))[1])::uuid)
        else false
      end
);

-- ── Diário: qualquer membro envia; só o autor apaga ─────────────────────
create policy "fotos_insert_diario_familia"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'fotos'
  and (storage.foldername(name))[2] = 'diario'
  and (storage.foldername(name))[1] in (select public.minhas_criancas()::text)
);

create policy "fotos_delete_diario_autor"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'fotos'
  and (storage.foldername(name))[2] = 'diario'
  and owner_id = (select auth.uid())::text
);
