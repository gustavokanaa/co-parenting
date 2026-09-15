-- ─────────────────────────────────────────────────────────────────────────
-- DEV/TESTE — Recuperar família sem nenhum Responsável Principal
--
-- Cenário: sair_da_familia() permite DE PROPÓSITO que o último Responsável
-- Principal saia (ver comentário em sair_da_familia.sql sobre sucessão
-- automática ficar para uma versão futura). Isso pode deixar uma família
-- "órfã" — sem ninguém com papel = 'responsavel_principal' — travando o
-- convite de novos membros (só Responsável Principal pode convidar).
--
-- Este NÃO é um caminho da aplicação: não é uma function SECURITY DEFINER
-- grantada para `authenticated`, não é chamado por nenhum código do app,
-- e não deve virar um. Se fosse, qualquer Participante Familiar poderia se
-- autopromover — furo de segurança. É só SQL solto, rodado manualmente por
-- quem tem acesso ao SQL Editor do Supabase (roda como admin, ignora RLS).
--
-- Rode a ETAPA 1 pra identificar a família e o membro a promover, ajuste o
-- id na ETAPA 2 e rode. Nada disso precisa (nem deve) ser commitado como
-- parte do fluxo normal do app.
-- ─────────────────────────────────────────────────────────────────────────

-- ETAPA 0 — diagnóstico bruto, sem filtro nenhum: lista TODAS as linhas de
-- membros_familia que existem hoje (qualquer família, ativa ou não). Use
-- esta se a ETAPA 1 voltar vazia pra uma família que você sabe que tem
-- gente ativa nela — ajuda a ver se sobrou algum responsavel_principal
-- "escondido" (por isso a família não conta como órfã) ou se o ativo
-- está false por algum motivo inesperado.
select
    mf.id as membro_id,
    mf.crianca_id,
    c.nome as crianca_nome,
    mf.nome as membro_nome,
    mf.papel,
    mf.vinculo,
    mf.ativo,
    u.email
from public.membros_familia mf
join public.criancas c on c.id = mf.crianca_id
left join auth.users u on u.id = mf.user_id
order by mf.crianca_id, mf.papel;

-- ETAPA 1 — lista famílias sem nenhum Responsável Principal ativo e seus membros
select
    mf.crianca_id,
    c.nome as crianca_nome,
    mf.id as membro_id,
    mf.nome as membro_nome,
    mf.papel,
    mf.vinculo,
    u.email
from public.membros_familia mf
join public.criancas c on c.id = mf.crianca_id
join auth.users u on u.id = mf.user_id
where mf.ativo = true
  and mf.crianca_id in (
      select crianca_id
      from public.membros_familia
      where ativo = true
      group by crianca_id
      having count(*) filter (where papel = 'responsavel_principal') = 0
  )
order by mf.crianca_id, mf.papel;

-- ETAPA 2 — promove o membro escolhido a Responsável Principal
-- Troque '<membro_id-aqui>' pelo valor de "membro_id" retornado acima.
update public.membros_familia
set papel = 'responsavel_principal'
where id = '<membro_id-aqui>';

-- Verificação rápida (opcional): confirma que a família deixou de estar órfã.
-- select papel, count(*) from public.membros_familia
-- where crianca_id = '<crianca_id-aqui>' and ativo = true group by papel;
-- ─────────────────────────────────────────────────────────────────────────

-- ─────────────────────────────────────────────────────────────────────────
-- ETAPAS A/B — Recriar vínculo de quem SAIU (não de quem foi excluído)
--
-- sair_da_familia() e a exclusão de participante fazem DELETE definitivo em
-- membros_familia. Não existe soft-delete/histórico nessa tabela — a linha
-- é apagada de vez, então NENHUMA consulta em membros_familia vai trazer de
-- volta quem saiu, seja qual for o filtro. A conta da pessoa em auth.users
-- continua existindo (sair_da_familia só remove o vínculo, não a conta) —
-- então o caminho é recriar a linha do vínculo, não "encontrar" a antiga.
--
-- Colunas conferidas em Convites.tsx (fluxo normal de aceitar convite), pra
-- manter o insert manual no mesmo formato que o app já usa.
-- ─────────────────────────────────────────────────────────────────────────

-- ETAPA A — encontre o user_id da pessoa pelo e-mail da conta dela
select id as user_id, email from auth.users where email = 'email-da-pessoa@exemplo.com';

-- ETAPA B — recria o vínculo dela como Responsável Principal na família
-- Troque <user_id-aqui> (resultado da ETAPA A), <crianca_id-aqui> (visto na
-- ETAPA 0, coluna crianca_id de qualquer membro que sobrou nessa família) e
-- o nome/vínculo da pessoa.
insert into public.membros_familia (crianca_id, user_id, nome, vinculo, papel, ativo)
values (
    '<crianca_id-aqui>',
    '<user_id-aqui>',
    'Nome da pessoa',
    'mae', -- ajuste pro vinculo correto (ver ids em src/lib/vinculos.ts)
    'responsavel_principal',
    true
);
-- ─────────────────────────────────────────────────────────────────────────
