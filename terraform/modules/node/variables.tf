variable "name" {
  description = "Server name, also the OS hostname and the Kubernetes node name (must be lowercase RFC-1123)"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", var.name))
    error_message = "name must be lowercase RFC-1123; it becomes the Kubernetes node name, which cannot contain uppercase."
  }
}

variable "role" {
  description = "k8s-control, k8s-worker or tooling"
  type        = string

  validation {
    condition     = contains(["k8s-control", "k8s-worker", "tooling"], var.role)
    error_message = "role must be one of: k8s-control, k8s-worker, tooling."
  }
}

variable "server_type" {
  description = "Hetzner server plan"
  type        = string
  default     = "cpx32"
}

variable "image" {
  description = "Base image. Ignored for adopted servers, but required by the resource schema."
  type        = string
  default     = "ubuntu-24.04"
}

variable "location" {
  description = "Hetzner location"
  type        = string
  default     = "hel1"
}

variable "ssh_key_name" {
  description = "Existing SSH key name in this project"
  type        = string
}

variable "ssh_sources" {
  description = "CIDRs allowed to reach SSH, ICMP and the NodePort range"
  type        = list(string)
}

variable "peer_ips" {
  description = "Public /32s of every node in the estate, for the WireGuard rule"
  type        = list(string)
}

variable "wireguard_port" {
  description = "WireGuard UDP port"
  type        = number
  default     = 51820
}

variable "expose_nodeport_range" {
  description = "Open 30000-32767/tcp to ssh_sources"
  type        = bool
  default     = false
}

variable "extra_tcp_ports" {
  description = "Additional inbound TCP ports or ranges, e.g. [\"8929\", \"2224\"]"
  type        = list(string)
  default     = []
}

variable "labels" {
  description = "Labels applied to the server and firewall"
  type        = map(string)
  default     = {}
}
