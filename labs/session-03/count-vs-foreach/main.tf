# Lab 3.4, part A: count vs for_each, with no provider and no ESXi.
# terraform_data is built into Terraform: it only records a value in state.

terraform {
  required_version = ">= 1.12.0"
}

locals {
  names = ["web", "db", "cache"]
}

# Version 1: count. The instances are numbered 0, 1, 2.
resource "terraform_data" "by_count" {
  count = length(local.names)
  input = local.names[count.index]
}

# Version 2: for_each. The instances are named by key.
resource "terraform_data" "by_key" {
  for_each = toset(local.names)
  input    = each.key
}
