# Production Environment Infrastructure
terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  
  backend "s3" {
    bucket         = "takeda-terraform-state-prod"
    key            = "prod/infrastructure.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}

# Configure AWS Provider
provider "aws" {
  region = var.aws_region
  
  default_tags {
    tags = {
      Environment   = var.environment
      Project       = "Data Collection Service"
      ManagedBy     = "Terraform"
      Account       = var.aws_account_id
      CostCenter    = "DevOps"
    }
  }
}

# Infrastructure Module
module "infrastructure" {
  source = "../../modules/infrastructure"
  
  # Environment Configuration
  environment    = var.environment
  project_name   = var.project_name
  aws_region     = var.aws_region
  
  # Network Configuration
  vpc_cidr        = var.vpc_cidr
  private_subnets = var.private_subnets
  public_subnets  = var.public_subnets
  
  # EKS Configuration
  kubernetes_version    = var.kubernetes_version
  node_instance_type    = var.node_instance_type
  node_min_size        = var.node_min_size
  node_max_size        = var.node_max_size
  node_desired_size    = var.node_desired_size
  
  # Database Configuration
  db_instance_class = var.db_instance_class
  db_name          = var.db_name
  db_username      = var.db_username
  db_password      = var.db_password
  
  # Redis Configuration
  redis_node_type = var.redis_node_type
  
  # API Gateway Configuration
  api_quota_limit = var.api_quota_limit
  api_rate_limit  = var.api_rate_limit
  api_burst_limit = var.api_burst_limit
  
  # Security Configuration
  domain_name = var.domain_name
  
  # GitHub Runner Configuration
  runner_instance_type = var.runner_instance_type
  key_pair_name       = var.key_pair_name
  github_token        = var.github_token
  github_repo         = var.github_repo
}

# Variables
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "data-collection"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.2.0.0/16"
}

variable "private_subnets" {
  description = "Private subnet CIDR blocks"
  type        = list(string)
  default     = ["10.2.1.0/24", "10.2.2.0/24"]
}

variable "public_subnets" {
  description = "Public subnet CIDR blocks"
  type        = list(string)
  default     = ["10.2.101.0/24", "10.2.102.0/24"]
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.28"
}

variable "node_instance_type" {
  description = "EKS node instance type"
  type        = string
  default     = "t3.large"
}

variable "node_min_size" {
  description = "Minimum number of nodes"
  type        = number
  default     = 2
}

variable "node_max_size" {
  description = "Maximum number of nodes"
  type        = number
  default     = 10
}

variable "node_desired_size" {
  description = "Desired number of nodes"
  type        = number
  default     = 3
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.small"
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "datacollection"
}

variable "db_username" {
  description = "Database username"
  type        = string
  default     = "dbadmin"
}

variable "db_password" {
  description = "Database password"
  type        = string
  sensitive   = true
}

variable "redis_node_type" {
  description = "Redis node type"
  type        = string
  default     = "cache.t3.small"
}

variable "api_quota_limit" {
  description = "API Gateway quota limit per day"
  type        = number
  default     = 100000
}

variable "api_rate_limit" {
  description = "API Gateway rate limit per second"
  type        = number
  default     = 1000
}

variable "api_burst_limit" {
  description = "API Gateway burst limit"
  type        = number
  default     = 2000
}

variable "domain_name" {
  description = "Domain name for SSL certificate"
  type        = string
  default     = "api.datacollection.com"
}

variable "runner_instance_type" {
  description = "GitHub runner instance type"
  type        = string
  default     = "t3.large"
}

variable "key_pair_name" {
  description = "EC2 Key Pair name"
  type        = string
}

variable "github_token" {
  description = "GitHub token for runner registration"
  type        = string
  sensitive   = true
}

variable "github_repo" {
  description = "GitHub repository URL"
  type        = string
}