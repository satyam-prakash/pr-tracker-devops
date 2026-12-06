variable "aws_region" {
  description = "AWS region to deploy PR Tracker into"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Resource name prefix"
  type        = string
  default     = "pr-tracker"
}

variable "instance_type" {
  description = "EC2 instance type for ASG application nodes"
  type        = string
  default     = "t3.small"
}

variable "monitor_instance_type" {
  description = "EC2 instance type for dedicated Nagios4 + singleton Poller node"
  type        = string
  default     = "t3.micro"
}

variable "asg_min_size" {
  description = "Minimum number of EC2 instances across 2 AZs"
  type        = number
  default     = 2
}

variable "asg_desired_capacity" {
  description = "Desired number of EC2 instances across 2 AZs"
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximum number of EC2 instances during auto-scaling"
  type        = number
  default     = 4
}

variable "redis_node_type" {
  description = "ElastiCache Redis node type for shared gateway rate limiting"
  type        = string
  default     = "cache.t3.micro"
}

variable "ssh_key_name" {
  description = "Name of an existing AWS EC2 Key Pair for SSH/Ansible access"
  type        = string
  default     = "pr-tracker-key"
}

variable "ssh_private_key_path" {
  description = "Local path to the SSH private key for Ansible"
  type        = string
  default     = "./pr-tracker-key.pem"
}

variable "allowed_ssh_cidr" {
  description = "CIDR allowed for SSH (22) and Nagios UI (8080); restrict to your IP in production"
  type        = string
  default     = "0.0.0.0/0"
}

variable "vpc_cidr" {
  description = "CIDR block for the PR Tracker VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Two public subnet CIDRs across 2 Availability Zones (ALB, ASG, Monitor)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Two private subnet CIDRs across 2 Availability Zones (ElastiCache Redis)"
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "repo_url" {
  description = "Git repository URL used by ASG instances for self-bootstrapping"
  type        = string
  default     = "https://github.com/satyam-prakash/pr-tracker-devops.git"
}

variable "repo_branch" {
  description = "Git branch deployed to ASG instances"
  type        = string
  default     = "main"
}

variable "ssm_prefix" {
  description = "AWS SSM Parameter Store path holding PR Tracker runtime secrets"
  type        = string
  default     = "/pr-tracker/prod"
}
