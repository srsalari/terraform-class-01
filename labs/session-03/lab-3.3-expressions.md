# Lab 3.3: Expressions and functions

**Objective:** 4e (expressions, functions, `for`, conditionals, `templatefile`) · **Platform:** 🟦 your ESXi host (part A needs no host) · **Time:** 1:55–2:45 (50 min)

## Part A: Try them in `terraform console` (25 min)

```bash
cd labs/session-03/console-lab
terraform init            # skip if you did it in Lab 3.2
terraform console
```

`local.servers` is a list of objects: `name`, `cpus`, `memory_mb`, `role`, `host_num`.

### `for` expressions: build a new list or map from an old one

```hcl
> [for s in local.servers : s.name]                                  # list in, list out
> [for s in local.servers : upper(s.name)]
> {for s in local.servers : s.name => s.memory_mb}                   # map out: { } and =>
> {for s in local.servers : s.name => s.memory_mb if s.memory_mb > 256}   # if filters
> [for i, s in local.servers : "${i}: ${s.name}"]                    # two names = index and value
```

`[ ... ]` makes a list or tuple, `{ ... => ... }` makes a map. The result type follows the brackets.

### Splat: the short form of the simplest `for`

```hcl
> local.servers[*].name           # same as [for s in local.servers : s.name]
> local.servers[*].memory_mb
```

### Conditionals

```hcl
> var.env == "prod" ? "big" : "small"
> 1 > 0 ? "yes" : "no"
```

`condition ? value_if_true : value_if_false`. Both sides must have the same type. You will often see `count = var.enabled ? 1 : 0` to switch a resource on and off.

### Functions on strings, collections and networks

```hcl
> merge(local.defaults, local.extra)            # later maps win: env = "prod"
> lookup(local.sizes, "large", 512)             # 4096
> lookup(local.sizes, "huge", 512)              # 512: the default for a missing key
> keys(local.sizes)
> values(local.sizes)
> length(local.names)
> join("-", ["s01", "web"])
> format("%s-vm%02d", "s01", 3)                 # s01-vm03
> upper("web")
> coalesce("", "backup")                         # first value that is not null or ""
> cidrhost(var.subnet_cidr, 11)                  # 192.168.100.11
> cidrsubnet(var.subnet_cidr, 4, 2)              # 192.168.100.32/28
```

Ask the console for help: type a wrong function name and read the error; look up any function in the docs under *Functions*.

### `templatefile`: text with holes in it

`console-lab/templates/user-data.tftpl` is a cloud-init file. `${...}` inserts a value and `%{ ... }` adds `for` and `if`:

```hcl
> templatefile("templates/user-data.tftpl", { hostname = "web", admin_user = "ops", ssh_keys = ["ssh-ed25519 AAAA"], enable_ntp = true })
```

Change `enable_ntp` to `false`, and add a second key, then run it again.

> The VMs in this course have **no OS**, so nothing reads this file. In a real build it would become the VM's cloud-init user data. Here you only render it, which is the part that matters for the exam. Leave the console with `exit`.

**Question:** `[for s in local.servers : s.name]` and `local.servers[*].name` give the same result. When can you only use the `for`?

<details><summary>Answer</summary>

When you need an `if`, a calculation, or a map as the result: `{for s in local.servers : s.name => s.cpus}`. A splat can only pull one attribute out of every element, and always returns a list.
</details>

## Part B: Use them in `vm-lab` (25 min)

Folder: `labs/session-03/vm-lab`. The VM should have `var.vm` from Lab 3.2 and `No changes`.

### Step 1: Locals and variables

Add to `variables.tf`:

```hcl
variable "subnet_cidr" {
  description = "Subnet used to PLAN IP addresses. The VM has no OS, so nothing is configured on it"
  type        = string
  default     = "192.168.100.0/24"
}

variable "extra_tags" {
  description = "Extra key=value labels added to the VM's notes"
  type        = map(string)
  default     = {}
}
```

Add to the top of `main.tf`:

```hcl
locals {
  default_tags = {
    managed_by = "terraform"
    course     = "tf004"
  }
  tags = merge(local.default_tags, var.extra_tags)

  # Only a number written into the notes: a real VM would get it from cloud-init
  planned_ip = cidrhost(var.subnet_cidr, 11)
}
```

### Step 2: A template for the VM notes

Create `templates/annotation.tftpl` in `vm-lab`:

```
Managed by Terraform. Owner: ${owner}
Name: ${name}
Role: ${role}
Planned IP: ${ip}
%{ for key, value in tags ~}
${key}=${value}
%{ endfor ~}
```

(`~` trims the line break next to the directive, so there are no blank lines.)

### Step 3: Why `ignore_changes` is in the way

In `main.tf`, change the annotation line to:

```hcl
  annotation = trimspace(templatefile("${path.module}/templates/annotation.tftpl", {
    owner = var.owner
    name  = "${var.student}-vm01"
    role  = "app"
    ip    = local.planned_ip
    tags  = local.tags
  }))
```

```bash
terraform fmt && terraform validate
terraform plan
```

**It says `No changes`. But the notes should be different!** Remember Lab 2.4: the VM still has `lifecycle { ignore_changes = [annotation] }`. Terraform is **told to ignore** your new notes. `ignore_changes` hides code changes too, not only changes made by hand.

Remove the whole `lifecycle` block, then:

```bash
terraform plan           # ~ annotation: the notes change in place
terraform apply
```

`apply` changes the notes while the VM keeps running (no power cycle). Look at the notes in the Host Client, or `terraform show | grep -A8 annotation`.

### Step 4: Change a value, watch it flow

```bash
terraform plan -var 'extra_tags={ team = "infra", env = "lab" }'
terraform plan -var subnet_cidr=10.0.0.0/24
```

The notes show the new tags and the new IP, with no change to the VM's size. Put your own `extra_tags` in `terraform.tfvars` and `apply` if you like it:

```hcl
extra_tags = {
  team = "infra"
}
```

## Troubleshooting

| Problem | Likely cause |
|---|---|
| `Invalid function argument ... Invalid value for "vars"` | A name in the template (`${role}`) is missing from the map you pass to `templatefile` |
| `No such file` for the template | The path is relative to the module. Use `"${path.module}/templates/annotation.tftpl"` |
| Notes in the plan show `\n` instead of line breaks | Normal: the plan prints the string on one line. The Host Client shows real lines |
| `plan` keeps wanting to change the notes | A trailing newline from the template. Keep `trimspace(...)` around `templatefile` |
| `Inconsistent conditional result types` | The two sides of `?:` have different types: make both strings or both numbers |
