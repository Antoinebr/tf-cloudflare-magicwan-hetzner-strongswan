output "vm_public_ip" {
  description = "Public IP of the Hetzner VM — use as customer endpoint in the CF dashboard"
  value       = hcloud_server.vm.ipv4_address
}

output "vm_private_ip" {
  description = "Private IP of the VM in the Hetzner VPC"
  value       = cidrhost(var.subnet_cidr, 10)
}

output "ansible_command" {
  description = "Ansible command to run after terraform apply"
  value       = "ansible-playbook -i ansible/inventory.ini ansible/hetzner-magic-wan.yml"
}
