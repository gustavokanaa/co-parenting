-- ─────────────────────────────────────────────────────────────────────────
-- Sair da Família (tela Familia.tsx — ação sobre o próprio vínculo)
--
-- Diferença em relação à exclusão de Participante Familiar
-- (rls_excluir_participante.sql): aquela é feita via DELETE direto do
-- client, e a policy trava explicitamente papel = 'participante_familiar'
-- — ou seja, um Responsável Principal NUNCA consegue remover o próprio
-- vínculo (nem o de outro Responsável Principal) por ali. Este é o
-- caminho oficial para a autoexclusão.
--
-- Por que uma função SECURITY DEFINER em vez de mexer na policy de DELETE:
-- não queremos abrir uma brecha de policy que, por engano, deixe um
-- Responsável Principal excluir OUTRO Responsável Principal (regra
-- intencional do projeto). Uma função dedicada restringe estruturalmente
-- o alvo ao próprio auth.uid() — não recebe id de membro como parâmetro,
-- então não há como apontar para o vínculo de outra pessoa.
--
-- Decisão consciente: é permitido sair mesmo sendo o ÚLTIMO Responsável
-- Principal da família (a família pode ficar temporariamente sem nenhum
-- Responsável Principal). Sucessão automática de Responsável Principal
-- fica para uma versão futura — não implementada aqui.
--
-- Retorno: `true` se um vínculo ativo do usuário foi removido, `null` se
-- nenhuma linha foi afetada (ex.: usuário já não tinha vínculo algum).
-- O client (Familia.tsx) trata qualquer coisa diferente de `true` como
-- falha explícita, no mesmo espírito do padrão data.length === 0 usado
-- para delete direto — só que aqui não há .select() encadeável por ser RPC.
--
-- Rode este script no SQL Editor do Supabase (projeto Parenta).
-- Idempotente: pode ser executado novamente sem erro.
-- ─────────────────────────────────────────────────────────────────────────

create or replace function public.sair_da_familia()
returns boolean
language sql
security definer
set search_path = public
as $func$
    delete from public.membros_familia
    where user_id = auth.uid()
    returning true;
$func$;

grant execute on function public.sair_da_familia() to authenticated;

-- ─────────────────────────────────────────────────────────────────────────
-- Verificação rápida (opcional): confirma que a função foi criada.
-- select proname, prosecdef from pg_proc where proname = 'sair_da_familia';
-- ─────────────────────────────────────────────────────────────────────────
