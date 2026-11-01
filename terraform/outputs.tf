output "server_name" {
  description = "Numele serverului creat"
  value       = hcloud_server.pulsboard.name
}

output "ipv4_address" {
  description = "Adresa IPv4 publică pentru inventory și healthcheck"
  value       = hcloud_server.pulsboard.ipv4_address
}

output "api_url" {
  description = "URL-ul direct al API-ului, fără TLS"
  value       = "http://${hcloud_server.pulsboard.ipv4_address}:8000"
}
