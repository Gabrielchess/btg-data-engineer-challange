-- =============================================================================
-- Query a) Top 5 operadoras com maior número de beneficiários ativos
-- Fonte: Gold layer – ans_gold_operadoras
-- =============================================================================

SELECT
    RANK_BENEFICIARIOS                      AS rank,
    CD_OPERADORA                            AS codigo_operadora,
    NM_RAZAO_SOCIAL                         AS nome_operadora,
    MODALIDADE_OPERADORA                    AS modalidade,
    TOTAL_BENEFICIARIOS_ATIVOS              AS total_beneficiarios_ativos,
    TOTAL_BENEFICIARIOS_HOSP                AS total_beneficiarios_hospitalares,
    TOTAL_BENEFICIARIOS_ODONT               AS total_beneficiarios_odontologicos,
    QT_MUNICIPIOS_ATUACAO                   AS municipios_de_atuacao,
    COMPETENCIA
FROM btg_pipeline.ans_gold_operadoras
WHERE COMPETENCIA = '202508'          -- ajuste para a competência desejada
  AND RANK_BENEFICIARIOS <= 5
ORDER BY RANK_BENEFICIARIOS;
