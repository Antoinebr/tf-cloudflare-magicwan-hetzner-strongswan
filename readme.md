# TF-hetzner-homeleft

Terraform + Ansible project to deploy a Hetzner VM configured as a StrongSwan IPsec gateway connected to Cloudflare Magic WAN.

The VM acts as a customer-side endpoint: it terminates the IPsec tunnel and routes east-west traffic between the Cloudflare Magic WAN fabric and the local `homeleft` network (LXC container at 10.210.0.0/24).

## Architecture

```
WARP clients (100.64.0.0/10)
        |
        | Cloudflare Magic WAN
        |
  Hetzner VM (cx23, nbg1)
  - Public IP  : <terraform output vm_public_ip>
  - Private IP : 10.220.0.10 (VPC 10.220.0.0/16)
  - VTI        : vti0 — 10.254.0.1/30
        |
        | VPC static route
        |
  homeleft LXC (10.210.0.0/24)
```

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5.0
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/) >= 2.14
- A [Hetzner Cloud](https://www.hetzner.com/cloud) account with an API token
- An existing SSH key uploaded to Hetzner (named `AntoineLinux-ed25519`)
- A Cloudflare account with Magic WAN enabled and a tunnel created in the dashboard

## Setup

### 1. Terraform variables

Copy the example file and fill in your Hetzner API token:

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
hcloud_token = "YOUR_HETZNER_API_TOKEN"
```

### 2. Ansible variables

Copy the example file and fill in your Cloudflare Magic WAN tunnel details:

```bash
cp ansible/group_vars/hetzner.yml.example ansible/group_vars/hetzner.yml
```

Edit `ansible/group_vars/hetzner.yml` with the values from your CF dashboard:

| Variable              | Description                                          |
|-----------------------|------------------------------------------------------|
| `cf_magic_wan_endpoint` | Cloudflare anycast endpoint IP                     |
| `cf_tunnel_fqdn`      | Tunnel FQDN (`<uuid>.<account-id>.ipsec.cloudflare.com`) |
| `ipsec_psk`           | Pre-Shared Key defined when creating the tunnel      |
| `cf_vti_ip_local`     | VM-side tunnel interface IP (e.g. `10.254.0.1`)      |
| `cf_vti_ip_remote`    | CF-side tunnel interface IP (e.g. `10.254.0.0`)      |
| `homeleft_network`    | Local network to route via Magic WAN                 |
| `warp_network`        | WARP client range for return routing                 |

### 3. Ansible inventory

Edit `ansible/inventory.ini` and update the VM public IP after `terraform apply`:

```ini
[hetzner]
hetzner ansible_host=<VM_PUBLIC_IP> ansible_user=root ansible_ssh_private_key_file=~/.ssh/your_key
```

## Usage

### Deploy the infrastructure

```bash
terraform init
terraform apply
```

Take note of the outputs:

```
vm_public_ip  = "<public IP>"   # use as customer endpoint in the CF Magic WAN dashboard
vm_private_ip = "10.220.0.10"
```

### Configure the VM

Update `ansible/inventory.ini` with the public IP, then run:

```bash
ansible-playbook -i ansible/inventory.ini ansible/hetzner-magic-wan.yml
```

## Notes

### WARP return route (100.64.0.0/10)

This route **cannot** be created as a static route in the Hetzner VPC — Hetzner rejects CGNAT ranges.
It is managed directly in `ipsec-vti.sh` on the VM via `ip route replace 100.64.0.0/10 dev vti0`.

### anti-replay disabled (`replay_window = 0`)

Cloudflare anycast sends health checks from multiple PoPs simultaneously.
ESP sequence numbers arrive out of order, causing StrongSwan to drop them as false positive anti-replay violations.
Setting `replay_window = 0` disables this check.

### VTI interface and routing table

A custom `viatunicmp` routing table (id 200) is used to force health check replies back through `vti0`,
preventing asymmetric routing when CF pings `10.254.0.1` from `10.254.0.0`.

## Files

```
.
├── main.tf                              # Hetzner resources (VPC, subnet, VM, static route)
├── variables.tf                         # Input variables
├── outputs.tf                           # Outputs (public IP, private IP, ansible command)
├── terraform.tfvars                     # Secrets — gitignored
├── terraform.tfvars.example             # Template for terraform.tfvars
└── ansible/
    ├── inventory.ini                    # Ansible inventory (Hetzner VM)
    ├── hetzner-magic-wan.yml            # Ansible playbook — StrongSwan + VTI setup
    └── group_vars/
        ├── hetzner.yml                  # Tunnel variables — gitignored
        └── hetzner.yml.example          # Template for hetzner.yml
```
