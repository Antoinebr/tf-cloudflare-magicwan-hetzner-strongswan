variable "hcloud_token" {
  type      = string
  sensitive = true
}

variable "server_name" {
  type    = string
  default = "antoine-hetzner-1"
}

variable "network_name" {
  type    = string
  default = "homeleft-vpc"
}

variable "network_cidr" {
  type    = string
  default = "10.220.0.0/16"
}

variable "subnet_cidr" {
  type    = string
  default = "10.220.0.0/24"
}

# homeleft LXC network — east-west return route
variable "homeleft_network" {
  type    = string
  default = "10.210.0.0/24"
}
