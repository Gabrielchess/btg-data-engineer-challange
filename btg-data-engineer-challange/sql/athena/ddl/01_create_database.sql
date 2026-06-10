-- =============================================================================
-- 01_create_database.sql
-- Create the Glue Data Catalog database for the pipeline.
-- Run once via Athena console or AWS CLI.
-- =============================================================================

CREATE DATABASE IF NOT EXISTS btg_pipeline
COMMENT 'BTG Data Engineer Challenge – ANS beneficiary pipeline (Medallion architecture)';
