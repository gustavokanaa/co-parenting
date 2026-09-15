import { supabase } from './supabase'

// Fonte única de verdade do nome do usuário é auth.users.user_metadata.nome_completo.
// membros_familia.nome e posts_diario.autor_nome são só cópias gravadas no momento
// da entrada na família / publicação do post — nunca são atualizadas depois.
// Esta função busca o nome ATUAL de cada membro (ativo ou não) da família de uma
// criança, via RPC SECURITY DEFINER (o client não tem acesso direto a auth.users).
export async function buscarNomesAtuais(criancaId: string): Promise<Record<string, string>> {
    const { data } = await supabase.rpc('nomes_membros_familia', { p_crianca_id: criancaId })
    const mapa: Record<string, string> = {}
    if (data) for (const linha of data) mapa[linha.user_id] = linha.nome
    return mapa
}

// Resolve o nome a exibir para um autor de post: prioriza o nome atual (via mapa).
// Cai para o nome gravado no post só quando o autor não está mais na família
// (saiu ou foi removido) — membros_familia é hard-delete, então nesse caso não
// existe outra fonte de verdade disponível além do que foi salvo na hora do post.
export function nomeExibidoAutor(autorId: string, autorNomeArmazenado: string, mapaNomes: Record<string, string>): string {
    return mapaNomes[autorId] ?? autorNomeArmazenado
}
