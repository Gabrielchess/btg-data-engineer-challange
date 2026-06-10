-- =============================================================================
-- Query c) Quantidade de beneficiários por município, em ordem decrescente
-- Fonte: Gold layer – ans_gold_municipios
-- =============================================================================

SELECT
    RANK_MUNICIPIO                          AS rank,
    CD_MUNICIPIO                            AS codigo_municipio,
    NM_MUNICIPIO                            AS municipio,
    SG_UF                                   AS uf,
    TOTAL_BENEFICIARIOS_ATIVOS              AS total_beneficiarios,
    QT_OPERADORAS                           AS qtd_operadoras,
    ROUND(
        100.0 * TOTAL_BENEFICIARIOS_ATIVOS
        / SUM(TOTAL_BENEFICIARIOS_ATIVOS) OVER (PARTITION BY COMPETENCIA),
        4
    )                                       AS pct_total,
    COMPETENCIA
FROM btg_pipeline.ans_gold_municipios
WHERE COMPETENCIA = '202508'
ORDER BY RANK_MUNICIPIO;
