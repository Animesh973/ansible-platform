
output "aws_region" {
  value = var.aws_region
}

output "project_name" {
  value = var.project_name
}

output "image_tag" {
  value = var.image_tag
}

output "environment" {
  value = var.environment
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "nat_gateway_id" {
  value = module.vpc.nat_gateway_id
}

output "alb_dns_name" {
  description = "Public ALB DNS name for the frontend"
  value       = module.alb.public_alb_dns_name
}

output "target_group_arn" {
  description = "Frontend target group ARN (legacy output)"
  value       = module.alb.frontend_target_group_arn
}

output "frontend_target_group_arn" {
  value = module.alb.frontend_target_group_arn
}

output "backend_target_group_arn" {
  value = module.alb.backend_target_group_arn
}

output "backend_internal_alb_dns_name" {
  value = module.alb.internal_alb_dns_name
}

output "frontend_autoscaling_group_name" {
  value = module.frontend_asg.autoscaling_group_name
}

output "backend_autoscaling_group_name" {
  value = module.backend_asg.autoscaling_group_name
}

output "frontend_launch_template_id" {
  value = module.frontend_asg.launch_template_id
}

output "backend_launch_template_id" {
  value = module.backend_asg.launch_template_id
}

output "autoscaling_group_name" {
  description = "Frontend Auto Scaling Group name (legacy output)"
  value       = module.frontend_asg.autoscaling_group_name
}

output "launch_template_id" {
  description = "Frontend launch template ID (legacy output)"
  value       = module.frontend_asg.launch_template_id
}

output "ubuntu_ami_id" {
  value = module.frontend_asg.ami_id
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "efs_file_system_id" {
  value = module.efs.file_system_id
}

output "frontend_ec2_instance_profile" {
  value = module.iam.frontend_instance_profile_name
}

output "backend_ec2_instance_profile" {
  value = module.iam.backend_instance_profile_name
}

output "sns_topic_arn" {
  value = module.notifications.topic_arn
}

output "sns_otp_topic_arn" {
  description = "Persistent SNS topic ARN for user OTP emails"
  value       = module.notifications.otp_topic_arn
}

output "ssm_endpoint_ids" {
  value = {
    for service, endpoint in aws_vpc_endpoint.ssm :
    service => endpoint.id
  }
}

# DynamoDB outputs

output "users_table_name" {
  value = module.dynamodb.users_table_name
}

output "users_table_arn" {
  value = module.dynamodb.users_table_arn
}

output "contracts_table_name" {
  value = module.dynamodb.contracts_table_name
}

output "contracts_table_arn" {
  value = module.dynamodb.contracts_table_arn
}


# S3 outputs

output "pdf_bucket_name" {
  value = module.s3.bucket_name
}

output "pdf_bucket_arn" {
  value = module.s3.bucket_arn
}

output "pdf_bucket_region" {
  value = module.s3.bucket_region
}
# --------------------------------------------------
# BASTION OUTPUTS
# --------------------------------------------------

output "bastion_instance_id" {
  description = "Bastion EC2 instance ID"
  value       = module.bastion.bastion_instance_id
}

output "bastion_public_ip" {
  description = "Bastion public IP address"
  value       = module.bastion.bastion_public_ip
}

output "bastion_private_ip" {
  description = "Bastion private IP address"
  value       = module.bastion.bastion_private_ip
}

output "bastion_switch_service_hint" {
  description = "Example command to inspect or switch between frontend and backend instances from Bastion"
  value       = "ssh -A -i veridox-ansible.pem ubuntu@${module.bastion.bastion_public_ip}  # then run: switch-service status | connect frontend|backend | swap-ip"
}

output "ansible_ssh_key_pair_name" {
  description = "Terraform-managed EC2 key pair name shared by Bastion, Frontend, Backend, and Grafana"
  value       = aws_key_pair.ansible.key_name
}

output "ansible_ssh_key_ssm_param" {
  description = "SSM SecureString parameter holding the shared SSH private key"
  value       = aws_ssm_parameter.ansible_ssh_private_key.name
}

output "ansible_ssh_key_fetch_hint" {
  description = "One-time command to download the shared SSH private key locally for SSH into Bastion"
  value       = "aws ssm get-parameter --region ${var.aws_region} --name ${aws_ssm_parameter.ansible_ssh_private_key.name} --with-decryption --query Parameter.Value --output text > veridox-ansible.pem"
}

# --------------------------------------------------
# MONITORING OUTPUTS (CLOUDWATCH + GRAFANA — PROMETHEUS COMMENTED OUT)
# --------------------------------------------------

# output "prometheus_instance_id" {
#   description = "Prometheus EC2 instance ID"
#   value       = module.monitoring.prometheus_instance_id
# }
#
# output "prometheus_private_ip" {
#   description = "Prometheus EC2 private IP address"
#   value       = module.monitoring.prometheus_private_ip
# }

output "cloudwatch_metric_namespace" {
  description = "Custom CloudWatch namespace for EC2 memory and disk metrics"
  value       = "Veridox/EC2"
}

output "cloudwatch_log_groups" {
  description = "CloudWatch Log Groups feeding Grafana Logs Insights dashboards"
  value = {
    frontend = aws_cloudwatch_log_group.frontend.name
    backend  = aws_cloudwatch_log_group.backend.name
  }
}

output "grafana_instance_id" {
  description = "Grafana EC2 instance ID"
  value       = module.monitoring.grafana_instance_id
}

output "grafana_private_ip" {
  description = "Grafana EC2 private IP address"
  value       = module.monitoring.grafana_private_ip
}

output "grafana_bastion_url" {
  description = "Grafana UI URL proxied through the Bastion public IP (restricted to ssh_allowed_cidr)"
  value       = "http://${module.bastion.bastion_public_ip}:3000"
}

output "grafana_ssm_port_forward_hint" {
  description = "Access Grafana UI securely via SSM Session Manager port forwarding"
  value       = "aws ssm start-session --region ${var.aws_region} --target ${module.monitoring.grafana_instance_id} --document-name AWS-StartPortForwardingSession --parameters '{\"portNumber\":[\"3000\"],\"localPortNumber\":[\"3000\"]}'"
}
output "bastion_ssh_secret_name" {
  description = "AWS Secrets Manager secret holding Bastion ubuntu SSH password"
  value       = data.aws_secretsmanager_secret.bastion_ssh.name
}