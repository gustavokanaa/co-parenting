-- ─────────────────────────────────────────────────────────────────────────
-- Nome do usuário (tela "Meu Perfil") — leitura sob demanda, sem propagação
--
-- ANTES: o nome do usuário era gravado em 3 lugares (auth.users.user_metadata,
-- membros_familia.nome, posts_diario.autor_nome), e editar o nome em "Meu
-- Perfil" tentava propagar a mudança pras 2 cópias via
-- atualizar_nome_em_familia(). Essa propagação podia falhar (erro relatado:
-- "alteração foi realizada, mas não foi possível seguir com a alteração na
-- família/diário"), deixando o dado inconsistente entre telas.
--
-- AGORA: auth.users.user_metadata.nome_completo é a ÚNICA fonte de verdade.
-- Editar o nome só atualiza ela (supabase.auth.updateUser) — não existe mais
-- nenhuma propagação manual. membros_familia.nome e posts_diario.autor_nome
-- continuam existindo na tabela (não foram removidas), mas o app não lê mais
-- delas para exibir o nome de um membro atualmente na família — ele resolve
-- o nome sempre a partir de auth.users, via a função abaixo.
--
-- Exceção: posts_diario.autor_nome ainda É lido como fallback exclusivamente
-- para posts cujo autor não está mais na família (saiu ou foi removido) —
-- membros_familia é hard-delete (sem soft-delete/histórico), então nesse caso
-- não existe outra fonte de verdade disponível além do nome salvo no post.
--
-- Por que SECURITY DEFINER: o client (papel "authenticated") não tem acesso
-- de leitura ao schema auth (auth.users), então não dá pra fazer esse join
-- direto do front. A função roda com privilégio de dono, lê
-- auth.users.raw_user_meta_data, e só retorna nomes de membros da MESMA
-- criança de quem está chamando — quem chama precisa ser membro ativo dessa
-- criança (mesmo padrão de sou_responsavel_principal_de(), evitando checagem
-- solta sem função definer).
--
-- Rode este script no SQL Editor do Supabase (projeto Parenta).
-- Idempotente: pode ser executado novamente sem erro.
-- ─────────────────────────────────────────────────────────────────────────

-- Remove a função de propagação antiga — não deve mais ser chamada por nada.
drop function if exists public.atualizar_nome_em_familia(text);

create or replace function public.nomes_membros_familia(p_crianca_id uuid)
returns table (user_id uuid, nome text)
language sql
security definer
set search_path = public
stable
as $func$
    select mf.user_id, coalesce(u.raw_user_meta_data->>'nome_completo', 'Responsável') as nome
    from public.membros_familia mf
    join auth.users u on u.id = mf.user_id
    where mf.crianca_id = p_crianca_id
      and exists (
          select 1
          from public.membros_familia eu
          where eu.crianca_id = p_crianca_id
            and eu.user_id = auth.uid()
            and eu.ativo = true
      );
$func$;

grant execute on function public.nomes_membros_familia(uuid) to authenticated;

-- ─────────────────────────────────────────────────────────────────────────
-- Verificação rápida (opcional):
-- select proname from pg_proc where proname = 'atualizar_nome_em_familia'; -- deve voltar vazio
-- select proname, prosecdef from pg_proc where proname = 'nomes_membros_familia';
-- ─────────────────────────────────────────────────────────────────────────
