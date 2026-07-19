###############################################################################
# Identity
###############################################################################

variable "name" {
 description = <<EOT
Friendly name for the peering connection, applied as the `Name` tag on the
connection (and on the accepter side when managed). A VPC peering connection has
no native name attribute — the console "Name" column is purely the `Name` tag —
so this is the human-facing identity. Leave null to skip the Name tag entirely.
An explicit `Name` key inside `tags` takes precedence over this value.
EOT
 type = string
 default = null
}

###############################################################################
# Required arguments — the two VPCs being peered (both FORCE-NEW)
###############################################################################

variable "vpc_id" {
 description = <<EOT
ID of the REQUESTER VPC — the local VPC that initiates the peering, created in the
`aws` (requester) provider's account/Region. REQUIRED. FORCE-NEW — changing it
destroys and recreates the peering connection (and invalidates any routes that
reference the old connection id). Wire from tf_mod_aws_vpc (id output).
EOT
 type = string

 validation {
 condition = can(regex("^vpc-[0-9a-f]{8,}$", var.vpc_id))
 error_message = "vpc_id must be a VPC id of the form vpc-xxxxxxxx (8+ hex chars)."
 }
}

variable "peer_vpc_id" {
 description = <<EOT
ID of the ACCEPTER (peer) VPC with which the connection is established. REQUIRED.
FORCE-NEW — changing it recreates the connection. For a cross-account or
cross-Region peering this is the VPC id in the peer account/Region (referenced by
id, never created here). Wire from a peer tf_mod_aws_vpc (id output).
EOT
 type = string

 validation {
 condition = can(regex("^vpc-[0-9a-f]{8,}$", var.peer_vpc_id))
 error_message = "peer_vpc_id must be a VPC id of the form vpc-xxxxxxxx (8+ hex chars)."
 }
}

###############################################################################
# Cross-account / cross-Region targeting (both FORCE-NEW, both optional)
###############################################################################

variable "peer_owner_id" {
 description = <<EOT
AWS account ID that owns the accepter (peer) VPC. FORCE-NEW. Null (default) means
the peer VPC is in the SAME account as the requester provider. Set this to the
12-digit peer account ID for a CROSS-ACCOUNT peering — in which case the request
cannot be auto-accepted inline; supply `accepter` (with a peer-side aws.peer
provider) or accept out-of-band.
EOT
 type = string
 default = null

 validation {
 condition = var.peer_owner_id == null || can(regex("^[0-9]{12}$", var.peer_owner_id))
 error_message = "peer_owner_id must be a 12-digit AWS account ID, or null for a same-account peering."
 }
}

variable "peer_region" {
 description = <<EOT
Region of the accepter (peer) VPC for a CROSS-REGION peering. FORCE-NEW. Null
(default) means the peer VPC is in the SAME Region as the requester provider.
This is a PEERING ATTRIBUTE, not a provider `region` setting — the module's
Region still comes from the provider. When set, the connection cannot be
auto-accepted inline (auto_accept must be false) and you MUST supply `accepter`
running on an aws.peer provider configured for this Region.
EOT
 type = string
 default = null

 validation {
 condition = var.peer_region == null || can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.peer_region))
 error_message = "peer_region must be an AWS Region code (e.g. us-east-1, eu-west-2), or null for a same-Region peering."
 }
}

###############################################################################
# Acceptance
###############################################################################

variable "auto_accept" {
 description = <<EOT
Whether the requester accepts the peering inline. Defaults to true so the common
case — a same-account, same-Region peering — comes up ACTIVE in a single apply.
auto_accept ONLY works when both VPCs are in the same account AND same Region; AWS
rejects it otherwise. For any cross-account or cross-Region peering set this to
false and manage acceptance with the `accepter` object (peer-side provider) so
acceptance is explicit and auditable rather than silently implied.
EOT
 type = bool
 default = true

 validation {
 # Cross-Region or accepter-managed peerings must not auto-accept inline.
 condition = var.auto_accept == false || (var.peer_region == null && var.accepter == null)
 error_message = "auto_accept must be false for cross-Region peerings or when an `accepter` object is supplied (inline auto-accept is same-account, same-Region only)."
 }
}

variable "accepter" {
 description = <<EOT
Accepter side of the peering, rendered as one aws_vpc_peering_connection_accepter
on the `aws.peer` provider. Set this for CROSS-ACCOUNT or CROSS-REGION peerings,
where inline auto_accept is not available — the peer-side provider "adopts" and
accepts the request. Leave null (default) for a same-account, same-Region peering
that relies on `auto_accept`.

 - auto_accept: whether the accepter accepts the request. Defaults to true
 (the point of managing the accepter is to accept it). Set false
 only to adopt the accepter side into management without
 accepting yet.
 - tags: extra tags merged over the module tags for the accepter
 resource (resource-level/per-item tags win on key conflict).
EOT
 type = object({
 auto_accept = optional(bool, true)
 tags = optional(map(string), {})
 })
 default = null

 validation {
 # Cross-Region peerings require an accepter to reach ACTIVE.
 condition = var.peer_region == null || var.accepter != null
 error_message = "A cross-Region peering (peer_region set) requires an `accepter` object running on the aws.peer provider to accept the request."
 }
}

###############################################################################
# DNS resolution options (secure default: OFF on both sides)
#
# Connection options are managed via the standalone
# aws_vpc_peering_connection_options resource (one per side) rather than inline on
# the connection, which is the only correct pattern for cross-account/Region
# peerings — each side's options are modified through its own provider.
###############################################################################

variable "requester_options" {
 description = <<EOT
Connection options for the REQUESTER side, rendered as one
aws_vpc_peering_connection_options on the `aws` provider. Leave null (default) to
manage no requester-side options (AWS default: remote DNS resolution OFF).

 - allow_remote_vpc_dns_resolution: allow the requester VPC to resolve the peer
 VPC's public DNS hostnames to PRIVATE IPs across the peering. Defaults to
 false (secure baseline — opt in only when private cross-VPC name
 resolution is genuinely required). Both peered VPCs must have DNS
 hostnames + DNS support enabled for this to take effect.
EOT
 type = object({
 allow_remote_vpc_dns_resolution = optional(bool, false)
 })
 default = null
}

variable "accepter_options" {
 description = <<EOT
Connection options for the ACCEPTER side, rendered as one
aws_vpc_peering_connection_options on the `aws.peer` provider. Leave null
(default) to manage no accepter-side options (AWS default: remote DNS resolution
OFF). DNS resolution is two-sided — to resolve across the peering in both
directions, enable it here AND in requester_options.

 - allow_remote_vpc_dns_resolution: allow the accepter VPC to resolve the
 requester VPC's public DNS hostnames to PRIVATE IPs across the peering.
 Defaults to false (secure baseline).
EOT
 type = object({
 allow_remote_vpc_dns_resolution = optional(bool, false)
 })
 default = null
}

###############################################################################
# Universal tail
###############################################################################

variable "tags" {
 description = <<EOT
A map of tags to assign to all taggable resources created by this module (the
peering connection and, when managed, the accepter). These merge with
provider-level default_tags; resource tags win on key conflict. The computed
tags_all output reflects the merged set. The connection options resources are not
taggable.
EOT
 type = map(string)
 default = {}
}

variable "timeouts" {
 description = <<EOT
Optional Terraform operation timeouts. `create`/`update`/`delete` apply to the
peering connection; `create`/`update` also apply to the accepter (the accepter has
no delete timeout). Useful when a cross-account/Region request takes time to reach
ACTIVE. Example: { create = "5m" }.
EOT
 type = object({
 create = optional(string)
 update = optional(string)
 delete = optional(string)
 })
 default = {}
}
