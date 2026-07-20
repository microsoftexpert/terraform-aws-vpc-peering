# 🟧 AWS **VPC Peering** Terraform Module

> **Provisions a complete VPC peering relationship — the requester connection, the optional accepter side, and per-side DNS-resolution options — across same-account, cross-account, and cross-Region boundaries from a single module call.** Built for the AWS provider **v6.x**.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC)](https://www.terraform.io)
[![aws](https://img.shields.io/badge/aws-6.x-FF9900)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![type](https://img.shields.io/badge/type-composite-8957E5)](#)
[![resources](https://img.shields.io/badge/resources-4-2E7D32)](#)

---

## 🧩 Overview

- 🔗 **One peering relationship, fully described.** Creates `aws_vpc_peering_connection` (the keystone, requester side) plus everything that completes the relationship: the optional `aws_vpc_peering_connection_accepter` and the per-side `aws_vpc_peering_connection_options`.
- 🪪 **Two-provider by design.** The module declares `configuration_aliases = [aws, aws.peer]`. The `aws` slot owns the requester side; `aws.peer` owns the accepter side. For a same-account, same-Region peering you point **both** at the same provider; for cross-account / cross-Region you pass a second alias the caller configured (typically an `assume_role` into the peer account).
- 🌍 **Same-account, cross-account, and cross-Region.** `peer_owner_id` targets a peer account, `peer_region` targets a peer Region — both **peering attributes**, not a provider `region` variable. The module declares no `region` input.
- ✅ **Auto-accept where it is legal.** `auto_accept = true` (the default) brings a same-account, same-Region peering up **ACTIVE** in one apply. Variable validation **forbids** inline auto-accept for cross-account / cross-Region peerings — those require the explicit, auditable `accepter` object on `aws.peer`.
- 🔒 **DNS resolution OFF by default.** Cross-VPC private DNS resolution is a deliberate, two-sided opt-in via `requester_options` / `accepter_options` — never silently enabled.
- 🛣️ **Routes live elsewhere — on purpose.** This module owns the peering only. Route-table entries pointing the peer CIDR at `peering_connection_id` are added by `terraform-aws-vpc` on **both** sides, keeping route management in one place and this module's blast radius to the peering itself.
- 🏷️ **Tags on the taggable resources.** `var.tags` flows to the connection and the accepter and merges with provider `default_tags`; the merged set is surfaced as `tags_all`. (The options resources are not taggable.)

> 💡 **Why it matters:** A peering relationship is genuinely **two-sided** — a requester and an accepter that may live in different accounts or Regions. Modeling both sides (plus their DNS options) in one composite means a complete, auditable relationship is described in a single call, instead of being scattered across two root modules where one half can silently drift.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

`terraform-aws-vpc-peering` sits in the **networking** layer. It consumes `vpc_id` from a requester `terraform-aws-vpc` and `peer_vpc_id` from a peer `terraform-aws-vpc` (which may be in another account or Region), and emits the `peering_connection_id` that the same VPC modules consume as a **route target** on both sides.

```mermaid
flowchart LR
 vpcA["terraform-aws-vpc<br/>(requester)<br/>vpc_id"]
 vpcB["terraform-aws-vpc<br/>(accepter / peer)<br/>peer_vpc_id"]
 peer["terraform-aws-vpc-peering<br/>(connection + accepter + options)"]
 routeA["terraform-aws-vpc<br/>route → peer CIDR"]
 routeB["terraform-aws-vpc<br/>route → peer CIDR"]

 vpcA -->|"vpc_id"| peer
 vpcB -->|"peer_vpc_id"| peer
 peer -->|"peering_connection_id"| routeA
 peer -->|"peering_connection_id"| routeB

 style peer fill:#FF9900,color:#fff,stroke:#cc7a00,stroke-width:2px
```

---

## 🧬 What this module builds

```mermaid
flowchart TD
 subgraph mod["terraform-aws-vpc-peering"]
 direction TB
 conn["aws_vpc_peering_connection.this<br/>(keystone — requester side)<br/>provider = aws"]
 acc["aws_vpc_peering_connection_accepter.this<br/>for_each = accepter ? 1: 0<br/>provider = aws.peer"]
 ropt["aws_vpc_peering_connection_options.requester<br/>for_each = requester_options ? 1: 0<br/>provider = aws"]
 aopt["aws_vpc_peering_connection_options.accepter<br/>for_each = accepter_options ? 1: 0<br/>provider = aws.peer"]
 end

 conn --> acc
 acc -.->|"must be ACTIVE first"| ropt
 acc -.->|"must be ACTIVE first"| aopt

 style conn fill:#FF9900,color:#fff,stroke:#cc7a00,stroke-width:2px
```

| Resource | Provider | Count | Created when |
|---|---|---|---|
| `aws_vpc_peering_connection.this` | `aws` | 1 | always (keystone) |
| `aws_vpc_peering_connection_accepter.this` | `aws.peer` | 0..1 | `accepter` object supplied (cross-account / cross-Region) |
| `aws_vpc_peering_connection_options.requester` | `aws` | 0..1 | `requester_options` supplied |
| `aws_vpc_peering_connection_options.accepter` | `aws.peer` | 0..1 | `accepter_options` supplied |

> ℹ️ Connection options are managed via the **standalone** `aws_vpc_peering_connection_options` resource (one per side), never inline on the connection — that is the only pattern that works for cross-account / cross-Region peerings, where each side's options must be modified through its own provider.

---

## ✅ Provider / Versions

| Requirement | Version |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/aws` | `>= 6.0, < 7.0` |

The module declares only a `required_providers` block (`providers.tf`) with `configuration_aliases = [aws, aws.peer]` and inherits the configured providers. There is **no `provider {}` block** and **no credential variable** — credentials, `region`, `default_tags`, and any `assume_role` all resolve through the standard AWS chain in the **caller's** provider configurations (env vars → SSO/shared credentials → `assume_role` → instance profile / IRSA → OIDC web identity).

> ⚠️ **You must wire both provider slots.** Same-account, same-Region: `providers = { aws = aws, aws.peer = aws }`. Cross-account / cross-Region: `providers = { aws = aws, aws.peer = aws.peer }` where `aws.peer` is an alias configured for the peer account/Region.

---

## 🔑 Required IAM Permissions

Least-privilege actions, split by **which side's principal** holds them. For a same-account peering both columns are the same identity; for cross-account the accepter actions belong to the principal the `aws.peer` provider assumes **in the peer account**.

### Requester side (the `aws` provider's identity)

| Action | Required for | Notes |
|---|---|---|
| `ec2:CreateVpcPeeringConnection` | Create the connection | On the requester VPC |
| `ec2:DeleteVpcPeeringConnection` | Destroy the connection | Either side can delete |
| `ec2:DescribeVpcPeeringConnections` | Plan / state refresh | Read-only |
| `ec2:AcceptVpcPeeringConnection` | Inline `auto_accept` (same-account, same-Region) | Not usable cross-account/Region |
| `ec2:ModifyVpcPeeringConnectionOptions` | Requester-side DNS resolution | Only when `requester_options` is set |
| `ec2:CreateTags`, `ec2:DeleteTags` | Tagging the connection | Scope to `ec2:CreateAction = CreateVpcPeeringConnection` |

### Accepter side (the `aws.peer` provider's identity, in the peer account)

| Action | Required for | Notes |
|---|---|---|
| `ec2:AcceptVpcPeeringConnection` | Accept the request via `accepter` | The core cross-account/Region permission |
| `ec2:RejectVpcPeeringConnection` | Reject a pending request | Optional, for declining |
| `ec2:DescribeVpcPeeringConnections` | Plan / state refresh | Read-only |
| `ec2:ModifyVpcPeeringConnectionOptions` | Accepter-side DNS resolution | Only when `accepter_options` is set |
| `ec2:CreateTags`, `ec2:DeleteTags` | Tagging the accepter | On the accepter side |

> ⚠️ **No `iam:PassRole`, no service-linked role.** VPC peering requires neither. Cross-account acceptance is authorized purely by the accepter principal holding `ec2:AcceptVpcPeeringConnection` — typically reached through an `assume_role` in the `aws.peer` provider alias the caller configures.

---

## 📋 AWS Prerequisites

- **No service-linked role** is required for VPC peering.
- **No account opt-in** is required.
- **Both VPCs must exist** and have **non-overlapping CIDR blocks.** Overlapping CIDRs make the peering created but **unroutable** — AWS will not let you add the conflicting routes. Wire `vpc_id` (requester) and `peer_vpc_id` (accepter) from the respective `terraform-aws-vpc` modules.
- **Cross-account:** the accepter account must accept the request. Supply the `accepter` object on an `aws.peer` provider that `assume_role`s into the peer account (auto-accept), or accept out-of-band. Inline `auto_accept` is **rejected** by AWS across accounts.
- **Cross-Region:** auto-accept is **not** available. The accepter side must run on a provider alias configured for the **peer Region**; set `peer_region` and supply `accepter`. Cross-Region peerings also have limitations — jumbo frames are not supported and a few EC2 features (e.g. some instance-metadata behaviors) differ from same-Region peerings.
- **DNS resolution** across the peering requires the option enabled on **both** sides (`requester_options` *and* `accepter_options`), and both VPCs must have **DNS hostnames + DNS support** enabled on the VPC itself.
- **Routes are not created here.** Without `aws_route` entries on both sides (added via `terraform-aws-vpc`) the peering passes **no traffic**, even when `ACTIVE`.
- **Quotas** (per [Amazon VPC quotas → Peering connections](https://docs.aws.amazon.com/vpc/latest/userguide/amazon-vpc-limits.html#vpc-limits-peering)):
 - **50 active** VPC peering connections per VPC by default (adjustable up to **125** via Service Quotas).
 - **25 outstanding** peering connection requests at a time.
 - A pending request **expires after ~1 week** if never accepted.
 - You cannot create a peering between VPCs with **matching or overlapping** IPv4 CIDR blocks.

---

## 📁 Module Structure

```
terraform-aws-vpc-peering/
├── providers.tf # required_providers (aws >= 6.0, < 7.0); configuration_aliases [aws, aws.peer]; no provider block
├── variables.tf # name → vpc_id → peer_vpc_id → peer_owner_id → peer_region → auto_accept → accepter → *_options → tags → timeouts
├── main.tf # connection.this (aws) + accepter.this (aws.peer) + options.requester (aws) + options.accepter (aws.peer)
├── outputs.tf # id + peering_connection_id + arn + accept_status + vpc ids + accepter outputs + tags_all
├── README.md # this file
└── SCOPE.md # in/out-of-scope, IAM permissions, prerequisites, gotchas
```

---

## ⚙️ Quick Start

Smallest working call — a same-account, same-Region peering between two VPCs, accepted in one apply:

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws } # both sides, one provider

  name        = "casey-app-to-data"
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_data.vpc_id
  auto_accept = true

  tags = {
    Environment = "prod"
    DataClass   = "internal"
  }
}

# Then add routes on BOTH sides via terraform-aws-vpc, targeting:
# module.peering.peering_connection_id
```

---

## 🔌 Cross-Module Contract

### Consumes

| Input | Type | Source module |
|---|---|---|
| `vpc_id` | `string` (requester VPC id) | `terraform-aws-vpc` |
| `peer_vpc_id` | `string` (accepter VPC id) | `terraform-aws-vpc` (peer) |
| `peer_owner_id` | `string` (12-digit account id, cross-account) | peer account |
| `peer_region` | `string` (Region code, cross-Region) | peer VPC's Region |

> `peer_owner_id` and `peer_region` are **peering attributes**, not a provider `region` variable — the module's own Region still comes from the `aws` provider.

### Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Peering connection id (`pcx-…`) | `terraform-aws-vpc` route inputs (route target) |
| `peering_connection_id` | Alias of `id` — wire into `aws_route.vpc_peering_connection_id` on **both** sides | `terraform-aws-vpc` route inputs |
| `arn` | Connection ARN `arn:<partition>:ec2:<region>:<account>:vpc-peering-connection/<id>` (composed; the resource exports none) | IAM / SCP / tag-policy references |
| `accept_status` | Status (`active`, `pending-acceptance`, …) | wiring checks before relying on routes |
| `requester_vpc_id` / `accepter_vpc_id` | Both VPC ids | route / CIDR design |
| `peer_owner_id` / `peer_region` | Accepter account / Region | audit / inventory |
| `accepter_connection_id` / `accepter_accept_status` | Managed accepter side (null when not managed) | cross-account wiring checks |
| `tags_all` | All tags incl. provider `default_tags` (resource tags win) | governance / audit |

---

## 📚 Example Library

<details>
<summary><strong>1 · Minimal — same-account, same-Region, auto-accepted</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws }

  name        = "casey-app-to-data"
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_data.vpc_id
  # auto_accept = true is the default → comes up ACTIVE in one apply
}
```
</details>

<details>
<summary><strong>2 · Tags (merge with provider <code>default_tags</code>)</strong></summary>

```hcl
# Caller's provider block owns default_tags; the module never sets it.
provider "aws" {
  default_tags { tags = { Owner = "platform", ManagedBy = "terraform" } }
}

module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws }

  name        = "casey-shared-services" # applied as the Name tag; wins over any Name key in var.tags
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_shared.vpc_id

  tags = {
    Environment = "prod" # resource tag — wins over default_tags on key conflict
    DataClass   = "internal"
  }
}

# module.peering.tags_all == { Owner, ManagedBy, Environment, DataClass, Name = "casey-shared-services" }
```
</details>

<details>
<summary><strong>3 · Requester-side DNS resolution (one direction)</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws }

  name        = "casey-app-to-data"
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_data.vpc_id

  # Let the requester VPC resolve the peer's public hostnames to PRIVATE IPs.
  requester_options = { allow_remote_vpc_dns_resolution = true }
  # Both VPCs need DNS hostnames + DNS support enabled for this to take effect.
}
```
</details>

<details>
<summary><strong>4 · Two-sided DNS resolution (both directions)</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws }

  name        = "casey-app-to-data"
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_data.vpc_id

  # DNS resolution is TWO-SIDED — enable it on each side to resolve both ways.
  requester_options = { allow_remote_vpc_dns_resolution = true }
  accepter_options  = { allow_remote_vpc_dns_resolution = true }
}
```
</details>

<details>
<summary><strong>5 · Cross-account peering (second provider alias + accepter)</strong></summary>

```hcl
# Requester provider — this account.
provider "aws" { region = "us-east-1" }

# Accepter provider — assume a role in the PEER account.
provider "aws" {
  alias  = "peer"
  region = "us-east-1"
  assume_role { role_arn = "arn:aws:iam::222233334444:role/peering-accepter" }
}

module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws.peer }

  name          = "casey-prod-to-partner"
  vpc_id        = module.vpc_local.vpc_id
  peer_vpc_id   = "vpc-0peeraccepter1234"
  peer_owner_id = "222233334444"
  auto_accept   = false                  # cross-account cannot auto-accept inline
  accepter      = { auto_accept = true } # accepted explicitly on the peer provider
}
```
</details>

<details>
<summary><strong>6 · Cross-Region peering (peer_region + accepter)</strong></summary>

```hcl
provider "aws" { region = "eu-west-2" } # requester

provider "aws" {
  alias  = "peer"
  region = "us-east-1" # accepter Region
}

module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws.peer }

  name        = "casey-lon-to-use1"
  vpc_id      = module.vpc_lon.vpc_id
  peer_vpc_id = module.vpc_use1.vpc_id
  peer_region = "us-east-1"            # peering attribute, NOT a region variable
  auto_accept = false                  # cross-Region cannot auto-accept inline
  accepter    = { auto_accept = true } # REQUIRED for cross-Region to reach ACTIVE
}
```
</details>

<details>
<summary><strong>7 · Cross-account + cross-Region (the full case)</strong></summary>

```hcl
provider "aws" { region = "us-west-2" } # requester, this account

provider "aws" {
  alias  = "peer"
  region = "eu-central-1" # peer Region
  assume_role { role_arn = "arn:aws:iam::555566667777:role/peering-accepter" }
}

module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws.peer }

  name          = "casey-usw2-to-euc1-partner"
  vpc_id        = module.vpc_usw2.vpc_id
  peer_vpc_id   = "vpc-0euc1accepter5678"
  peer_owner_id = "555566667777"
  peer_region   = "eu-central-1"
  auto_accept   = false
  accepter      = { auto_accept = true }
}
```
</details>

<details>
<summary><strong>8 · Adopt the accepter side without accepting yet</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws.peer }

  name          = "casey-staged-peering"
  vpc_id        = module.vpc_local.vpc_id
  peer_vpc_id   = "vpc-0peeraccepter1234"
  peer_owner_id = "222233334444"
  auto_accept   = false

  # Bring the accepter under management but leave acceptance for a later change.
  accepter = { auto_accept = false }
}
```
</details>

<details>
<summary><strong>9 · Per-resource accepter tags</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws.peer }

  name          = "casey-tagged-accepter"
  vpc_id        = module.vpc_local.vpc_id
  peer_vpc_id   = "vpc-0peeraccepter1234"
  peer_owner_id = "222233334444"
  auto_accept   = false

  tags = { Environment = "prod" } # base tags on both connection + accepter

  accepter = {
    auto_accept = true
    tags        = { Side = "accepter", Owner = "partner-net" } # merged over base; per-item wins
  }
}
```
</details>

<details>
<summary><strong>10 · Cross-account with two-sided DNS resolution</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws.peer }

  name          = "casey-cross-acct-dns"
  vpc_id        = module.vpc_local.vpc_id
  peer_vpc_id   = "vpc-0peeraccepter1234"
  peer_owner_id = "222233334444"
  auto_accept   = false
  accepter      = { auto_accept = true }

  # Options resources run on their own provider — accepter_options on aws.peer.
  requester_options = { allow_remote_vpc_dns_resolution = true }
  accepter_options  = { allow_remote_vpc_dns_resolution = true }
}
```
</details>

<details>
<summary><strong>11 · Operation timeouts (slow cross-account acceptance)</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws.peer }

  name          = "casey-slow-accept"
  vpc_id        = module.vpc_local.vpc_id
  peer_vpc_id   = "vpc-0peeraccepter1234"
  peer_owner_id = "222233334444"
  auto_accept   = false
  accepter      = { auto_accept = true }

  timeouts = { create = "5m", delete = "5m" }
}
```
</details>

<details>
<summary><strong>12 · Secure-by-default opt-out — relaxing DNS resolution (documented exception)</strong></summary>

```hcl
# The secure default is DNS resolution OFF on both sides. Enabling it lets each
# VPC resolve the other's public hostnames to PRIVATE IPs across the peering.
# Justify this in your root module — it widens what the peer can see by name.
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws }

  name        = "casey-dns-relaxed"
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_data.vpc_id

  requester_options = { allow_remote_vpc_dns_resolution = true } # opt-out of the OFF default
  accepter_options  = { allow_remote_vpc_dns_resolution = true }
}
```
</details>

<details>
<summary><strong>13 · Wiring routes on both sides (the peering is inert without these)</strong></summary>

```hcl
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws }

  name        = "casey-app-to-data"
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_data.vpc_id
}

# Requester side: route the peer's CIDR at the connection.
resource "aws_route" "app_to_data" {
  route_table_id            = module.vpc_app.private_route_table_ids["a"]
  destination_cidr_block    = module.vpc_data.cidr_block
  vpc_peering_connection_id = module.peering.peering_connection_id
}

# Accepter side: the symmetric return route — REQUIRED for traffic to flow.
resource "aws_route" "data_to_app" {
  route_table_id            = module.vpc_data.private_route_table_ids["a"]
  destination_cidr_block    = module.vpc_app.cidr_block
  vpc_peering_connection_id = module.peering.peering_connection_id
}
```
</details>

<details>
<summary><strong>14 · End-to-end composition — two VPCs + peering + bidirectional routes</strong></summary>

```hcl
# Requester VPC
module "vpc_app" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-vpc?ref=v1.0.0"
  name   = "casey-app"
  cidr   = "10.10.0.0/16"
  #... subnets, route tables
}

# Accepter VPC (non-overlapping CIDR — mandatory)
module "vpc_data" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-vpc?ref=v1.0.0"
  name   = "casey-data"
  cidr   = "10.20.0.0/16"
  #... subnets, route tables
}

# The peering relationship (this module)
module "peering" {
  source    = "git::https://github.com/microsoftexpert/terraform-aws-vpc-peering?ref=v1.0.0"
  providers = { aws = aws, aws.peer = aws }

  name        = "casey-app-to-data"
  vpc_id      = module.vpc_app.vpc_id
  peer_vpc_id = module.vpc_data.vpc_id
  auto_accept = true

  requester_options = { allow_remote_vpc_dns_resolution = true }
  accepter_options  = { allow_remote_vpc_dns_resolution = true }

  tags = { Environment = "prod", DataClass = "internal" }
}

# Routes on BOTH sides — the peering carries no traffic without them.
resource "aws_route" "app_to_data" {
  for_each                  = module.vpc_app.private_route_table_ids
  route_table_id            = each.value
  destination_cidr_block    = "10.20.0.0/16"
  vpc_peering_connection_id = module.peering.peering_connection_id
}

resource "aws_route" "data_to_app" {
  for_each                  = module.vpc_data.private_route_table_ids
  route_table_id            = each.value
  destination_cidr_block    = "10.10.0.0/16"
  vpc_peering_connection_id = module.peering.peering_connection_id
}
# Connection ACTIVE + symmetric routes + DNS both ways = a fully usable peering.
```
</details>

---

## 📥 Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `name` | `string` | `null` | Friendly name, surfaced as the `Name` tag (peering connections have no native name). Overrides any `Name` key in `tags`. |
| `vpc_id` | `string` | — **required** | Requester VPC id. **FORCE-NEW**. |
| `peer_vpc_id` | `string` | — **required** | Accepter (peer) VPC id. **FORCE-NEW**. |
| `peer_owner_id` | `string` | `null` | Peer account id (12 digits) for cross-account. **FORCE-NEW**. `null` = same account. |
| `peer_region` | `string` | `null` | Peer Region code for cross-Region (a peering attribute). **FORCE-NEW**. `null` = same Region. |
| `auto_accept` | `bool` | `true` | Accept inline. **Only** valid same-account, same-Region; validation forbids it when `peer_region` or `accepter` is set. |
| `accepter` | `object({ auto_accept, tags })` | `null` | Accepter side on `aws.peer`. Required for cross-Region; used for cross-account. |
| `requester_options` | `object({ allow_remote_vpc_dns_resolution })` | `null` | Requester-side DNS option (default OFF). |
| `accepter_options` | `object({ allow_remote_vpc_dns_resolution })` | `null` | Accepter-side DNS option on `aws.peer` (default OFF). |
| `tags` | `map(string)` | `{}` | Tags for the connection + accepter (merge with `default_tags`; resource tags win). |
| `timeouts` | `object({ create, update, delete })` | `{}` | Operation timeouts (`delete` applies to the connection only). |

> ℹ️ See `variables.tf` for the full heredoc schemas and the cross-field `validation {}` rules (e.g. `auto_accept` must be `false` for cross-Region / accepter-managed peerings).

---

## 🧾 Outputs

| Name | Description |
|---|---|
| `id` | Peering connection id (`pcx-…`). |
| `peering_connection_id` | Alias of `id` — the route target for `aws_route` on both sides. |
| `arn` | Connection ARN (composed; the resource exports none). The cross-resource reference type. |
| `accept_status` | Connection status (`active`, `pending-acceptance`, …). |
| `requester_vpc_id` / `accepter_vpc_id` | The two peered VPC ids. |
| `peer_owner_id` / `peer_region` | Accepter account / Region (the requester's own when same-account/Region). |
| `accepter_connection_id` | Managed accepter id (`= id`) when an `accepter` is managed; `null` otherwise (`try(...)`). |
| `accepter_accept_status` | Accept status reported by the accepter side when managed; `null` otherwise (`try(...)`). |
| `tags_all` | All tags incl. provider `default_tags`. |

---

## 🧠 Architecture Notes

- **ID format:** `id` is the peering connection id `pcx-0123456789abcdef0`. It is identical on both sides of the relationship, so `accepter_connection_id` equals `id` when the accepter is managed.
- **ARN format:** `arn:<partition>:ec2:<region>:<account-id>:vpc-peering-connection/<pcx-id>`. The `aws_vpc_peering_connection` resource **does not export an `arn` attribute**, so the module **composes** it from the requester provider's `aws_partition` / `aws_region` / `aws_caller_identity` data sources — the ARN belongs to the requester side, which is where the default `aws` provider points.
- **Force-new fields:** `vpc_id`, `peer_vpc_id`, `peer_owner_id`, and `peer_region` are all **force-new** — changing any of them destroys and recreates the connection (a new `pcx-` id), which **invalidates every route** that referenced the old id. Plan such changes alongside the route updates in `terraform-aws-vpc`.
- **`auto_accept` is region/account-scoped.** Inline `auto_accept = true` is **only** legal for a same-account, same-Region peering; AWS errors otherwise. The module's variable validation enforces this before apply (it requires `auto_accept = false` whenever `peer_region` or `accepter` is set), so the failure surfaces at `plan` rather than mid-apply.
- **Options are standalone, per-side, two-sided.** `allow_remote_vpc_dns_resolution` is set via `aws_vpc_peering_connection_options` — `requester` on `aws`, `accepter` on `aws.peer` — never inline on the connection. To resolve names in **both** directions you must set **both** options. The options resources `depends_on` the accepter so they only run once the peering is `ACTIVE`.
- **`tags` ↔ `tags_all` ↔ `default_tags`:** `var.tags` flows to the connection and the accepter; `tags_all` is the provider-computed merge of resource tags over provider `default_tags`, with **resource tags winning** on key conflict. `default_tags` lives in the caller's provider block — **never** inside this module. The two `aws_vpc_peering_connection_options` resources are **not taggable**.
- **`var.name` → `Name` tag.** A peering connection has no native name argument; `var.name`, when set, is merged in as the `Name` tag and **overrides** any `Name` key in `var.tags`.
- **Eventual consistency.** A freshly created request sits in `pending-acceptance` until accepted; a cross-account/Region accept may take a few seconds to propagate before the options resources can modify it (hence the `depends_on`). Pending requests **expire after ~1 week** if never accepted.
- **Destroy ordering.** The graph tears down the options and accepter resources before the connection. **Deleting either side deletes the connection** for both. Routes that reference the connection live in `terraform-aws-vpc` and should be removed (or will be orphaned/blackholed) when the peering is destroyed — there are **no ENI or NAT gateway** dependencies in this module.
- **us-east-1 globals:** **N/A.** VPC peering is a regional EC2 resource with no `us-east-1` global-service constraint. `peer_region` selects the *peer's* Region as a peering attribute; the module never declares a `region` variable.

---

## 🧱 Design Principles

Secure-by-default posture and every opt-out, explicitly:

| Posture | Default | Opt-out |
|---|---|---|
| Cross-account acceptance | **Explicit** — no silent auto-accept across accounts; validation forbids inline `auto_accept` cross-account/Region | supply an `accepter` object on an `aws.peer` provider alias |
| Remote DNS resolution | **OFF** on both sides | set `requester_options` / `accepter_options` with `allow_remote_vpc_dns_resolution = true` |
| CIDR overlap | **Rejected by design** (documented prerequisite) | n/a — CIDRs must be non-overlapping |
| Routing | **Not auto-created** (least-surprise; the peering is inert until you add routes) | add `aws_route` on both sides via `terraform-aws-vpc` |

> VPC peering holds **no data at rest**, so encryption defaults are N/A — the secure posture here is **explicit, auditable acceptance** and **DNS resolution off** until deliberately enabled. Document each opt-out (especially Example 12's DNS relaxation) in your root module so reviewers can see what was loosened.

Other principles:
- **One composite, two sides, one keystone.** `aws_vpc_peering_connection.this` is the keystone; the accepter and the two options resources complete the relationship and are meaningless without it.
- **`for_each`, never `count`,** for the optional accepter and options resources — a single stable `this` key materializes them only when their input object is supplied.
- **Routes deliberately excluded.** Route-table entries belong to the VPC module that owns the route tables, keeping route management in one place and this module's blast radius to the peering itself.
- **No `region` variable.** Region comes from the two providers; `peer_region` is modeled as a peering attribute, preserving the Region model.
- **Primary outputs `id` + `arn`**, plus `peering_connection_id`, the accepter/state outputs, and `tags_all`.

---

## 🚀 Runbook

```powershell
# Validate without backend or credentials
terraform init -backend=false
terraform validate
terraform fmt -check
```

> `plan` / `apply` require valid AWS credentials (profile / SSO / OIDC) resolved through the standard provider chain **for both the `aws` and `aws.peer` slots**, plus the EC2 actions listed above and configured Region(s). For cross-account, the `aws.peer` alias must `assume_role` into the peer account with `ec2:AcceptVpcPeeringConnection`. Always pin the module with `?ref=v1.0.0` — never a branch.

---

## 🧪 Testing

- `terraform init -backend=false && terraform validate` — schema + reference integrity (both provider slots must be wired in the test root).
- `terraform fmt -check` — canonical formatting.
- `terraform plan` against a sandbox pair of VPCs to confirm the connection, accepter, and options resources materialize as expected.
- Assert `module.<name>.id`, `peering_connection_id`, `arn`, `accept_status`, and `tags_all` in your root-module test harness.
- Validation coverage: a malformed `vpc_id` / `peer_vpc_id` / `peer_owner_id` / `peer_region`, and an illegal inline `auto_accept = true` alongside `peer_region` or `accepter`, are all caught at `plan` time by `variables.tf` validations.

---

## 💬 Example Output

```text
module.peering.aws_vpc_peering_connection.this: Creation complete after 2s [id=pcx-0a1b2c3d4e5f60718]
module.peering.aws_vpc_peering_connection_accepter.this["this"]: Creation complete [id=pcx-0a1b2c3d4e5f60718]
module.peering.aws_vpc_peering_connection_options.requester["this"]: Creation complete
module.peering.aws_vpc_peering_connection_options.accepter["this"]: Creation complete

Outputs:
arn = "arn:aws:ec2:us-east-1:123456789012:vpc-peering-connection/pcx-0a1b2c3d4e5f60718"
id = "pcx-0a1b2c3d4e5f60718"
peering_connection_id = "pcx-0a1b2c3d4e5f60718"
accept_status = "active"
requester_vpc_id = "vpc-0app1111111111111"
accepter_vpc_id = "vpc-0data2222222222222"
tags_all = { "DataClass" = "internal", "Environment" = "prod", "Name" = "casey-app-to-data" }
```

---

## 🔍 Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Peering is `ACTIVE` but no traffic flows | No route entries pointing at the connection | Add `aws_route` on **both** sides targeting `peering_connection_id` (Examples 13–14) |
| `auto_accept... cannot be used` / accept error | Inline `auto_accept = true` on a cross-account/Region peering | Set `auto_accept = false` and supply the `accepter` object on `aws.peer` |
| Stuck in `pending-acceptance` | Accepter never accepted; request expires after ~1 week | Supply `accepter = { auto_accept = true }` on a peer-side provider, or accept out-of-band |
| `Provider configuration not present` / alias error | `aws.peer` slot not wired | Pass `providers = { aws = aws, aws.peer =... }` — both slots are mandatory |
| Cannot add routes; CIDR conflict | Requester and peer VPC CIDRs overlap | Peering requires non-overlapping CIDRs — re-IP one VPC |
| DNS resolves to public IPs across the peering | DNS resolution not enabled on both sides, or VPC DNS support off | Set `requester_options` **and** `accepter_options`; enable DNS hostnames + support on both VPCs |
| `AccessDenied: ec2:AcceptVpcPeeringConnection` | The `aws.peer` principal lacks accept rights in the peer account | Grant the accepter-side actions to the assumed role (Required IAM Permissions) |
| Connection recreated unexpectedly | A force-new field (`vpc_id` / `peer_vpc_id` / `peer_owner_id` / `peer_region`) changed | Expected — new `pcx-` id; update the routes in `terraform-aws-vpc` to the new id |
| Tag drift on every plan | A tag also set by provider `default_tags` with a different value | Let resource tags win, or remove the overlap from `default_tags` |
| `OperationNotPermitted` on cross-Region create | Tried inline auto-accept across Regions | Cross-Region must use the `accepter` on a peer-Region provider alias |

---

## 🔗 Related Docs

- [VPC peering basics](https://docs.aws.amazon.com/vpc/latest/peering/what-is-vpc-peering.html)
- [Create a VPC peering connection](https://docs.aws.amazon.com/vpc/latest/peering/create-vpc-peering-connection.html)
- [Update DNS resolution for a peering connection](https://docs.aws.amazon.com/vpc/latest/peering/modify-peering-connections.html)
- [Update your route tables for a peering connection](https://docs.aws.amazon.com/vpc/latest/peering/vpc-peering-routing.html)
- [Amazon VPC quotas → Peering connections](https://docs.aws.amazon.com/vpc/latest/userguide/amazon-vpc-limits.html#vpc-limits-peering)
- Terraform: [`aws_vpc_peering_connection`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_peering_connection) · [`aws_vpc_peering_connection_accepter`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_peering_connection_accepter) · [`aws_vpc_peering_connection_options`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_peering_connection_options)
- Sibling modules: `terraform-aws-vpc`, `terraform-aws-security-group`, `terraform-aws-transit-gateway`, `terraform-aws-network-acl`
- Module internals: `SCOPE.md`

---

> 🧡 *"Infrastructure as Code should be standardized, consistent, and secure."*
