# proj-eks-cluster-app — Kubernetes on Amazon EKS: Cluster, Add-ons, Ingress, DNS and Upgrades

| Item | Details |
|------|---------|
| Level | Advanced |
| Estimated time | 1–2 weeks (it is the largest project in this set) |
| Main Terraform resources | `aws_eks_cluster`, `aws_eks_node_group` (or `aws_eks_access_entry`/launch template), `aws_eks_addon`, `aws_eks_pod_identity_association` (or IRSA via `aws_iam_openid_connect_provider`), `aws_iam_role` + policies, `aws_vpc` / subnets (or the VPC module), `aws_security_group`, `aws_kms_key` (secrets encryption), `aws_cloudwatch_log_group`, `aws_ecr_repository`, `aws_route53_record`, `aws_acm_certificate`; Helm releases (`helm_release`) and Kubernetes objects (`kubernetes_*`) for controllers and the app |
| AWS services | EKS, EC2 (managed node groups), ECR, ELB (ALB via AWS Load Balancer Controller), Route 53, ACM, IAM, KMS, CloudWatch |
| Estimated cost | EKS control plane ≈ $0.10/hour + 2–3 × `t3.medium` nodes + ALB + NAT. **Roughly $5–8/day. Destroy at the end of every session.** |

---

## 1. Why this project exists

Kubernetes is the most common platform for running containers at scale in organizations. EKS runs the **control plane** for you; you still own:

- the **node groups** (compute) and their upgrades,
- the **add-ons** (networking, DNS, ingress, autoscaling, identity),
- **IAM access** to the cluster and to AWS APIs from pods,
- the **Kubernetes manifests** or Helm charts that describe your apps,
- and **upgrades** of the control plane and nodes, one minor version at a time.

Terraform is used for the AWS side and for installing the platform add-ons. Application manifests can be managed by Terraform (`kubernetes`/`helm` providers) or by a GitOps tool; this project asks you to try Terraform first and note the trade-off.

By the end you should be able to:

- Create an EKS cluster with a managed node group in private subnets.
- Give pods AWS permissions without static keys (Pod Identity or IRSA).
- Install the **AWS Load Balancer Controller** and **ExternalDNS** so that a Kubernetes `Ingress` creates an ALB and a Route 53 record automatically under `ajaydwivedi.in`.
- Deploy an app with a Deployment, Service, Ingress, HPA and a Secret.
- Upgrade the cluster and node groups to a new Kubernetes minor version safely.
- Destroy the cluster in the right order (Kubernetes resources first, then the cluster).

---

## 2. Prerequisites

- `kubectl` and `helm` installed locally. (`aws eks update-kubeconfig --name <cluster> --region <region>` must work.)
- Terraform ≥ 1.6 with the `aws`, `helm` and `kubernetes` providers.
- Completed `proj-route53-domain-setup/` (you understand hosted zones, alias records and ACM DNS validation).
- Completed `proj-ecs-fargate-app/` helps (container image and ECR concepts). You can reuse its ECR repository or create a new one.
- Basic Kubernetes knowledge: Pods, Deployments, Services, Ingress, ConfigMaps, Secrets. If new to these, read the official Kubernetes "Concepts" pages before phase 4.

---

## 3. Target architecture

```
  Client ──HTTPS──► app.k8s.ajaydwivedi.in   (Route 53 record created by ExternalDNS)
                        │
             ALB (created by AWS Load Balancer Controller from an Ingress)
                        │  ACM cert for *.k8s.ajaydwivedi.in
                        ▼
  EKS cluster "lab-eks" (Kubernetes 1.xx — pick the latest supported on day 1)
  ├── Control plane (managed by AWS, logs to CloudWatch, secrets encrypted with KMS)
  ├── Managed node group "general"  (2–4 × t3.medium, private subnets, 2 AZs)
  │     Add-ons (EKS managed): vpc-cni, coredns, kube-proxy, eks-pod-identity-agent
  │     Installed via Helm:  aws-load-balancer-controller, external-dns, metrics-server
  ├── Namespace "web"
  │     Deployment "web" (3 replicas, probes, resource requests/limits)
  │     Service "web" (ClusterIP)
  │     Ingress "web" (class: alb)            ──► ALB ──► pods (target-type ip)
  │     HPA "web" (CPU 60%, min 2, max 6)
  │     Secret "db-credentials" (from Secrets Manager via External Secrets — stretch)
  │     ServiceAccount "web" ──► IAM role via Pod Identity (read one secret)
  └── Namespace "platform"  (controllers)
```

---

## 4. Tasks

### Phase 1 — NETWORK and IAM for the cluster

1. Use the VPC from earlier projects, or create a new one with:
   - 2 public subnets (ALB), tagged `kubernetes.io/role/elb = 1`
   - 2 private subnets (nodes), tagged `kubernetes.io/role/internal-elb = 1`
   - Both sets tagged `kubernetes.io/cluster/<cluster-name> = shared`
   > Hint: the load balancer controller will not find subnets without these tags. This is the most common EKS setup error.
2. NAT Gateway for private subnets (or VPC endpoints for ECR, S3, STS, EC2, Logs — write the trade-off in `NOTES.md`).
3. Create the **cluster IAM role** (trust `eks.amazonaws.com`) with `AmazonEKSClusterPolicy`.
4. Create a **KMS key** for encrypting Kubernetes Secrets (`aws_eks_cluster.encryption_config`).
5. Create the CloudWatch log group `/aws/eks/lab-eks/cluster` with retention, **before** the cluster, and enable control plane logs (`api`, `audit`, `authenticator`).

### Phase 2 — CLUSTER and NODE GROUP

1. Create `aws_eks_cluster`:
   - `version = var.kubernetes_version`
   - `vpc_config` with private and public subnets, `endpoint_private_access = true`, `endpoint_public_access = true` with `public_access_cidrs = [var.admin_cidr]` (restrict to your IP).
   - `access_config { authentication_mode = "API" }` — EKS access entries are the modern way to grant access; avoid editing `aws-auth` ConfigMap by hand.
   - `depends_on` the cluster IAM policy attachment.
2. Create an **access entry** for your IAM user/role with an EKS access policy (`AmazonEKSClusterAdminPolicy` for the lab) using `aws_eks_access_entry` and `aws_eks_access_policy_association`.
3. Create the **node IAM role** (trust `ec2.amazonaws.com`) with:
   - `AmazonEKSWorkerNodePolicy`
   - `AmazonEKS_CNI_Policy`
   - `AmazonEC2ContainerRegistryReadOnly`
   - `AmazonSSMManagedInstanceCore`
4. Create `aws_eks_node_group`:
   - `scaling_config { desired_size = 2, min_size = 2, max_size = 4 }`
   - `instance_types = ["t3.medium"]`, `capacity_type = "ON_DEMAND"`
   - `update_config { max_unavailable = 1 }` — controls rolling node upgrades.
   - Subnets: the two private subnets.
5. Install **managed add-ons** with `aws_eks_addon`: `vpc-cni`, `coredns`, `kube-proxy`, `eks-pod-identity-agent`. Pin versions with a data source (`aws_eks_addon_version` with `most_recent = true`) and note the versions in `NOTES.md`.

**Verify:**
```bash
aws eks update-kubeconfig --name lab-eks --region <REGION>
kubectl get nodes -o wide
kubectl get pods -n kube-system
```

### Phase 3 — IDENTITY for PODS (Pod Identity or IRSA)

Pods need AWS permissions without static keys. Do **one** of these and record the choice:

- **Pod Identity (recommended for new clusters):** create `aws_eks_pod_identity_association` linking a namespace + service account to an IAM role (trust `pods.eks.amazonaws.com`).
- **IRSA (older, still common in organizations):** create an `aws_iam_openid_connect_provider` from the cluster's OIDC issuer URL and a role with a trust condition on `sub` = `system:serviceaccount:<ns>:<sa>` and `aud` = `sts.amazonaws.com`.

Create the role that the **AWS Load Balancer Controller** needs (its official IAM policy JSON is in the controller docs — download it, reference it with `file()` or `data "http"` pinned to a version; **do not** write it from memory).

### Phase 4 — PLATFORM ADD-ONS via Helm

Install with `helm_release` in the Terraform code:

1. **AWS Load Balancer Controller** (chart `eks/aws-load-balancer-controller`):
   - `clusterName`, `serviceAccount.name`, `region`, `vpcId`
   - Service account linked to the IAM role from Phase 3.
2. **ExternalDNS** (chart from the kubernetes-sigs repo), configured for:
   - `provider = aws`
   - `domainFilters = ["ajaydwivedi.in"]` (or `k8s.ajaydwivedi.in` to limit scope)
   - `policy = "sync"` (lab) — discuss `upsert-only` for production
   - `txtOwnerId = "lab-eks"` (so records have an owner tag)
   - Its own IAM role allowing `route53:ChangeResourceRecordSets` on **only** the hosted zone ARN for `ajaydwivedi.in`, plus `route53:ListHostedZones` and `route53:ListResourceRecordSets`.
3. **metrics-server** (chart `metrics-server/metrics-server`) — needed for HPA.
4. Optional: **cert-manager** — skip for now if you use ACM on the ALB.

**Verify:** `kubectl get deployment -n kube-system aws-load-balancer-controller` is `Available`, and the ExternalDNS pod logs show it started.

> Important: Helm release ordering. The controllers must be `Ready` before you create an `Ingress`. Use `depends_on = [helm_release.alb_controller]` on anything that needs it.

### Phase 5 — APPLICATION on the cluster

Pick **one** deployment method and document it:
- **A. Terraform `kubernetes` provider** (`kubernetes_namespace`, `kubernetes_deployment`, `kubernetes_service`, `kubernetes_ingress_v1`, `kubernetes_horizontal_pod_autoscaler_v2`).
- **B. Helm chart** you write yourself, installed with `helm_release`.
- **C. Plain YAML** applied with `kubectl apply -f` (explain why organizations often avoid this mixed approach).

Build the app with the same container-image approach as `proj-ecs-fargate-app/`, push to ECR, and use the **image tag** as a variable.

For the Deployment, include:
- `replicas = 3`
- `resources.requests` and `resources.limits` (CPU and memory)
- `readinessProbe` and `livenessProbe` on `/health`
- `serviceAccountName = "web"` (the Pod Identity/IRSA service account)
- Environment variables from a ConfigMap, and a secret reference for the DB credentials.

For the **Ingress**:
- `ingressClassName = "alb"`
- annotations: `alb.ingress.kubernetes.io/scheme: internet-facing`, `alb.ingress.kubernetes.io/target-type: ip`, `alb.ingress.kubernetes.io/certificate-arn: <ACM ARN>`, `alb.ingress.kubernetes.io/listen-ports: '[{"HTTP":80},{"HTTPS":443}]'`, `alb.ingress.kubernetes.io/ssl-redirect: '443'`
- host: `app.k8s.ajaydwivedi.in` — ExternalDNS creates the Route 53 record from this host. **You should not create this DNS record in Terraform yourself.** Discuss why.

For the **HPA** (`autoscaling/v2`): target CPU 60%, min 2, max 6.

**Verify:**
```bash
kubectl get ingress -n web            # shows the ALB address once created
kubectl get pods -n web -o wide
dig +short app.k8s.ajaydwivedi.in     # resolves after ExternalDNS runs
curl -I https://app.k8s.ajaydwivedi.in
kubectl top pods -n web
```

### Phase 6 — OPERATIONS and FAILURE TESTS

1. **Scale:** change `replicas` or the HPA limits, apply, watch `kubectl get hpa -w` under load.
2. **Node failure:** cordon and drain one node (`kubectl cordon`, `kubectl drain --ignore-daemonsets`). Watch pods reschedule. Then `uncordon`.
3. **Pod failure:** `kubectl delete pod` on one replica; confirm the Deployment recreates it and the ALB keeps serving.
4. **Bad deploy:** deploy an image whose readiness probe fails. Confirm the rolling update stops and old pods keep serving. Roll back with `kubectl rollout undo`, and note that Terraform's state now differs from the cluster — discuss how to reconcile this (`terraform apply` returns it to the Terraform version).
5. **Logs:** check control plane logs in CloudWatch (`/aws/eks/lab-eks/cluster`) for `audit` events of your own `kubectl` commands.

### Phase 7 — UPGRADE (control plane and nodes)

This is a required skill in organizations, because EKS versions go end-of-support.

1. Read the **EKS version calendar** and the **add-on compatibility matrix** for the next minor version. Write the checks you did in `NOTES.md`.
2. Run the checks: `pluto` or `kubent` (deprecated API detection), and check that the Helm charts and the AWS Load Balancer Controller support the target version.
3. **Control plane:** change `kubernetes_version` on `aws_eks_cluster` to the next minor version and apply. Control plane upgrades take roughly 20–40 minutes and Kubernetes only allows one minor version step at a time.
4. **Add-ons:** re-run the `aws_eks_addon` data sources with `most_recent = true` (or pin the version compatible with the new cluster), apply.
5. **Node group:** change the node group's `version` (or the launch template AMI) and apply. The update respects `update_config.max_unavailable`. Watch `kubectl get nodes -w` for old nodes being drained and replaced.
6. Re-run the app's readiness check and `curl` test during the upgrade. Note any dropped requests.

### Phase 8 — DECOMMISSION (order is critical)

If you skip the Kubernetes cleanup, the ALB and Route 53 records created by controllers stay behind and block Terraform (for example, an ALB still attached to the VPC or a security group still in use).

1. Delete application Ingresses and Services first: `kubectl delete ingress web -n web`. Wait until the ALB is removed (`aws elbv2 describe-load-balancers`).
2. Confirm ExternalDNS has removed the `app.k8s.ajaydwivedi.in` record (or delete it manually and note why).
3. Uninstall the Helm releases (`terraform destroy` will do it, or `helm uninstall`) — the load balancer controller should go **last among the controllers**, after the Ingresses are gone.
4. Delete the namespaces (`kubectl delete namespace web platform`).
5. Scale node groups to zero or let `terraform destroy` remove them.
6. `terraform destroy` for the cluster, node group, add-ons, IAM roles, KMS key (scheduled deletion), log group, and ECR repository (if `force_delete` was not set, remove images first).
7. Verify: no EKS clusters, no ALBs, no target groups, no leftover ENIs in the VPC, and no Route 53 records for `*.k8s.ajaydwivedi.in` that ExternalDNS created.

---

## 5. Expected deliverables

- Terraform code split into `network.tf`, `eks-cluster.tf`, `eks-nodes.tf`, `eks-addons.tf`, `iam-pods.tf`, `helm-platform.tf`, `app.tf` (or `k8s-manifests/`), `dns.tf`, `outputs.tf`.
- `app/` folder with source, `Dockerfile`, and `k8s/` or chart folder.
- `NOTES.md` with:
  - Identity choice (Pod Identity vs IRSA) and reason
  - Deployment method choice (Terraform `kubernetes` vs Helm vs YAML) and reason
  - Subnet tags used and why
  - ExternalDNS policy (`sync` vs `upsert-only`) and reason
  - Upgrade checklist results: deprecated APIs found, add-on versions before/after
  - Failure test observations (drain, pod kill, bad deploy)
  - Decommission order and confirmation output

---

## 6. Hints and placeholders

```hcl
variable "cluster_name"        { type = string, default = "lab-eks" }
variable "kubernetes_version"  { type = string }                 # check the current supported list
variable "vpc_id"              { type = string }
variable "public_subnet_ids"   { type = list(string) }
variable "private_subnet_ids"  { type = list(string) }
variable "admin_cidr"          { type = string }                 # your IP/32 for the API endpoint
variable "node_instance_type"  { type = string, default = "t3.medium" }
variable "node_desired_size"   { type = number, default = 2 }
variable "domain_name"         { type = string, default = "ajaydwivedi.in" }
variable "app_host"            { type = string, default = "app.k8s.ajaydwivedi.in" }
variable "hosted_zone_id"      { type = string }                 # Route 53 zone for ajaydwivedi.in
variable "app_image_tag"       { type = string }
```

Useful outputs: `cluster_endpoint`, `cluster_oidc_issuer`, `kubeconfig_command`, `node_group_status`, `app_url`.

Providers: configure the `helm` and `kubernetes` providers to use the cluster endpoint, CA data, and an `aws_eks_cluster_auth` token. Remember that these providers need the cluster to exist first — this is a known source of errors; separate the cluster stack from the app stack if it gets messy.

---

## 7. Common pitfalls

- **Subnet tags missing** → the load balancer controller creates no ALB, or fails with "unable to resolve subnets".
- **Nodes cannot join**: node role is missing `AmazonEKSWorkerNodePolicy`/CNI policy, or nodes are in subnets with no NAT and no VPC endpoints.
- **Your own kubectl gets "Unauthorized"**: no EKS access entry for your IAM identity. Add one.
- **ExternalDNS creates no records**: domain filter does not match, or its role lacks Route 53 permissions, or the Ingress host is wrong.
- **Ingress stuck without an address**: the controller's IAM role is missing permissions, or the controller pod is crashing — check `kubectl logs -n kube-system deploy/aws-load-balancer-controller`.
- **Upgrade fails on a deprecated API**: a manifest or chart uses an API removed in the new version. Check with `pluto`.
- **Terraform and cluster drift**: changes made with `kubectl edit` are not in Terraform. Treat it as a failure to learn from.
- **Destroy hangs** on a Kubernetes resource finalizer or an orphaned ALB — delete the Ingress first, as in Phase 8.
- **Cluster costs run all night** — the control plane bills hourly even when empty.

---

## 8. Stretch goals

- Use **External Secrets Operator** to sync the DB password from Secrets Manager into a Kubernetes Secret.
- Add **Karpenter** for node autoscaling instead of a fixed managed node group.
- Put the app behind **TLS with cert-manager** and Let's Encrypt, using the `ajaydwivedi.in` zone and a DNS-01 challenge with Route 53.
- Use **GitOps with Argo CD**: Terraform installs Argo CD, and Argo CD manages the app manifests from a Git repository.
- Use **Kyverno** or **OPA Gatekeeper** to block images that are not from your ECR repository.
- Connect the app to **Aurora/RDS** or the **Patroni cluster** from earlier projects, using Pod Identity or IRSA to read the secret.
- Create a second cluster in another region and use Route 53 failover records (from `proj-route53-domain-setup/` stretch goals) across both.

---

## 9. Learning checklist

- [ ] Tagged subnets correctly for EKS and the load balancer controller
- [ ] Created the cluster with access entries (not `aws-auth` edits) and KMS-encrypted secrets
- [ ] Created a managed node group and managed add-ons
- [ ] Set up pod identity (Pod Identity or IRSA) with least-privilege roles
- [ ] Installed the AWS Load Balancer Controller and ExternalDNS with Helm via Terraform
- [ ] Deployed the app with probes, requests/limits, HPA and an Ingress that creates an ALB
- [ ] Confirmed `app.k8s.ajaydwivedi.in` resolves through ExternalDNS-created records
- [ ] Ran drain, pod-kill and bad-deploy failure tests
- [ ] Upgraded control plane, add-ons and node group in the correct order
- [ ] Decommissioned Kubernetes resources before the cluster and verified no leftovers
