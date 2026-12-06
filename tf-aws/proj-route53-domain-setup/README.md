# proj-route53-domain-setup — Route 53 DNS for `ajaydwivedi.in`

| Item | Details |
|------|---------|
| Level | Beginner |
| Estimated time | 3–4 hours |
| Main Terraform resources | `aws_route53_zone` (data/resource), `aws_route53_record`, `aws_acm_certificate`, `aws_acm_certificate_validation`, `aws_s3_bucket` + website config (for testing) |
| AWS services | Route 53, ACM, S3 |
| Estimated cost | Hosted zone ≈ $0.50/month; ACM certificates are free. Delete the zone at the end if you don't need it. |

---

## 1. Why this project exists

You have already registered/delegated the domain **`ajaydwivedi.in`** in Route 53. In real organizations, DNS is the entry point to everything: web apps, APIs, databases (internal names), mail, and certificates. This project teaches you to manage DNS **as code** so that every later project (web app, Aurora, Patroni cluster) can reuse the same zone.

By the end you should be able to:

- Explain the difference between a **public hosted zone** and a **private hosted zone**.
- Manage records (`A`, `AAAA`, `CNAME`, `TXT`, `MX`, `NS`, `SOA`) with Terraform.
- Create **alias records** that point to AWS resources (S3 website, ALB, CloudFront).
- Issue a **TLS certificate** with ACM using **DNS validation** against your Route 53 zone.
- Use **`terraform import`** to bring an existing, manually created record under Terraform control.

---

## 2. Prerequisites

- AWS CLI configured (`aws sts get-caller-identity` works).
- Terraform ≥ 1.6 installed.
- Access to the Route 53 console for `ajaydwivedi.in`.
- Know which **registrar** you bought the domain from (the registrar must point to the Route 53 name servers — see Step 0).

---

## 3. Target architecture

```
                  ajaydwivedi.in (Public Hosted Zone in Route 53)
                  │
                  ├── A/Alias   ajaydwivedi.in        → S3 website (apex / root)
                  ├── CNAME     www.ajaydwivedi.in    → ajaydwivedi.in
                  ├── TXT       ajaydwivedi.in        → "v=spf1 -all" (example: mail policy)
                  ├── A/Alias   tf-test.ajaydwivedi.in → S3 website (test subdomain)
                  └── ACM cert  *.ajaydwivedi.in      (DNS-validated, records created by Terraform)
```

---

## 4. Tasks

### Step 0 — Confirm the delegation (manual, no Terraform yet)
1. In the Route 53 console, open the hosted zone `ajaydwivedi.in`.
2. Copy the four **NS** records.
3. Run `dig NS ajaydwivedi.in +short` and check that the answers match.
   - If they don't match, your registrar still points to old name servers. Fix this at the registrar first, then wait for propagation.

> Learn this: Route 53 *hosted zone* ≠ *domain registration*. Registration is where you pay for the name; the hosted zone is where records live.

### Step 1 — Read the zone with a data source
- Write Terraform that **looks up** the existing zone by name (do not create a new one). Output its zone ID.
- Hint: `data "aws_route53_zone"` with `name = "ajaydwivedi.in."` (note the trailing dot is accepted but not required).

### Step 2 — Create a static site to point DNS at
- Create an S3 bucket configured as a static website with an `index.html` (you can reuse `proj-static-website/` from this repo).
- Expose the website endpoint with an **alias** record, not a CNAME.
- Hint: alias records need `name`, `type`, `zone_id` (of the target resource, not your hosted zone), and `evaluate_target_health`. The S3 website hosted zone ID depends on region — look it up with `aws_s3_bucket.bucket.hosted_zone_id`.

### Step 3 — Records to create (use `for_each`)
Create these records in one `aws_route53_record` resource block using `for_each` over a map variable:

| Name | Type | Target | Purpose |
|------|------|--------|---------|
| `ajaydwivedi.in` | A (alias) | S3 website | Apex/root site |
| `www.ajaydwivedi.in` | CNAME | `ajaydwivedi.in` | `www` redirect/alias |
| `tf-test.ajaydwivedi.in` | A (alias) | S3 website | Practice subdomain |
| `ajaydwivedi.in` | TXT | `"v=spf1 -all"` | Example TXT record |

Template for the variable (fill in yourself):
```hcl
variable "dns_records" {
  type = map(object({
    type    = string
    ttl     = optional(number)
    records = optional(list(string))
    # add alias fields when needed
  }))
}
```

### Step 4 — Issue a certificate with DNS validation
1. Request an ACM certificate for `*.ajaydwivedi.in` **and** `ajaydwivedi.in` (SAN).
2. Set `validation_method = "DNS"`.
3. Create the validation CNAME records in Route 53 using `for_each` over `aws_acm_certificate.cert.domain_validation_options`.
4. Add `aws_acm_certificate_validation` and wait for it to finish.

> Important: ACM certificates used by **CloudFront** must be in `us-east-1`. Use a provider alias if you plan to use CloudFront later.

### Step 5 — Import a record you created manually
1. In the console, create a TXT record `manual-test.ajaydwivedi.in` with value `"hello-from-console"`.
2. Write a matching `aws_route53_record` resource in Terraform.
3. Run `terraform import aws_route53_record.<name> <ZONE_ID>_manual-test.ajaydwivedi.in_TXT`.
4. Run `terraform plan` until it shows **no changes**.

### Step 6 — Change TTL safely
- Change the TTL of `tf-test` from `300` to `60`, run `terraform plan`, then `apply`.
- Note in a comment why organizations lower TTL **before** a planned migration and raise it afterward.

### Step 7 — Verify
Run these and paste the outputs into a file `VERIFY.md` in this folder:
```bash
dig +short ajaydwivedi.in A
dig +short www.ajaydwivedi.in CNAME
dig +short tf-test.ajaydwivedi.in A
dig +short TXT ajaydwivedi.in
curl -I https://ajaydwivedi.in   # works once you attach the cert to CloudFront or an ALB later
```

---

## 5. Expected outputs

- Terraform outputs: `zone_id`, `certificate_arn`, `site_fqdn`.
- `terraform plan` shows **0 changes** on a second run (idempotency).
- `dig` returns the records you defined.

---

## 6. Hints and placeholders

- Use a `providers.tf` with `region = var.region` and default tags (`Project`, `Owner`, `Environment`).
- Keep the domain in a variable: `variable "domain_name" { default = "ajaydwivedi.in" }`.
- Use `lifecycle { prevent_destroy = true }` on the zone lookup/records to learn protection patterns.
- Store state in S3 + DynamoDB lock (you will build this in `tf-backend/`). For this project, local state is acceptable.

---

## 7. Common pitfalls

- **Delegation mismatch**: records in Terraform look fine but nothing resolves → NS at the registrar is wrong.
- **CNAME at the apex is illegal**: use an alias A record for `ajaydwivedi.in`.
- **Certificate stuck in `PENDING_VALIDATION`**: validation CNAMEs were not created in the right zone.
- **ACM region**: a cert for CloudFront must be in `us-east-1`.

---

## 8. Cleanup

```bash
terraform destroy
```
Destroy everything you created, but **do not delete the hosted zone `ajaydwivedi.in`** unless you intend to stop using the domain. Delete only the records you added.

---

## 9. Stretch goals

- Create a **private hosted zone** `internal.ajaydwivedi.in` associated with your default VPC, and add an `A` record `tools.internal.ajaydwivedi.in`. You will reuse this pattern in the Patroni project for database endpoints.
- Add a **Route 53 health check** on `https://ajaydwivedi.in` and a failover record set (primary/secondary).
- Add a `CAA` record that allows only Amazon's CA (`amazon.com`) to issue certificates.

---

## 10. Learning checklist

- [ ] Can explain hosted zone vs. registration vs. delegation
- [ ] Used `data` to read an existing zone
- [ ] Created alias records to S3
- [ ] Created DNS-validated ACM certificate with Terraform
- [ ] Imported a manually created record
- [ ] Verified results with `dig`
