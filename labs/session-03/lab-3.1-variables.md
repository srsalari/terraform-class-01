# Lab 3.1: Variables, outputs and secrets

**Objective:** 4c (input variables, outputs, `sensitive`) · **Platform:** 🟦 your ESXi host · **Time:** 0:00–0:45 (talk + lab)

Everything in Labs 3.1, 3.2 and 3.4 happens in **one folder**: `labs/session-03/vm-lab`. You continue with the VM from Session 2.

## Step 0: Move your VM into the new folder (10 min)

Same idea as Session 2: the state has to come with you, or Terraform will try to build a second VM.

```bash
cd labs/session-03/vm-lab

# MOVE the state (don't copy it): two folders with one state both own the VM.
mv ../../session-02/vm-lab/terraform.tfstate .
cp ../../session-02/vm-lab/terraform.tfvars .

export VSPHERE_SERVER="<ESXI_IP>"
export VSPHERE_USER="root"            # or the ESXi user you were given
export VSPHERE_PASSWORD='********'
export VSPHERE_ALLOW_UNVERIFIED_SSL=true

terraform init
terraform plan
```

**Goal:** `No changes. Your infrastructure matches the configuration.`

| `plan` shows instead | Why | Fix |
|---|---|---|
| `~ num_cpus`, `~ memory` ... | You kept different sizes in Session 2 | Copy your Session 2 `main.tf` here |
| `+ create` for the VM | No state here (not moved, or you destroyed the VM at the end of Session 2) | Move the state, or just `terraform apply` to build a new one |

## Step 1: Replace hard-coded values with variables (10 min)

`main.tf` has the CPU count, the memory, the disk size and your name (in the notes) written into the resource. Add **four** variables to `variables.tf`:

```hcl
variable "cpus" {
  description = "Number of virtual CPUs"
  type        = number
  default     = 2
}

variable "memory_mb" {
  description = "Memory in MB"
  type        = number
  default     = 1024
}

variable "disk_gb" {
  description = "Size of the first disk in GB"
  type        = number
  default     = 8
}

variable "owner" {
  description = "Who owns this VM. Goes into the VM notes"
  type        = string
  default     = "s01"   # use your own ID
}
```

Use them in `main.tf` (the lines to change):

```hcl
  num_cpus = var.cpus
  memory   = var.memory_mb
  ...
  annotation = "Managed by Terraform. Owner: ${var.owner}"
  ...
    size = var.disk_gb
```

```bash
terraform fmt
terraform validate
terraform plan
```

**Goal:** `No changes.` The defaults equal the old hard-coded values, so this is a pure refactor: the code is better, the VM is untouched. Whenever you restructure code, `No changes` is your proof that you did not break anything.

> A variable **without** a `default` (like `student`) has no fallback: Terraform asks for it, or you must provide it.

## Step 2: Where do values come from? Precedence (15 min)

Terraform looks for a variable's value in several places. **Later wins:**

| # | Source | Example |
|---|---|---|
| 1 | `default` in the `variable` block | `default = 1024` |
| 2 | Environment variable `TF_VAR_<name>` | `export TF_VAR_memory_mb=2048` |
| 3 | `terraform.tfvars` (then `terraform.tfvars.json`) | `memory_mb = 1536` |
| 4 | `*.auto.tfvars` (alphabetical order) | `big.auto.tfvars` |
| 5 | `-var` and `-var-file` on the command line (in the order given) | `-var memory_mb=3072` |

Try it with **`plan` only**. You are reading plans, not applying them:

```bash
terraform plan                                  # No changes (the default, 1024)

export TF_VAR_memory_mb=2048
terraform plan | grep memory                    # ~ memory = 1024 -> 2048   (rule 2)

echo 'memory_mb = 1536' >> terraform.tfvars
terraform plan | grep memory                    # 1536: the file beats the environment (rule 3)

echo 'memory_mb = 4096' > big.auto.tfvars
terraform plan | grep memory                    # 4096: *.auto.tfvars beats terraform.tfvars (rule 4)

terraform plan -var memory_mb=3072 | grep memory   # 3072: the command line beats everything (rule 5)
```

**Question:** you run `terraform plan -var-file=small.tfvars` and `small.tfvars` says `memory_mb = 512`, but `big.auto.tfvars` says `4096`. Which value is used?

<details><summary>Answer</summary>

`512`. `-var` and `-var-file` come last, so they win over `*.auto.tfvars`.
</details>

Clean up so the VM is back to normal:

```bash
unset TF_VAR_memory_mb
rm big.auto.tfvars
# remove the "memory_mb = 1536" line you appended to terraform.tfvars
terraform plan                                  # No changes again
```

> `terraform.tfvars` is in `.gitignore`. Put values that differ per person there (`student`, `owner`) and never commit secrets.

## Step 3: Outputs and `sensitive` (10 min)

Add a **secret** variable. It is only a demo: nothing uses it yet.

```hcl
variable "backup_token" {
  description = "A demo secret. Set it with: export TF_VAR_backup_token=..."
  type        = string
  sensitive   = true
  default     = null
}
```

Now try to expose it as an output. Add to `outputs.tf`:

```hcl
output "backup_token" {
  value = var.backup_token
}
```

```bash
export TF_VAR_backup_token='not-a-real-secret-123'
terraform plan
```

```
Error: Output refers to sensitive values
```

Terraform stops you from printing a secret by accident. If you really want an output, say so:

```hcl
output "backup_token" {
  description = "Demo only. Marked sensitive, but it is still in the state file"
  value       = var.backup_token
  sensitive   = true
}
```

```bash
terraform apply          # only the output changes: "Apply complete! Resources: 0 added, 0 changed, 0 destroyed."
terraform output                          # backup_token = <sensitive>
terraform output backup_token             # prints the real value
grep backup_token terraform.tfstate       # the secret is in the state file in plain text
```

| What `sensitive` does | What it does NOT do |
|---|---|
| Hides the value in `plan`, `apply` and `terraform output` | Encrypt the state file |
| Makes Terraform refuse an output that would leak it | Hide it from `terraform output NAME` or `-json` |

**Question:** how do you keep the secret out of the state file?

<details><summary>Answer</summary>

`sensitive` can't. That is why state must be protected (Session 6: remote backend) and why Session 4 covers ephemeral values and write-only arguments, which are never written to state.
</details>

## Troubleshooting

| Problem | Likely cause |
|---|---|
| Terraform asks `var.student Enter a value:` | `student` has no default and `terraform.tfvars` is missing. Copy it from Session 2 |
| `Error: Reference to undeclared input variable` | You used `var.memory_mb` but forgot to declare it in `variables.tf` |
| `plan` still shows 4096 after step 2 | `big.auto.tfvars` is still there. `rm` it |
| `Variables not allowed` in a `.tfvars` file | `.tfvars` files hold only `name = value` lines, no `var.` and no expressions |
