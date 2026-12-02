variable "hcloud_token_devops_1" {
  description = "Hetzner API token for the DevOps-1 project (env: DEVOPS_HCLOUD_1)"
  type        = string
  sensitive   = true
}

variable "hcloud_token_devops_2" {
  description = "Hetzner API token for the DevOps-2 project (env: DEVOPS_HCLOUD_2)"
  type        = string
  sensitive   = true
}

variable "hcloud_token_devops_3" {
  description = "Hetzner API token for the DevOps-3 project (env: DEVOPS_HCLOUD_3)"
  type        = string
  sensitive   = true
}

variable "hcloud_token_mentor" {
  description = "Hetzner API token for the DevOps-mentor project (env: DEVOPS_HCLOUD_mentor)"
  type        = string
  sensitive   = true
}

variable "ssh_key_name" {
  description = "Name of the SSH key that exists in every project"
  type        = string
  default     = "devops-course"
}

variable "ssh_sources" {
  description = <<-EOT
    CIDRs allowed to reach port 22.

    The default is deliberately permissive because the lab is accessed from
    changing locations and a wrong value here locks everyone out of every
    node at once. Narrow it to your own address as soon as you know it:
    ssh_sources = ["203.0.113.7/32"]
  EOT
  type        = list(string)
  default     = ["0.0.0.0/0", "::/0"]
}

variable "wireguard_port" {
  description = "UDP port for the WireGuard overlay"
  type        = number
  default     = 51820
}

variable "expose_nodeport_range" {
  description = "Open 30000-32767/tcp to ssh_sources, for the Kubernetes Ingress lab"
  type        = bool
  default     = true
}

variable "admin_user" {
  description = "Default SSH user for the cluster nodes; devops-mentor overrides it in locals.tf"
  type        = string
  default     = "root"
}

variable "environment" {
  description = "Environment label applied to every managed resource"
  type        = string
  default     = "lab"
}
