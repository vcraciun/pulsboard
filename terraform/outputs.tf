locals {
  node_modules = {
    "devops-1"      = module.devops_1
    "devops-2"      = module.devops_2
    "devops-3"      = module.devops_3
    "devops-mentor" = module.devops_mentor
  }
}

output "nodes" {
  description = "Everything Ansible, Prometheus and the course docs need"
  value = {
    for name, m in local.node_modules : name => {
      id          = m.id
      role        = m.role
      public_ip   = m.ipv4_address
      wg_ip       = local.nodes[name].wg_ip
      firewall_id = m.firewall_id
    }
  }
}

output "ssh_config" {
  description = "Append to ~/.ssh/config"
  value = join("\n", [
    for name, m in local.node_modules : join("\n", [
      "Host ${name}",
      "  HostName ${m.ipv4_address}",
      "  User root",
      "  IdentityFile ~/.ssh/devops-course",
      "  IdentitiesOnly yes",
      ""
    ])
  ])
}

output "ansible_inventory" {
  description = "INI inventory grouped by role, addressed over the WireGuard overlay where possible"
  value = join("\n", concat(
    ["[k8s_control]"],
    [for n, m in local.node_modules : "${n} ansible_host=${m.ipv4_address} wg_ip=${local.nodes[n].wg_ip} ansible_user=${local.ssh_users[n]}" if m.role == "k8s-control"],
    ["", "[k8s_worker]"],
    [for n, m in local.node_modules : "${n} ansible_host=${m.ipv4_address} wg_ip=${local.nodes[n].wg_ip} ansible_user=${local.ssh_users[n]}" if m.role == "k8s-worker"],
    ["", "[tooling]"],
    # devops-mentor is an unprivileged user plus sudo; ANSIBLE_BECOME_PASS
    # supplies the password. Hence ansible_user is per-host, not a group var.
    [for n, m in local.node_modules : "${n} ansible_host=${m.ipv4_address} wg_ip=${local.nodes[n].wg_ip} ansible_user=${local.ssh_users[n]} ansible_become=true" if m.role == "tooling"],
    ["", "[k8s:children]", "k8s_control", "k8s_worker"],
    ["", "[all:vars]", "ansible_python_interpreter=/usr/bin/python3"]
  ))
}

output "wireguard_peers" {
  description = "Reference map of the overlay"
  value       = { for n, cfg in local.nodes : n => cfg.wg_ip }
}
