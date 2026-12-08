// ── NOVO — Storage de fotos (bucket PRIVADO "fotos") ──
// Convenção de caminhos (as policies do banco dependem dela):
//   {crianca_id}/perfil/{timestamp}.jpg
//   {crianca_id}/diario/{post_id}/{timestamp}.jpg
// No banco guardamos só o CAMINHO. A URL é assinada na hora de exibir.
import { useEffect, useState } from 'react'
import { supabase } from './supabase'

const BUCKET = 'fotos'
const VALIDADE_URL_SEGUNDOS = 60 * 60 // 1h: suficiente para a sessão, curto se o link vazar

/**
 * Reduz a imagem no navegador antes do upload (cota do plano Free).
 * Redimensiona pelo maior lado e reexporta como JPEG.
 * Uma foto de celular de ~4 MB costuma cair para ~150–400 KB.
 */
export async function comprimirImagem(arquivo: File, maiorLado = 1280, qualidade = 0.8): Promise<Blob> {
    const bitmap = await createImageBitmap(arquivo)
    const escala = Math.min(1, maiorLado / Math.max(bitmap.width, bitmap.height))
    const largura = Math.round(bitmap.width * escala)
    const altura = Math.round(bitmap.height * escala)

    const canvas = document.createElement('canvas')
    canvas.width = largura
    canvas.height = altura
    const ctx = canvas.getContext('2d')
    if (!ctx) throw new Error('Canvas indisponível neste navegador')
    ctx.drawImage(bitmap, 0, 0, largura, altura)
    bitmap.close()

    return new Promise((resolve, reject) => {
        canvas.toBlob(
            blob => (blob ? resolve(blob) : reject(new Error('Falha ao comprimir imagem'))),
            'image/jpeg',
            qualidade,
        )
    })
}

/** Envia a foto de perfil da criança e devolve o caminho salvo no bucket. */
export async function enviarFotoCrianca(criancaId: string, arquivo: File): Promise<string> {
    const blob = await comprimirImagem(arquivo, 512, 0.85)
    const caminho = `${criancaId}/perfil/${Date.now()}.jpg`
    const { error } = await supabase.storage
        .from(BUCKET)
        .upload(caminho, blob, { contentType: 'image/jpeg', upsert: false })
    if (error) throw error
    return caminho
}

/** Apaga um arquivo do bucket. Falha aqui não deve travar a UI (vira lixo órfão, não vazamento). */
export async function removerFoto(caminho: string): Promise<void> {
    const { error } = await supabase.storage.from(BUCKET).remove([caminho])
    if (error) console.warn('[fotos] não foi possível remover', caminho, error.message)
}

/** Gera uma URL assinada (temporária) para exibir a foto. */
export async function urlAssinada(caminho: string): Promise<string | null> {
    const { data, error } = await supabase.storage
        .from(BUCKET)
        .createSignedUrl(caminho, VALIDADE_URL_SEGUNDOS)
    if (error) {
        console.warn('[fotos] não foi possível assinar', caminho, error.message)
        return null
    }
    return data.signedUrl
}

/** Hook: recebe o caminho salvo no banco e devolve a URL assinada (ou null). */
export function useUrlFoto(caminho: string | null | undefined): string | null {
    const [resultado, setResultado] = useState<{ caminho: string; url: string | null } | null>(null)

    useEffect(() => {
        if (!caminho) return
        let ativo = true
        urlAssinada(caminho).then(url => { if (ativo) setResultado({ caminho, url }) })
        return () => { ativo = false }
    }, [caminho])

    // Ignora resultado de um caminho anterior (troca de foto em andamento)
    return caminho && resultado?.caminho === caminho ? resultado.url : null
}
// ── FIM NOVO ──
