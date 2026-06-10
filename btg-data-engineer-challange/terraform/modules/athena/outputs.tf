output "glue_database_name" {
  value = aws_glue_catalog_database.pipeline.name
}

output "workgroup_name" {
  value = aws_athena_workgroup.pipeline.name
}
