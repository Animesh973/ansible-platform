variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "monitoring_sg_id" {
  description = "Optional legacy security group ID for Prometheus EC2 (commented out)"
  type        = string
  default     = ""
}

variable "grafana_sg_id" {
  description = "Security group ID for Grafana EC2 instance"
  type        = string
}

variable "instance_profile_name" {
  type = string
}

variable "instance_type" {
  description = "Prometheus EC2 instance type"
  type        = string
  default     = "t3.small"
}

variable "grafana_instance_type" {
  description = "Grafana EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "key_pair_name" {
  description = "EC2 key pair name attached to the Grafana instance for SSH/Ansible access"
  type        = string
}

variable "frontend_log_group" {
  description = "CloudWatch Log Group name for frontend logs"
  type        = string
}

variable "backend_log_group" {
  description = "CloudWatch Log Group name for backend logs"
  type        = string
}

variable "frontend_log_group_arn" {
  description = "CloudWatch Log Group ARN for frontend logs"
  type        = string
}

variable "backend_log_group_arn" {
  description = "CloudWatch Log Group ARN for backend logs"
  type        = string
}

variable "ssh_secret_arn" {
  description = "Optional Secrets Manager ARN storing the ubuntu SSH password"
  type        = string
  default     = ""
}