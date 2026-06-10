-- =============================================================================
-- Query b) Faixa etária com mais beneficiários e quantos são
-- Fonte: Gold layer – ans_gold_faixa_etaria
-- =============================================================================

-- ── b.1  Resultado consolidado (ambos os sexos) ──────────────────────────────
SELECT
    DE_FAIXA_ETARIA                         AS faixa_etaria,
    DE_FAIXA_ETARIA_REDU                    AS faixa_etaria_reduzida,
    SUM(TOTAL_BENEFICIARIOS_ATIVOS)         AS total_beneficiarios,
    COMPETENCIA
FROM btg_pipeline.ans_gold_faixa_etaria
WHERE COMPETENCIA = '202508'
GROUP BY DE_FAIXA_ETARIA, DE_FAIXA_ETARIA_REDU, COMPETENCIA
ORDER BY total_beneficiarios DESC
LIMIT 1;


-- ── b.2  Ranking completo por faixa etária (todas as posições) ───────────────
SELECT
    RANK() OVER (
        PARTITION BY COMPETENCIA
        ORDER BY SUM(TOTAL_BENEFICIARIOS_ATIVOS) DESC
    )                                       AS rank,
    DE_FAIXA_ETARIA                         AS faixa_etaria,
    SUM(TOTAL_BENEFICIARIOS_ATIVOS)         AS total_beneficiarios,
    ROUND(
        100.0 * SUM(TOTAL_BENEFICIARIOS_ATIVOS)
        / SUM(SUM(TOTAL_BENEFICIARIOS_ATIVOS)) OVER (PARTITION BY COMPETENCIA),
        2
    )                                       AS pct_total,
    COMPETENCIA
FROM btg_pipeline.ans_gold_faixa_etaria
WHERE COMPETENCIA = '202508'
GROUP BY DE_FAIXA_ETARIA, COMPETENCIA
ORDER BY total_beneficiarios DESC;
