# Session 3: Configuration I (variables, types, expressions)

3:30 in total: 3:15 of teaching plus one 15-minute break. Objectives: 4b, 4c, 4d, 4e.

| Time | Block | Material |
|---|---|---|
| 0:00 | Move the Session 2 VM into the new `vm-lab`; variables, `.tfvars`, `TF_VAR_`, precedence, outputs, `sensitive` (4c) | [Lab 3.1](lab-3.1-variables.md) |
| 0:45 | Complex types: list, map, set, object, tuple, `optional()` (4d) | [Lab 3.2](lab-3.2-types-references.md), parts A and B |
| 1:15 | Resource attributes, references and addresses (4b) | Lab 3.2, part C |
| 1:40 | **Break** | |
| 1:55 | Expressions and functions: `for`, conditionals, splat, `cidrhost`, `templatefile`, `merge`, `lookup`, `terraform console` (4e) | [Lab 3.3](lab-3.3-expressions.md) |
| 2:45 | A fleet of VMs with `for_each`; `count` against `for_each` (4d, 4e) | [Lab 3.4](lab-3.4-for-each.md) |
| 3:25 | Recap | Quiz (in class) |

Labs 3.1, 3.2 (part C) and 3.4 (part B) run in **one folder**, [`vm-lab/`](vm-lab), which continues with the VM from Session 2. The two playgrounds need **no ESXi at all**: [`console-lab/`](console-lab) (Labs 3.2 and 3.3, part A) and [`count-vs-foreach/`](count-vs-foreach) (Lab 3.4, part A). [`solution/`](solution) holds `vm-lab` as it should look at the end.

## Lab platform: the team's own ESXi at work

Same as Session 2: each student runs Terraform **from their own laptop** against the team's ESXi server, straight to the host, no vCenter needed.

- **Shared host:** every student uses a unique `student` ID (`s01`, `s02`...). VM names are `sNN-vm01`, and in Lab 3.4 also `sNN-web`, `sNN-db` and `sNN-cache`.
- **Terraform only touches what is in its own state.** Other VMs on the host never appear in a plan. Still: run `plan` and read it before every `apply`.
- **Resources:** at most **3 small VMs** per student at a time and about **1.5 GB RAM** in total (`vm01` 1 GB + two VMs of 256 MB, thin disks of 8 GB + 1 GB + 1 GB). No OS is installed, so no VMware Tools and no IP address: the "IP addresses" in this session are **planned** values written into the VM notes, not network settings.
- **Cloud-init and `user-data`:** you render a `user-data.tftpl` template in Lab 3.3, but cannot deliver it to a VM without an OS. (Delivering it is an open item for Session 4.)
- **Host managed by vCenter, direct logins blocked (lockdown mode)?** Point `VSPHERE_SERVER` at the vCenter and set `datacenter` and `host` in `terraform.tfvars` (see `terraform.tfvars.example`).
- **Free ESXi only (nested, read-only API):** `plan` and the console parts work; every `apply` fails with a licence error. Follow the demo for those steps. Parts A of Labs 3.2, 3.3 and 3.4 work for everyone.
