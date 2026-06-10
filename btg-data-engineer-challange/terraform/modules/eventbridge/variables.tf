variable "state_machine_arn" {
  type = string
}

variable "scheduler_role_arn" {
  type = string
}

variable "environment" {
  type = string
}

variable "cron_expression" {
  type    = string
  default = "cron(0 8 10 * ? *)"
}
