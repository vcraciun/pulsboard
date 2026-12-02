output "id" {
  description = "Hetzner server ID"
  value       = hcloud_server.this.id
}

output "name" {
  value = hcloud_server.this.name
}

output "role" {
  value = var.role
}

output "ipv4_address" {
  description = "Public IPv4"
  value       = hcloud_server.this.ipv4_address
}

output "ipv6_address" {
  value = hcloud_server.this.ipv6_address
}

output "server_type" {
  value = hcloud_server.this.server_type
}

output "location" {
  value = hcloud_server.this.location
}

output "firewall_id" {
  value = hcloud_firewall.node.id
}

output "ssh_key_fingerprint" {
  value = data.hcloud_ssh_key.course.fingerprint
}
