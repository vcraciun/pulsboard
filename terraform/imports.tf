# ---------------------------------------------------------------------------
# Adopting servers that already exist.
#
# These four machines were created by hand in the Hetzner console before
# Terraform entered the picture. Rather than destroy and recreate them --
# which would wipe participant home directories and the running PulsBoard
# stack -- we adopt them with import blocks (Terraform 1.5+).
#
# Import blocks are declarative and reviewable: the intent lives in Git and
# shows up in `terraform plan`, unlike the old `terraform import` command
# which mutated state as an invisible side effect.
#
# After the first successful apply these blocks are inert and may be removed.
# Leaving them in place is harmless and documents where the state came from.
#
# Verify a plan after `init` and before `apply`:
#   terraform plan   ->  "4 to import, 4 to add, 4 to change, 0 to destroy"
#
# The 4 "to add" are the firewalls (genuinely new).
# The 4 "to change" are the firewall attachments on the adopted servers.
# **0 to destroy is the number that matters.** If you see any destroy,
# stop and find out which create-only attribute is forcing replacement.
#
# Note: there is deliberately NO `provider` argument below. Terraform rejects
# it for import blocks that target a resource inside a module:
#
#   Error: Invalid import provider argument
#   The provider argument can only be specified in import blocks that will
#   generate configuration.
#
# The provider is already determined by the `providers` mapping on each
# module block in main.tf, which is the single place it belongs.
# ---------------------------------------------------------------------------

import {
  to = module.devops_1.hcloud_server.this
  id = "174000096"
}

import {
  to = module.devops_2.hcloud_server.this
  id = "174001194"
}

import {
  to = module.devops_3.hcloud_server.this
  id = "174001952"
}

import {
  to = module.devops_mentor.hcloud_server.this
  id = "174001601"
}
