# proj-ecs-fargate-app — Containerised Web App on ECS (Fargate) with ECR, ALB and Service Autoscaling

| Item | Details |
|------|---------|
| Level | Intermediate |
| Estimated time | 3–4 days |
| Main Terraform resources | `aws_ecr_repository`, `aws_ecr_lifecycle_policy`, `aws_ecs_cluster`, `aws_ecs_cluster_capacity_providers`, `aws_ecs_task_definition`, `aws_ecs_service`, `aws_iam_role` (task execution + task role), `aws_cloudwatch_log_group`, `aws_lb`, `aws_lb_target_group`, `aws_lb_listener`, `aws_lb_listener_rule`, `aws_security_group`, `aws_appautoscaling_target`, `aws_appautoscaling_policy`, `aws_route53_record`, `aws_acm_certificate`, `aws_ssm_parameter` or `aws_secretsmanager_secret` |
| AWS services | ECS (Fargate launch type), ECR, ALB, VPC, IAM, Secrets Manager / SSM Parameter Store, Application Auto Scaling, CloudWatch Logs, Route 53, ACM |
| Estimated cost | Fargate task (0.25 vCPU / 0.5 GB) ≈ $0.01/hour per task, plus ALB and NAT. Destroy after each session. |

---

## 1. Why this project exists

Containers are the default packaging format in most organizations, and ECS is AWS's own orchestrator. Fargate removes the EC2 hosts so you manage only **tasks, services, and the images they run**. Many teams start here before moving to Kubernetes (see `proj-eks-cluster-app/`), so the concepts map across:

| ECS concept | Kubernetes equivalent |
|-------------|----------------------|
| Task definition | Pod spec |
| Service | Deployment + Service |
| Cluster | Cluster (control plane is managed for you in both cases) |
| Task execution role | ServiceAccount + image pull secret |
| ALB target group | Ingress + Service (type LoadBalancer or Ingress controller) |

By the end you should be able to:

- Build and push a container image to **ECR** and reference a specific tag or digest.
- Define a **task definition** with environment variables, secrets, logs, and health checks.
- Run a **service** behind an **ALB** with path-based routing and HTTPS on `ecs.ajaydwivedi.in`.
- Autoscale the service on CPU and request count.
- Do a rolling deployment of a new image and roll it back.
- Decommission the stack in the right order (ECR images included).

---

## 2. Prerequisites

- Docker installed locally and your user can run `docker` without sudo.
- `proj-route53-domain-setup/` completed (for the certificate and DNS record).
- `proj-web-app-elb-2nodes/` completed, or at least familiarity with its VPC and ALB layout. You can reuse that VPC.
- A DB secret from an earlier project if you want the app to connect to Postgres (optional).

---

## 3. Target architecture

```
  Client ──HTTPS──► ecs.ajaydwivedi.in (Route 53 alias)
                        │
           ALB (public subnets, ACM cert for ecs.ajaydwivedi.in)
             ├── listener :443 default      ──► target group "web"   (/*)
             ├── listener rule  /api/*      ──► target group "api"   (optional second service)
             └── listener :80  ──► redirect to :443
                        │
        ECS cluster "lab-ecs" (Fargate)
          Service "web": desired 2, min 2, max 6
            Task (awsvpc networking, one ENI per task)
              ├── container "web"  (image from ECR, port 8080, healthCheck /health)
              └── logs ──► CloudWatch log group /ecs/lab-web
          Autoscaling: target CPU 60%, ALB RequestCountPerTarget
                        │
        Private app subnets ──► (optional) Aurora/RDS via Secrets Manager
```

---

## 4. Application to containerise

Use the same small web app idea from `proj-web-app-elb-2nodes/`:

- Listens on **8080**.
- `GET /` shows an HTML page with the **task ID** or hostname, and the app version (from an environment variable `APP_VERSION`).
- `GET /health` returns 200.
- Optional: `GET /db-check` runs `SELECT 1` against the database using a secret injected as an environment variable.

Write a **Dockerfile** yourself (multi-stage is preferred), and follow these rules:

- Use a slim base image and a non-root user.
- Do not copy secrets into the image.
- Add a `HEALTHCHECK` (optional; ECS health checks in the task definition are the main ones).

---

## 5. Tasks

### Phase 1 — BUILD and PUSH the image

1. Create the **ECR repository** with Terraform:
   - `image_tag_mutability = "IMMUTABLE"` (a good practice: a tag cannot be overwritten).
   - `image_scanning_configuration { scan_on_push = true }`.
   - `force_delete = true` (only for this lab — discuss why it is risky in production).
2. Add an **ECR lifecycle policy** to keep only the last 10 images.
3. Build and push manually once to learn the flow:
   ```bash
   aws ecr get-login-password --region <REGION> | docker login --username AWS --password-stdin <ACCOUNT>.dkr.ecr.<REGION>.amazonaws.com
   docker build -t web:v1 .
   docker tag web:v1 <ECR_URL>:v1
   docker push <ECR_URL>:v1
   ```
4. Use the **image tag** (for example `v1`) as a Terraform variable — never `latest` in a real deployment.

**Verify:** the image appears in the ECR console with a scan result.

### Phase 2 — CLUSTER, LOGS, and NETWORK

1. Create `aws_ecs_cluster` with **Container Insights** enabled (`setting { name = "containerInsights" value = "enabled" }`).
2. Attach capacity provider `FARGATE` (and `FARGATE_SPOT` as a stretch goal) with `aws_ecs_cluster_capacity_providers`.
3. Create a log group `/ecs/lab-web` with 14-day retention.
4. Reuse or create a VPC with:
   - 2 public subnets (ALB)
   - 2 private subnets (tasks), with a NAT Gateway so tasks can pull from ECR. *Alternative: VPC endpoints for ECR, S3 and CloudWatch Logs — compare the cost and complexity in `NOTES.md`.*
5. Security groups:
   - `sg-alb`: 80, 443 from `0.0.0.0/0`
   - `sg-task`: 8080 from `sg-alb` only

### Phase 3 — TASK DEFINITION and IAM

1. Create two roles:
   - **Task execution role** (`ecs-tasks.amazonaws.com` trust): attach `AmazonECSTaskExecutionRolePolicy`. This lets ECS pull the image and write logs.
   - **Task role** (the app's own permissions): start with nothing; add only what the app needs. Example: read one secret.
2. Store a secret value (`db_password` or a sample string) in **Secrets Manager** or **SSM Parameter Store** (SecureString). Grant the **execution role** read access to that secret ARN, because ECS injects secrets at task start.
3. Create `aws_ecs_task_definition`:
   - `requires_compatibilities = ["FARGATE"]`, `network_mode = "awsvpc"`
   - `cpu` and `memory` (valid Fargate combinations — look up the table in the docs)
   - `execution_role_arn`, `task_role_arn`
   - `container_definitions` built with `jsonencode()` from a local value — include `image`, `portMappings`, `environment` (non-secret), `secrets` (`valueFrom` = ARN), `logConfiguration` (awslogs), and `healthCheck`.
   > Hint: `container_definitions` is a JSON string. Use a `locals {}` block and `jsonencode([...])`, then reference the image tag variable inside it.
4. Plan and read the diff of a **new task definition revision**: task definitions are immutable, so each change creates a new revision. Understand how this affects the service.

### Phase 4 — ALB and SERVICE

1. Create the ALB in the public subnets and an ACM certificate for `ecs.ajaydwivedi.in` (DNS-validated).
2. Create target group `web`:
   - `target_type = "ip"` (required for `awsvpc` tasks)
   - `port = 8080`, `protocol = "HTTP"`
   - `health_check { path = "/health" matcher = "200" }`
3. Listeners: `:80` redirect to HTTPS; `:443` with ACM cert forwarding to `web`.
4. Create `aws_ecs_service`:
   - `launch_type` or `capacity_provider_strategy` (choose one; read the docs on the difference)
   - `desired_count = 2`
   - `network_configuration` with private subnets, `sg-task`, `assign_public_ip = false`
   - `load_balancer { target_group_arn, container_name, container_port }`
   - `deployment_circuit_breaker { enable = true rollback = true }`
   - `depends_on` the listener — the service must not start before the ALB is ready.
5. Create the Route 53 alias record `ecs.ajaydwivedi.in` → ALB.

**Verify:**
```bash
curl -I http://ecs.ajaydwivedi.in          # 301 to https
curl -s https://ecs.ajaydwivedi.in | head  # shows task/hostname
aws ecs describe-services --cluster lab-ecs --services web --query 'services[0].deployments'
```

### Phase 5 — AUTOSCALING

1. Create `aws_appautoscaling_target` for the service: `min_capacity = 2`, `max_capacity = 6`, `service_namespace = "ecs"`, `scalable_dimension = "ecs:service:DesiredCount"`.
2. Create two policies (`aws_appautoscaling_policy`):
   - Target tracking on `ECSServiceAverageCPUUtilization` at 60%.
   - Target tracking on `ALBRequestCountPerTarget` (use the `resource_label` from the ALB and target group ARNs).
3. Generate load with a simple loop or `hey`/`ab`, and watch the desired count change in the ECS console.

### Phase 6 — ROLLING DEPLOYS and ROLLBACK

1. Build a second image `v2` (change the page text or `APP_VERSION`) and push it to ECR.
2. Change the image tag variable, apply. Watch the deployment in the console (`ECS → service → Deployments`).
3. Force a failure: push a `v3` image whose `/health` returns 500. Confirm the **circuit breaker** rolls back to the last good revision. Record the time it took.
4. Document the difference between:
   - **Rolling update** (default for ECS services)
   - **Blue/green** via CodeDeploy (read about it; optional to build)

### Phase 7 — OPERATE

- Create a CloudWatch alarm on the target group's `UnHealthyHostCount > 0`.
- Enable **ECS Exec** on the service (`enable_execute_command = true`) and open a shell in one task (`aws ecs execute-command ...`). Note that this requires extra IAM permissions on the task role — add them and explain why.

### Phase 8 — DECOMMISSION

1. Remove the `ecs.ajaydwivedi.in` DNS record.
2. Scale the service to `desired_count = 0` and wait for tasks to stop (this is good practice before destroy).
3. `terraform destroy` — Terraform removes the service, cluster, ALB, roles, log group, and secret.
4. **ECR**: if `force_delete` was not set, delete the images first. Confirm the repository is gone.
5. Confirm no running tasks and no ENIs left in the subnets.

---

## 6. Expected deliverables

- Terraform code: `ecr.tf`, `network.tf`, `security.tf`, `iam.tf`, `ecs.tf`, `alb.tf`, `autoscaling.tf`, `dns.tf`, `outputs.tf`.
- `app/` folder with `Dockerfile` and source.
- `NOTES.md` with:
  - NAT vs VPC endpoints decision
  - Task definition revisions created and why
  - Rollback test: time to detect, time to roll back
  - Autoscaling test: load used, scale-out and scale-in times
  - Decommission order and confirmation output

---

## 7. Hints and placeholders

```hcl
variable "image_tag"         { type = string }                      # e.g. "v1"
variable "app_port"          { type = number, default = 8080 }
variable "task_cpu"          { type = number, default = 256 }
variable "task_memory"       { type = number, default = 512 }
variable "desired_count"     { type = number, default = 2 }
variable "subdomain"         { type = string, default = "ecs" }
variable "domain_name"       { type = string, default = "ajaydwivedi.in" }
variable "secret_arn"        { type = string }                      # Secrets Manager ARN for injection
```

Useful outputs: `ecr_repository_url`, `alb_dns_name`, `service_name`, `task_definition_arn`, `app_url`.

---

## 8. Common pitfalls

- **Target group type**: `awsvpc` tasks need `target_type = "ip"`. Using `instance` gives an error at service creation.
- **Tasks stuck in PENDING / cannot pull image**: private subnet has no NAT and no ECR VPC endpoints, or the execution role is missing permissions.
- **Secrets not injected**: the **execution** role needs read access to the secret, not the task role.
- **`latest` tag**: Terraform does not see a change when the image behind `latest` changes, so the service does not redeploy.
- **Health check too strict**: the ALB marks tasks unhealthy during startup. Set `health_check_grace_period_seconds` on the service.
- **Service created before listener**: add `depends_on` on the listener.
- **Forgotten NAT Gateway**: the most common cost surprise in this project.

---

## 9. Stretch goals

- Add **FARGATE_SPOT** to the capacity provider strategy and explain the interruption risk.
- Add a second service `api` on a path rule `/api/*` with its own target group and autoscaling.
- Add **Service Connect** or **Cloud Map** for service-to-service calls without an ALB.
- Replace the CodeDeploy-less rolling update with **blue/green via CodeDeploy** (`deployment_controller { type = "CODE_DEPLOY" }`).
- Move the task definition into a **module** and use it for `dev` and `prod` workspaces.
- Connect the task to the Aurora/RDS database from `proj-aurora-postgres-cluster/` using the same secret pattern.

---

## 10. Learning checklist

- [ ] Built and pushed an image to ECR with an immutable tag
- [ ] Created ECS cluster, log group, and Fargate task definition with secrets injection
- [ ] Separated execution role and task role correctly
- [ ] Ran a service behind an ALB with `target_type = "ip"` and HTTPS on `ecs.ajaydwivedi.in`
- [ ] Configured target-tracking autoscaling (CPU and request count)
- [ ] Performed a rolling deploy and a circuit-breaker rollback
- [ ] Used ECS Exec for debugging
- [ ] Decommissioned in order, including ECR images and secrets
