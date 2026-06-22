terraform {
  required_version = ">= 1.5.0"
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = ">= 1.48.0"
    }
  }
}

provider "hcloud" {
  token = var.hcloud_token
}

# Debian 12
data "hcloud_image" "debian12" {
  name = "debian-12"
}

# Existing SSH key in Hetzner
data "hcloud_ssh_key" "antoine_linux" {
  name = "AntoineLinux-ed25519"
}

# VPC / Network 10.220.0.0/16
resource "hcloud_network" "vpc" {
  name     = var.network_name
  ip_range = var.network_cidr
}

# Subnet 10.220.0.0/24 in eu-central (nbg1)
resource "hcloud_network_subnet" "subnet" {
  type         = "cloud"
  network_id   = hcloud_network.vpc.id
  network_zone = "eu-central"
  ip_range     = var.subnet_cidr
}

# Single VM — StrongSwan + Magic WAN
resource "hcloud_server" "vm" {
  name        = var.server_name
  server_type = "cx23"
  location    = "nbg1"
  image       = data.hcloud_image.debian12.id

  public_net {
    ipv4_enabled = true
    ipv6_enabled = false
  }

  ssh_keys = [data.hcloud_ssh_key.antoine_linux.id]

  # Stable private IP: 10.220.0.10
  network {
    network_id = hcloud_network.vpc.id
    ip         = cidrhost(var.subnet_cidr, 10)
  }

  depends_on = [hcloud_network_subnet.subnet]
}

# Static route in the Hetzner VPC:
# traffic to the homeleft network goes through the VM (10.220.0.10)
resource "hcloud_network_route" "to_homeleft" {
  network_id  = hcloud_network.vpc.id
  destination = var.homeleft_network
  gateway     = cidrhost(var.subnet_cidr, 10)
}

# Note: the WARP return route (100.64.0.0/10) cannot be created in the Hetzner VPC
# (Hetzner rejects CGNAT ranges). It is managed directly in the ipsec-vti.sh script
# on the VM via "ip route replace 100.64.0.0/10 dev vti0".
