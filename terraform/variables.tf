variable "aws_region" {
  description = "AWS region for the Minecraft server"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.small"
}

variable "instance_profile_name" {
  description = "Existing IAM instance profile for AWS Learner Lab"
  type        = string
  default     = "LabInstanceProfile"
}
