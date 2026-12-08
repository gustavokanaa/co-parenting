// ── NOVO — avatar da criança: foto (URL assinada) com fallback para o emoji ──
import { useUrlFoto } from '../lib/fotos'

interface Props {
    fotoPath?: string | null
    emoji?: string | null
    className?: string // tamanho, borda e tamanho do emoji ficam com quem usa
}

export default function AvatarCrianca({ fotoPath, emoji, className = '' }: Props) {
    const url = useUrlFoto(fotoPath)
    return (
        <div className={`rounded-full bg-white/20 flex items-center justify-center overflow-hidden ${className}`}>
            {url
                ? <img src={url} alt="Foto da criança" className="w-full h-full object-cover" />
                : (emoji || '🧒')}
        </div>
    )
}
// ── FIM NOVO ──
