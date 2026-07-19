terraform {
 required_version = ">= 1.12.0"

 required_providers {
 aws = {
 source = "hashicorp/aws"
 version = ">= 6.0, < 7.0"

 # Two provider configurations are wired into this module:
 #
 # * aws — the REQUESTER side. Owns the aws_vpc_peering_connection
 # keystone and the requester-side connection options. Its
 # Region/account is where the peering connection (and its
 # ARN) live.
 #
 # * aws.peer — the ACCEPTER side. Owns aws_vpc_peering_connection_accepter
 # and the accepter-side connection options. For a
 # cross-account or cross-Region peering this is a provider
 # alias the caller configures for the peer account/Region
 # (typically via an assume_role into the peer account).
 #
 # Following the Region model this module declares NO `region` variable —
 # both Regions come from the two provider configurations the caller passes.
 # For a same-account, same-Region peering, point both slots at the same
 # provider: providers = { aws = aws, aws.peer = aws }
 configuration_aliases = [aws, aws.peer]
 }
 }
}

###############################################################################
# Provider wiring (read before use)
#
# This module never declares a `provider "aws" {}` block and never handles
# credentials. Credentials, default_tags, region and any assume_role all live in
# the CALLER's provider configurations, which are passed into the `aws` and
# `aws.peer` slots above.
#
# * Same-account, same-Region peering:
# module "peering" {
# source = "git::https://github.com/microsoftexpert/tf_mod_aws_vpc_peering?ref=v1.0.0"
# providers = { aws = aws, aws.peer = aws } # both sides, one provider
# vpc_id = module.vpc_a.id
# peer_vpc_id = module.vpc_b.id
# auto_accept = true
# }
#
# * Cross-account / cross-Region peering — configure a second provider alias in
# the ROOT module pointed at the peer account/Region and pass it as aws.peer:
# provider "aws" { region = "eu-west-2" } # requester
# provider "aws" {
# alias = "peer"
# region = "us-east-1"
# assume_role { role_arn = "arn:aws:iam::<peer-acct>:role/peering" }
# }
# module "peering" {
# source = "git::https://github.com/microsoftexpert/tf_mod_aws_vpc_peering?ref=v1.0.0"
# providers = { aws = aws, aws.peer = aws.peer }
# vpc_id = module.vpc_local.id
# peer_vpc_id = "vpc-0peeraccepter"
# peer_owner_id = "<peer-acct>"
# peer_region = "us-east-1"
# auto_accept = false # cross-* cannot auto-accept inline
# accepter = { auto_accept = true }
# }
###############################################################################
