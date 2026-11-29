terraform {
  required_version = ">= 1.5"
  required_providers {
    aws         = { source = "hashicorp/aws", version = "~> 6.71.0" }
    google      = { source = "hashicorp/google", version = "~> 8.8.1" }
    google-beta = { source = "hashicorp/google-beta", version = "~> 8.9.0" }
  }
}

provider "aws" {
  region = var.aws_region
}

provider "google" {
  project = var.gcp_project
  region  = var.gcp_region
}

provider "google-beta" {
  project = var.gcp_project
  region  = var.gcp_region
}