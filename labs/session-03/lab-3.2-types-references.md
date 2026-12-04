# Lab 3.2: Complex types, a VM spec object and references

**Objectives:** 4d (complex types), 4b (resource attributes and references) · **Platform:** 🟦 your ESXi host (part A needs no host at all) · **Time:** 0:45–1:40 (55 min)

## Part A: The six types in `terraform console` (15 min)

No ESXi needed. `console-lab/` is a folder with no provider: only values to play with.

```bash
cd labs/session-03/console-lab
terraform init
terraform console
```

Try each line. `console` prints the value and its type shape:

```hcl
> local.names                    # list: ordered, repeats allowed
> local.names[1]
> toset(local.names)             # set: sorted, repeats gone, no index
> local.sizes                     # map: string keys, all values the same type
> local.sizes["medium"]
> local.pair                      # tuple: fixed length, each position its own type
> local.server                    # object: fixed keys, each key its own type
> local.server.cpus
> local.coords                    # tolist(...) turned 11 and true into strings. Why?
> local.sizes["huge"]             # an error: a missing key is never silently null
```

| Type | Looks like | Key facts |
|---|---|---|
| `list(string)` | `["a", "b"]` | Ordered, index from 0, duplicates allowed |
| `set(string)` | `toset(["a", "b"])` | No order, no duplicates, **no index**. `for_each` needs a set or a map |
| `map(number)` | `{ a = 1, b = 2 }` | String keys, **all values the same type** |
| `tuple([string, number])` | `["a", 1]` | Fixed length, each position has its own type |
| `object({ name = string, cpus = number })` | `{ name = "web", cpus = 2 }` | Fixed keys, each key has its own type |
| `any` | | Terraform works out the type. Avoid it in variables: you lose the type check |

**Question:** `toset(["web", "db", "web"])`: how many elements?

<details><summary>Answer</summary>

Two. A set drops duplicates. This is why `for_each = toset(var.names)` is safe, and also why a duplicate in the list silently disappears.
</details>

Leave the console with `exit` (or Ctrl-D).

## Part B: The VM size as one object (20 min)

Three loose variables (`cpus`, `memory_mb`, `disk_gb`) always travel together. One **object** variable says so, and checks the shape of the value for you.

In `variables.tf`, **delete** the `cpus`, `memory_mb` and `disk_gb` variables and add:

```hcl
variable "vm" {
  description = "Size of the VM"
  type = object({
    cpus      = optional(number, 2)
    memory_mb = optional(number, 1024)
    disk_gb   = optional(number, 8)
  })
  default = {}
}
```

`optional(type, default)` fills in a missing attribute. In `main.tf`:

```hcl
  num_cpus = var.vm.cpus
  memory   = var.vm.memory_mb
  ...
    size = var.vm.disk_gb
```

```bash
terraform fmt && terraform validate
terraform plan                                     # No changes
```

**Goal:** `No changes`. `default = {}` is a valid object: all three attributes take their `optional` defaults.

Now break it on purpose. Each time, read the error and fix it:

```bash
terraform plan -var 'vm={ memory_mb = "lots" }'    # wrong type
terraform plan -var 'vm={ cpu = 4 }'               # misspelled attribute: no error!
terraform plan -var 'vm={ memory_mb = 2048 }'      # valid: cpus and disk_gb keep their defaults
```

| Error | Meaning |
|---|---|
| `Invalid value for input variable ... a number is required` | A string was given where the type says `number` |
| *(no error)* for `cpu = 4` | Terraform silently **drops** attributes the type doesn't list, so `cpus` stays 2. A typo in an object variable is **not** caught: check the plan |

An object **without** `optional()` makes every attribute required. Try removing `default = {}` and `optional(...)` from one attribute: Terraform now asks for it.

## Part C: References between resources (15 min)

A VM does not copy values from the datastore or network. It **refers** to them by address, so a change in one place follows everywhere.

Look at `main.tf` and `data.tf`:

```hcl
datastore_id = data.vsphere_datastore.ds.id             # <TYPE>.<NAME>.<ATTRIBUTE>, data sources start with data.
network_id   = data.vsphere_network.net.id
```

Add outputs that read **from the VM** and **from data sources**. Add to `outputs.tf`:

```hcl
output "datastore_id" {
  value = data.vsphere_datastore.ds.id
}

output "vm_network_id" {
  description = "Read back from the VM itself"
  value       = vsphere_virtual_machine.vm.network_interface[0].network_id
}

output "vm_disk_path" {
  value = vsphere_virtual_machine.vm.disk[0].path
}
```

```bash
terraform apply          # only outputs change
terraform output
terraform state list     # the addresses you just wrote
```

| Address | Refers to |
|---|---|
| `vsphere_virtual_machine.vm` | The managed resource named `vm` |
| `data.vsphere_datastore.ds` | The data source named `ds` |
| `vsphere_virtual_machine.vm.network_interface[0]` | The first block of a repeated block (index) |
| `vsphere_virtual_machine.vm["vm01"]` | One instance made with `for_each` (Lab 3.4) |
| `var.vm.cpus` · `local.tags` | An input variable attribute · a local value |

Two things to notice:

1. `vm_network_id` equals `data.vsphere_network.net.id`: Terraform read the value back from the real VM, **not** from your code.
2. Every reference is also a **dependency**. The VM can only be created after the datastore and network are read, and Terraform works that order out by itself. Session 4 shows it with `terraform graph`.

> **With a vCenter** (instructor demo, or students with one): a `vsphere_folder` resource creates the folder, and the VM refers to `vsphere_folder.lab.path` through its `folder` argument. This is a reference to a **resource**, not to a data source, so Terraform creates the folder first. Hosts without vCenter have no folders.

## Troubleshooting

| Problem | Likely cause |
|---|---|
| `Unsupported attribute` on `var.cpus` | You removed the variable but not its uses in `main.tf` |
| `plan` shows `vm_disk_path = (known after apply)` | Normal when the VM is being created or replaced: the value does not exist yet |
| `Unsupported attribute` on `disk[0].path` | Typo, or an older provider. Check with `terraform providers` and `terraform version` |
