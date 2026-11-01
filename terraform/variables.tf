variable "hcloud_token" {
  description = "Token API Hetzner Cloud; transmite prin TF_VAR_hcloud_token"
  type        = string
  sensitive   = true
}

variable "server_name" {
  description = "Numele serverului PulseBoard"
  type        = string
  default     = "pulsboard-lab"
}

variable "server_type" {
  description = "Tipul serverului Hetzner"
  type        = string
  default     = "cpx32"
}

variable "location" {
  description = "Locația Hetzner (de exemplu fsn1, nbg1, hel1)"
  type        = string
  default     = "fsn1"
}

variable "ssh_key_name" {
  description = "Numele unei chei SSH deja încărcate în proiectul Hetzner"
  type        = string
}

variable "allowed_ssh_cidrs" {
  description = "Rețelele cu acces SSH; nu folosi 0.0.0.0/0 decât temporar"
  type        = list(string)

  validation {
    condition     = length(var.allowed_ssh_cidrs) > 0
    error_message = "Trebuie specificată cel puțin o rețea pentru SSH."
  }
}

variable "allowed_web_cidrs" {
  description = "Rețelele cu acces la API pe portul 8000"
  type        = list(string)
  default     = ["0.0.0.0/0", "::/0"]
}
