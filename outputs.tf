###############################################################################
# Primary outputs (id + arn)
###############################################################################

output "id" {
 description = "The ID of the VPC peering connection (pcx-...). The route target consumed by tf_mod_aws_vpc route inputs on both sides."
 value = aws_vpc_peering_connection.this.id
}

output "peering_connection_id" {
 description = "Alias of `id` — the VPC peering connection ID (pcx-...). Wire into aws_route.vpc_peering_connection_id on both sides to enable traffic."
 value = aws_vpc_peering_connection.this.id
}

output "arn" {
 description = <<EOT
The ARN of the peering connection (cross-resource reference type), composed from
the requester provider's partition / Region / account because the resource does
not export an ARN:
arn:<partition>:ec2:<region>:<account>:vpc-peering-connection/<id>. Consumed by
IAM/policy and tag-policy references.
EOT
 value = local.peering_arn
}

###############################################################################
# Connection state and endpoints
###############################################################################

output "accept_status" {
 description = "Status of the peering request (active, pending-acceptance, etc.). Use in wiring checks to confirm the peering is ACTIVE before relying on routes."
 value = aws_vpc_peering_connection.this.accept_status
}

output "requester_vpc_id" {
 description = "ID of the requester (local) VPC. Useful for route/CIDR design on the requester side."
 value = aws_vpc_peering_connection.this.vpc_id
}

output "accepter_vpc_id" {
 description = "ID of the accepter (peer) VPC. Useful for route/CIDR design on the accepter side."
 value = aws_vpc_peering_connection.this.peer_vpc_id
}

output "peer_owner_id" {
 description = "AWS account ID that owns the accepter VPC (the requester account when same-account)."
 value = aws_vpc_peering_connection.this.peer_owner_id
}

output "peer_region" {
 description = "Region of the accepter VPC (the requester Region when same-Region)."
 value = aws_vpc_peering_connection.this.peer_region
}

###############################################################################
# Accepter side (present only when the accepter object is supplied)
###############################################################################

output "accepter_connection_id" {
 description = "ID of the managed accepter side of the peering (pcx-..., equal to `id`) when an accepter is managed; null otherwise."
 value = try(aws_vpc_peering_connection_accepter.this["this"].id, null)
}

output "accepter_accept_status" {
 description = "Accept status as reported by the accepter side when managed; null otherwise."
 value = try(aws_vpc_peering_connection_accepter.this["this"].accept_status, null)
}

###############################################################################
# Tags
###############################################################################

output "tags_all" {
 description = "All tags on the peering connection, including those inherited from provider default_tags (resource tags win on key conflict)."
 value = aws_vpc_peering_connection.this.tags_all
}
