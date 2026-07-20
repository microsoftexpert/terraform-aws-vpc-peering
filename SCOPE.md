# terraform-aws-vpc-peering — SCOPE

Composite module for a VPC peering connection — same-account/same-Region,
cross-Region, or cross-account. It owns the requester side, the optional
accepter side (auto-accept for same-account peerings), and the connection
options (DNS resolution across the peering). Routes are added by the consuming
VPC modules using the emitted connection id.

- **Module type:** Composite
- **Primary resource (keystone):** `aws_vpc_peering_connection.this`

## In-scope resources

The module manages **all** of the following (allow-list):

- `aws_vpc_peering_connection` — keystone (requester side)
- `aws_vpc_peering_connection_accepter` — accepter side (cross-account/Region)
- `aws_vpc_peering_connection_options` — DNS resolution / classic-link options

## Out-of-scope resources (consumed by reference)

Referenced by `id`, never created here:

- Requester VPC — `vpc_id` (from `terraform-aws-vpc`)
- Accepter (peer) VPC — `peer_vpc_id` (from a `terraform-aws-vpc` in this or another account/Region)
- Route table entries pointing at the peering connection — added by `terraform-aws-vpc` route inputs (consume `peering_connection_id`)

## Consumes

| Input | Type | Source module |
|---|---|---|
| `vpc_id` | `string` (requester VPC id) | `terraform-aws-vpc` |
| `peer_vpc_id` | `string` (accepter VPC id) | `terraform-aws-vpc` (peer) |
| `peer_owner_id` | `string` (account id, cross-account) | peer account |
| `peer_region` | `string` (Region, cross-Region) | peer VPC's Region |

> `peer_region` here is a **peering attribute**, not a provider `region` variable;
> the module still inherits the provider's Region and adds no `region` input.

## Required IAM permissions

Split by side. For a same-account peering both columns are the same identity; for
cross-account the accepter actions belong to the principal the `aws.peer` provider
assumes **in the peer account**.

**Requester side (the `aws` provider identity):**

| Action | Required for |
|---|---|
| `ec2:CreateVpcPeeringConnection`, `ec2:DeleteVpcPeeringConnection`, `ec2:DescribeVpcPeeringConnections` | Connection lifecycle |
| `ec2:AcceptVpcPeeringConnection` | Inline `auto_accept` (same-account, same-Region only) |
| `ec2:ModifyVpcPeeringConnectionOptions` | Requester-side DNS resolution (`requester_options`) |
| `ec2:CreateTags`, `ec2:DeleteTags` | Tagging the connection |

**Accepter side (the `aws.peer` provider identity, in the peer account):**

| Action | Required for |
|---|---|
| `ec2:AcceptVpcPeeringConnection` | Accept the request via the `accepter` object |
| `ec2:RejectVpcPeeringConnection` | Reject a pending request |
| `ec2:DescribeVpcPeeringConnections` | Plan / state refresh |
| `ec2:ModifyVpcPeeringConnectionOptions` | Accepter-side DNS resolution (`accepter_options`) |
| `ec2:CreateTags`, `ec2:DeleteTags` | Tagging the accepter |

Cross-account peering requires the **accepter** principal (in the peer account)
to hold `ec2:AcceptVpcPeeringConnection` — typically via an `assume_role` in the
`aws.peer` provider alias configured by the caller. No `iam:PassRole` and no
service-linked role required.

## AWS Prerequisites

- **No service-linked role** required.
- **Both VPCs must exist** and have **non-overlapping CIDR blocks** — overlapping
  CIDRs make the peering unusable.
- **Cross-account:** the accepter account must accept the request — either via a
  second provider alias with an `assume_role` into the peer account
  (auto-accept) or out-of-band acceptance.
- **Cross-Region:** auto-accept is **not** available; the accepter side must run
  in the peer Region (provider alias). Set `peer_region` and supply `accepter`.
  Cross-Region peerings do **not** support jumbo frames and a few EC2 features
  differ from same-Region peerings.
- **DNS resolution** across the peering requires the option to be enabled on both
  sides (`allow_remote_vpc_dns_resolution`) AND DNS hostnames + DNS support enabled
  on both VPCs. Managed via the standalone `aws_vpc_peering_connection_options`
  resource per side (never inline on the connection).
- **Routes** are not created here — without `aws_route` on both sides (via
  `terraform-aws-vpc`) the peering passes no traffic even when ACTIVE.
- **Quotas:** 50 active peering connections per VPC (soft, max 125); 25 outstanding
  requests; pending requests expire after ~1 week if never accepted.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` / `peering_connection_id` | Peering connection id | `terraform-aws-vpc` route inputs (route target) |
| `arn` | Peering connection ARN (`arn:aws:ec2:<region>:<account>:vpc-peering-connection/<id>`) | IAM/policy references |
| `accept_status` | Connection status (`active` / `pending-acceptance`) | wiring checks |
| `requester_vpc_id` / `accepter_vpc_id` | Both VPC ids | route/CIDR design |
| `tags_all` | All tags incl. provider `default_tags` | governance/audit |

## Provider gotchas

- **`vpc_id`, `peer_vpc_id`, `peer_owner_id`, `peer_region` are FORCE-NEW.** Any
  change recreates the peering connection.
- **`auto_accept` only works same-account, same-Region.** For cross-account or
  cross-Region you must use `aws_vpc_peering_connection_accepter` on a provider
  alias for the peer side; setting `auto_accept = true` in those cases errors.
- **Routes live elsewhere.** This module does not add route table entries —
  callers add `aws_route` (via `terraform-aws-vpc`) on **both** sides pointing the
  peer CIDR at `peering_connection_id`; without routes the peering passes no
  traffic.
- **DNS option is two-sided.** `allow_remote_vpc_dns_resolution` must be set on
  the options resource for each side.
- **Destroy:** deleting either side tears down the connection; pending requests
  expire after ~1 week if never accepted.
- **`tags` vs `tags_all`.** `var.tags` → connection `tags`; `tags_all` merges over
  provider `default_tags` (resource tags win). `default_tags` is the caller's
  concern.
- **`arn` is the cross-resource reference type.**

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| Cross-account acceptance | explicit (no silent auto-accept across accounts) | provide accepter-side provider alias |
| Remote DNS resolution | **off** unless explicitly enabled | `allow_remote_vpc_dns_resolution = true` |
| CIDR overlap | rejected by design (documented prerequisite) | n/a — must be non-overlapping |
| Routing | not auto-created (least-surprise) | add routes in `terraform-aws-vpc` |

## Design decisions

- One composite owns the connection, the accepter, and the options so a complete
  peering relationship is described in a single call (with the caller supplying a
  peer-side provider alias for cross-account/Region).
- Route table entries are **deliberately excluded** — they belong to the VPC
  module that owns the route tables, keeping route management in one place and
  this module's blast radius to the peering itself.
- `peer_region` is modeled as a peering attribute, preserving the "no `region`
  variable" rule (Region still comes from the provider).
