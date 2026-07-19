###############################################################################
# Local derivations
#
# The Name tag is folded into the tag map so a peering connection shows a
# friendly name in the console (it has no native name attribute). An explicit
# `Name` key in var.tags wins, so var.tags is merged last.
#
# The peering connection resource does NOT export an `arn` attribute, so the ARN
# is composed from the requester provider's partition / Region / account (the ARN
# belongs to the requester side, which is where this module's default `aws`
# provider points).
###############################################################################

data "aws_partition" "this" {}
data "aws_region" "this" {}
data "aws_caller_identity" "this" {}

locals {
 tags = merge(var.name != null ? { Name = var.name }: {},
 var.tags,)

 peering_arn = "arn:${data.aws_partition.this.partition}:ec2:${data.aws_region.this.region}:${data.aws_caller_identity.this.account_id}:vpc-peering-connection/${aws_vpc_peering_connection.this.id}"
}

###############################################################################
# VPC peering connection (keystone — requester side)
#
# vpc_id, peer_vpc_id, peer_owner_id and peer_region are all FORCE-NEW. auto_accept
# only succeeds for a same-account, same-Region peering (guarded by variable
# validation); cross-account/Region acceptance is handled by the accepter resource
# on the aws.peer provider. Connection options are deliberately NOT set inline
# here — they are owned by the standalone options resources below so they work
# correctly in cross-account/Region scenarios.
###############################################################################

resource "aws_vpc_peering_connection" "this" {
 vpc_id = var.vpc_id
 peer_vpc_id = var.peer_vpc_id
 peer_owner_id = var.peer_owner_id
 peer_region = var.peer_region
 auto_accept = var.auto_accept

 tags = local.tags

 dynamic "timeouts" {
 for_each = (var.timeouts.create != null || var.timeouts.update != null || var.timeouts.delete != null) ? [var.timeouts]: []
 content {
 create = timeouts.value.create
 update = timeouts.value.update
 delete = timeouts.value.delete
 }
 }
}

###############################################################################
# Accepter side (aws.peer provider)
#
# Guarded via for_each (no count): the "this" key materializes only when the
# caller supplies an `accepter` object — i.e. for cross-account or cross-Region
# peerings where inline auto_accept is unavailable. The peer-side provider adopts
# and accepts the request. The accepter resource has no delete timeout.
###############################################################################

resource "aws_vpc_peering_connection_accepter" "this" {
 provider = aws.peer
 for_each = var.accepter != null ? { this = var.accepter }: {}

 vpc_peering_connection_id = aws_vpc_peering_connection.this.id
 auto_accept = each.value.auto_accept

 tags = merge(local.tags, each.value.tags)

 dynamic "timeouts" {
 for_each = (var.timeouts.create != null || var.timeouts.update != null) ? [var.timeouts]: []
 content {
 create = timeouts.value.create
 update = timeouts.value.update
 }
 }
}

###############################################################################
# Connection options — requester side (aws provider)
#
# Guarded via for_each. Modifying options requires the peering to be ACTIVE, so
# this depends on the accepter (when present) having accepted the request.
###############################################################################

resource "aws_vpc_peering_connection_options" "requester" {
 for_each = var.requester_options != null ? { this = var.requester_options }: {}

 vpc_peering_connection_id = aws_vpc_peering_connection.this.id

 requester {
 allow_remote_vpc_dns_resolution = each.value.allow_remote_vpc_dns_resolution
 }

 depends_on = [aws_vpc_peering_connection_accepter.this]
}

###############################################################################
# Connection options — accepter side (aws.peer provider)
#
# Guarded via for_each and run on the peer provider so the accepter side's options
# are modified through the account/Region that owns the accepter VPC.
###############################################################################

resource "aws_vpc_peering_connection_options" "accepter" {
 provider = aws.peer
 for_each = var.accepter_options != null ? { this = var.accepter_options }: {}

 vpc_peering_connection_id = aws_vpc_peering_connection.this.id

 accepter {
 allow_remote_vpc_dns_resolution = each.value.allow_remote_vpc_dns_resolution
 }

 depends_on = [aws_vpc_peering_connection_accepter.this]
}
