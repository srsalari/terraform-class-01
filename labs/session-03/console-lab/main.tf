# A playground for Labs 3.2 and 3.3. No provider, no ESXi, no credentials:
# run `terraform init` once, then `terraform console`.

terraform {
  required_version = ">= 1.12.0"
}

variable "subnet_cidr" {
  type    = string
  default = "192.168.100.0/24"
}

variable "env" {
  type    = string
  default = "lab"
}

# Complex types, written out so you can poke at them in the console
locals {
  names  = ["web", "db", "cache", "db"]                  # a list: ordered, can repeat
  sizes  = { small = 256, medium = 1024, large = 4096 }  # a map: string keys, one value type
  unique = toset(local.names)                            # a set: no order, no repeats
  coords = tolist(["web", 11, true])                     # converted to list(string)
  pair   = ["web", 11, true]                             # a tuple: fixed length, mixed types
  server = { name = "web", cpus = 2, tags = ["a", "b"] } # an object: fixed keys, mixed types

  servers = [
    { name = "web", cpus = 1, memory_mb = 256, role = "web", host_num = 12 },
    { name = "db", cpus = 2, memory_mb = 1024, role = "db", host_num = 13 },
    { name = "cache", cpus = 1, memory_mb = 512, role = "cache", host_num = 14 },
  ]

  defaults = { managed_by = "terraform", env = var.env }
  extra    = { team = "infra", env = "prod" }
}

output "hint" {
  value = "Run: terraform console, then try the expressions from Lab 3.2 and 3.3"
}
