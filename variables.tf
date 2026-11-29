variable "aws_region" {
  type    = string
  default = "ap-northeast-1"
}

variable "aws_account_id" {
  type        = string
  description = "AWS account that accepts the interconnect"
}

variable "gcp_project" {
  type = string
}

variable "gcp_region" {
  type    = string
  default = "asia-northeast1"
}

variable "gcp_zone" {
  type    = string
  default = "asia-northeast1-a"
}

variable "gcp_subnet_cidr" {
  type    = string
  default = "10.10.10.0/24"
}

variable "aws_vpc_cidr" {
  type    = string
  default = "10.20.20.0/24"
}

variable "aws_subnet_cidr" {
  type    = string
  default = "10.20.20.0/24"
}

variable "my_ip_cidr" {
  type        = string
  description = "Your own address, for the SSH rule on the EC2 security group"
}

variable "aws_asn" {
  type    = number
  default = 64512
}
