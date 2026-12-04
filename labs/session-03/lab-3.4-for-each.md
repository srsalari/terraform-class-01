# Lab 3.4: A fleet of VMs with `for_each`

**Objectives:** 4d (collections), 4e (`count`, `for_each`, `for`) · **Platform:** 🟦 your ESXi host (part A needs no host) · **Time:** 2:45–3:25 (40 min)

## Part A: `count` against `for_each`, with no ESXi (10 min)

`count-vs-foreach/` makes the same three things twice, with the built-in `terraform_data` resource (it only records a value, so nothing outside Terraform changes):

```bash
cd labs/session-03/count-vs-foreach
terraform init
terraform apply          # 6 resources
terraform state list
```

```
terraform_data.by_count[0]          <- web
terraform_data.by_count[1]          <- db
terraform_data.by_count[2]          <- cache
terraform_data.by_key["cache"]
terraform_data.by_key["db"]
terraform_data.by_key["web"]
```

Now **remove `"db"`** from the middle of the list: edit `main.tf` so that `names = ["web", "cache"]`.

```bash
terraform plan
```

| Version | What the plan does |
|---|---|
| `by_key` (`for_each`) | Destroys **only** `by_key["db"]` |
| `by_count` (`count`) | Changes `[1]` from `db` to `cache` and destroys `[2]`: the instances after the removed one **shift** |

`count` addresses things by position, so removing from the middle renames the rest. With real VMs that means destroying and recreating VMs you wanted to keep. **`for_each` addresses by key, so only the removed one goes.**

```bash
terraform destroy        # clean up
```

| Use | When |
|---|---|
| `count` | A number of **identical** things, or `count = var.enabled ? 1 : 0` to switch one thing on or off |
| `for_each` | Things that **differ** or have a name of their own: VMs, users, buckets. Needs a **map** or a **set of strings** |

## Part B: The VM fleet (25 min)

Folder: `labs/session-03/vm-lab`. By now the VM has the notes template from Lab 3.3. Budget on the shared host: **at most 3 VMs and about 1.5 GB of RAM** at the same time.

### Step 1: One variable describes the whole fleet

In `variables.tf`, **delete** the `vm` variable and add:

```hcl
variable "vms" {
  description = "The fleet: one entry per VM. The key becomes part of the VM name"
  type = map(object({
    host_num  = number                      # required: last part of the planned IP
    cpus      = optional(number, 1)
    memory_mb = optional(number, 256)
    disk_gb   = optional(number, 1)
    role      = optional(string, "general")
  }))
}
```

In `terraform.tfvars`:

```hcl
vms = {
  vm01 = { host_num = 11, cpus = 2, memory_mb = 1024, disk_gb = 8, role = "app" }
}
```

Your existing VM becomes the entry `vm01`. Same size, same name (`s01-vm01`).

### Step 2: `for_each` on the resource

In `main.tf`, remove `planned_ip` from `locals` and add instead:

```hcl
  planned_ips = {
    for name, spec in var.vms : name => cidrhost(var.subnet_cidr, spec.host_num)
  }
```

Change the VM resource (only the changed lines):

```hcl
resource "vsphere_virtual_machine" "vm" {
  for_each = var.vms

  name = "${var.student}-${each.key}"
  ...
  num_cpus = each.value.cpus
  memory   = each.value.memory_mb
  ...
  annotation = trimspace(templatefile("${path.module}/templates/annotation.tftpl", {
    owner = var.owner
    name  = "${var.student}-${each.key}"
    role  = each.value.role
    ip    = local.planned_ips[each.key]
    tags  = local.tags
  }))
  ...
    size = each.value.disk_gb
```

`each.key` is the map key, `each.value` is the object.

### Step 3: Outputs, now one per VM

Replace the content of `outputs.tf` with the fleet outputs (keep your `backup_token` output):

```hcl
output "vm_names" {
  value = [for vm in vsphere_virtual_machine.vm : vm.name]
}

output "vm_moids" {
  description = "Managed object ID per VM. Watch it when a VM is replaced"
  value       = { for key, vm in vsphere_virtual_machine.vm : key => vm.moid }
}

output "vm_power_states" {
  value = { for key, vm in vsphere_virtual_machine.vm : key => vm.power_state }
}

output "planned_ips" {
  value = local.planned_ips
}
```

Remove the old outputs that name `vsphere_virtual_machine.vm` without a key (`vm_name`, `vm_uuid`, `vm_network_id`, `vm_disk_path`...).

### Step 4: Don't lose your VM: a `moved` block

```bash
terraform plan
```

You will see something bad: **destroy** `vsphere_virtual_machine.vm` and **create** `vsphere_virtual_machine.vm["vm01"]`. The resource got a new address, and Terraform doesn't know it is the same VM. Tell it:

```hcl
moved {
  from = vsphere_virtual_machine.vm
  to   = vsphere_virtual_machine.vm["vm01"]
}
```

```bash
terraform plan
```

`vsphere_virtual_machine.vm has moved to vsphere_virtual_machine.vm["vm01"]`, and nothing else. No replacement. (`moved` is the safe way to refactor addresses; Session 6 covers it in depth.)

```bash
terraform apply
terraform state list
```

### Step 5: Add and remove VMs by editing a map

Add two entries to `vms` in `terraform.tfvars`:

```hcl
vms = {
  vm01 = { host_num = 11, cpus = 2, memory_mb = 1024, disk_gb = 8, role = "app" }
  web  = { host_num = 12, role = "web" }
  db   = { host_num = 13, role = "db" }
}
```

```bash
terraform plan           # Plan: 2 to add
terraform apply
terraform output vm_moids
```

Now take the fleet **down by one**, then **up by one**:

1. Delete the `db` line. `terraform plan`: only `db` is destroyed, `vm01` and `web` are untouched. Apply.
2. Add `cache = { host_num = 14, role = "cache" }`. `terraform plan`: only one VM is added. Apply.

**Question:** you change `web`'s `memory_mb` from 256 to 512. Which VMs change?

<details><summary>Answer</summary>

Only `web` (a CPU/memory change powers that VM off and on, as in Lab 2.1). The others are different keys, so they don't change. Add a `role` or a `tags` change instead and only the notes of that one VM change, with no power cycle.
</details>

### Step 6: Clean up

```bash
terraform destroy        # only if your instructor asks you to free the host's RAM
```

Otherwise leave everything as it is: Session 4 continues from this folder and this state. The finished files are in [`solution/`](solution).

## Troubleshooting

| Problem | Likely cause |
|---|---|
| `The "for_each" map includes keys derived from resource attributes` | `for_each` keys must be known at plan time. Use values from variables or locals, not from a resource that doesn't exist yet |
| `Invalid for_each argument ... set of string` | A list was given. Use `toset(list)` or a map |
| `Reference to undeclared ... vsphere_virtual_machine.vm` in an output | The output still names the VM without `[key]`. Use the `for` outputs above |
| Plan wants to destroy `vm` and create `vm["vm01"]` | The `moved` block is missing or has a typo (Step 4) |
| `Missing required attribute "host_num"` | In an `object`, only `optional(...)` attributes can be left out |
| `insufficient memory` on power-on | The host is full. Remove an entry from `vms`, or use `memory_mb = 256` |
