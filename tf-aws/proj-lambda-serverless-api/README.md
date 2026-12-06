# proj-lambda-serverless-api — Serverless API on AWS Lambda + API Gateway + Event Processing

| Item | Details |
|------|---------|
| Level | Intermediate |
| Estimated time | 3–4 days |
| Main Terraform resources | `aws_lambda_function`, `aws_lambda_alias`, `aws_lambda_permission`, `aws_iam_role` + policies, `aws_cloudwatch_log_group`, `aws_apigatewayv2_api`, `aws_apigatewayv2_stage`, `aws_apigatewayv2_integration`, `aws_apigatewayv2_route`, `aws_apigatewayv2_domain_name`, `aws_apigatewayv2_api_mapping`, `aws_sqs_queue` (+ DLQ), `aws_lambda_event_source_mapping`, `aws_cloudwatch_event_rule`, `aws_cloudwatch_event_target`, `aws_route53_record`, `aws_acm_certificate` (regional, in the API's region), `archive_file` (data source) |
| AWS services | Lambda, API Gateway (HTTP API), SQS, EventBridge, CloudWatch Logs, Route 53, ACM, IAM, (optional) Aurora/RDS and Secrets Manager from earlier projects |
| Estimated cost | Very low for a lab (Lambda and API Gateway free tiers cover most practice). CloudWatch Logs and Aurora/RDS are the usual costs. |

---

## 1. Why this project exists

Serverless is common in organizations for APIs with spiky traffic, event processing, scheduled jobs, and glue code between services. You stop managing servers, but you now manage **events, permissions, versions, and deployments** instead. Terraform is the right tool because the infrastructure around a function (triggers, roles, logs, domains) is larger than the function code itself.

By the end you should be able to:

- Package and deploy Lambda code from Terraform (`archive_file`), and redeploy it when the code changes.
- Put an HTTP API in front of a function and publish it at `api.ajaydwivedi.in`.
- Wire asynchronous processing with SQS, a dead-letter queue, and EventBridge schedules.
- Use **versions and aliases** to roll out and roll back a function safely.
- Give a function least-privilege access to a database and secrets.
- Tear everything down, including logs, without leaving orphaned resources.

---

## 2. Prerequisites

- `proj-route53-domain-setup/` completed (you can create records and an ACM certificate).
- Terraform ≥ 1.6, AWS CLI configured.
- Python 3.12 or Node.js 20 installed locally (for testing the function code).
- Optional but recommended: the Aurora or RDS database from `proj-aurora-postgres-cluster/` or `proj-rds-postgres-lifecycle/`, and its secret in Secrets Manager.

---

## 3. Target architecture

```
  Client ──HTTPS──► api.ajaydwivedi.in (Route 53 alias)
                        │
                 API Gateway HTTP API  (custom domain + ACM cert)
                   ├── GET  /items         ──► Lambda: items-api (alias "live")
                   ├── POST /items         ──► Lambda: items-api (alias "live")
                   └── POST /jobs          ──► SQS queue "jobs" ──► Lambda: job-worker
                                                     │ (failed 3×)
                                                     ▼
                                               SQS DLQ "jobs-dlq"

  EventBridge schedule (rate 1 hour) ──► Lambda: housekeeping
  All functions ──► CloudWatch Logs (retention 14 days, managed by Terraform)
  items-api ──► Secrets Manager ──► Aurora/RDS  (only if you attach the function to the VPC)
```

---

## 4. Application to deploy

Keep the code small. Three handlers in one folder `src/`:

| Handler | Trigger | Behaviour |
|---------|---------|-----------|
| `items-api` | API Gateway | Returns JSON for `GET /items`; accepts a JSON body for `POST /items`. Use an in-memory list at first; switch to Postgres in phase 4. |
| `job-worker` | SQS | Reads each record, logs it, and raises an error if the body contains `"fail": true` (to test the DLQ). |
| `housekeeping` | EventBridge schedule | Logs the time and a counter. Stand-in for a real cleanup job. |

> The application code is intentionally simple. Focus on how Terraform packages, deploys, and connects it.

---

## 5. Tasks

### Phase 1 — PACKAGE and DEPLOY ONE FUNCTION

1. Create the layout:
   ```
   proj-lambda-serverless-api/
   ├── providers.tf
   ├── variables.tf
   ├── iam.tf
   ├── lambda.tf
   ├── api.tf
   ├── queues.tf
   ├── schedule.tf
   ├── dns.tf
   ├── outputs.tf
   ├── src/                 # handler code
   └── terraform.tfvars
   ```
2. Use an `archive_file` data source to zip `src/` into a `.zip`. Hint: set `source_dir` and `output_path`, and make sure the zip is rebuilt when the code changes (`source_code_hash`).
3. Create the **IAM execution role** for Lambda (trust principal `lambda.amazonaws.com`), and attach `AWSLambdaBasicExecutionRole` (managed) for CloudWatch Logs.
4. Create `aws_cloudwatch_log_group` **before** the function, named `/aws/lambda/<function-name>`, with `retention_in_days = 14`. Hint: if you let Lambda create the log group, Terraform does not manage its retention and it will be left behind on destroy.
5. Create `aws_lambda_function` with:
   - `runtime`, `handler` (format depends on runtime; check the docs for your language)
   - `role`, `memory_size`, `timeout`
   - `environment { variables = { ... } }` — non-secret values only
   - `source_code_hash` from the archive
   - `architectures = ["arm64"]` (cheaper; learn the trade-off)
6. Invoke it from the CLI:
   ```bash
   aws lambda invoke --function-name <name> --payload '{}' out.json && cat out.json
   ```

**Verify:** the invocation returns the expected payload and a log stream appears in the log group.

### Phase 2 — HTTP API and CUSTOM DOMAIN

1. Create `aws_apigatewayv2_api` with `protocol_type = "HTTP"`.
2. Create an `aws_apigatewayv2_integration` of type `AWS_PROXY` pointing to the **Lambda alias** (you will create the alias in phase 5; for now point at the function and move it later).
3. Create routes (`GET /items`, `POST /items`) and a `$default` stage with `auto_deploy = true`.
4. Grant API Gateway permission to invoke the function: `aws_lambda_permission` with `principal = "apigateway.amazonaws.com"` and `source_arn` set to the API execution ARN plus `/*/*`.
5. Create a **regional** ACM certificate for `api.ajaydwivedi.in` (DNS-validated in Route 53, as in `proj-route53-domain-setup/`).
6. Create `aws_apigatewayv2_domain_name` with the certificate, `aws_apigatewayv2_api_mapping` to the stage, and a Route 53 alias record for `api.ajaydwivedi.in` pointing to the domain's `target_domain_name` and `hosted_zone_id`.

**Verify:**
```bash
curl -s https://api.ajaydwivedi.in/items
curl -s -X POST https://api.ajaydwivedi.in/items -H 'content-type: application/json' -d '{"name":"test"}'
```

### Phase 3 — ASYNC PROCESSING (SQS + DLQ)

1. Create the DLQ `jobs-dlq` first, then the main queue `jobs` with a `redrive_policy` pointing to the DLQ and `maxReceiveCount = 3`.
2. Add a route `POST /jobs` that sends the request body to the `jobs` queue. Hint: API Gateway HTTP API supports **AWS service integrations** (SQS `SendMessage`) without a Lambda in between. Compare this with routing through a Lambda — write both in `NOTES.md` and pick one.
3. Create the `job-worker` function and its `aws_lambda_event_source_mapping` to the `jobs` queue. Set `batch_size`, and `function_response_types = ["ReportBatchItemFailures"]` if you want partial-batch retries.
4. Grant the worker role `sqs:ReceiveMessage`, `sqs:DeleteMessage`, `sqs:GetQueueAttributes` on the queue ARN only (least privilege).

**Verify:** send a good message and a message with `"fail": true`. The good one is processed; the bad one ends up in `jobs-dlq` after three attempts.

### Phase 4 — DATABASE ACCESS (VPC + Secrets Manager)

1. Attach `items-api` to the VPC: `vpc_config` with private subnet IDs and a security group that can reach the database security group on 5432.
2. Add an inline policy allowing `secretsmanager:GetSecretValue` on the **single** secret ARN.
3. Pass the secret **ARN** as an environment variable (not the secret value). The function reads the secret at cold start and caches the connection.
4. Replace the in-memory list with a Postgres query.

> Learn this: placing a Lambda in a VPC gives it no internet access unless there is a NAT Gateway or VPC endpoints for Secrets Manager. Symptoms are timeouts when fetching the secret. Use a VPC endpoint for Secrets Manager as the cleaner option and note the cost.

**Verify:** `GET /items` returns rows from the database.

### Phase 5 — VERSIONS, ALIASES, and SAFE DEPLOYS

1. Enable `publish = true` on the function so each code change creates a numbered **version**.
2. Create `aws_lambda_alias` named `live` pointing at the current version.
3. Point the API integration at the **alias**, not `$LATEST`.
4. Change the code (for example, return a new field), apply, and observe that the new version is published but the alias still points at the old one.
5. Move the alias to the new version. Roll back by moving it back. Record the two steps in `NOTES.md`.
6. Stretch: use weighted alias routing (`routing_config`) to send 10% of traffic to the new version.

### Phase 6 — SCHEDULED JOB and OPERATIONS

1. Create the `housekeeping` function with its own role and log group.
2. Create an `aws_cloudwatch_event_rule` with `schedule_expression = "rate(1 hour)"` (or a cron expression to practice cron syntax).
3. Create `aws_cloudwatch_event_target` pointing to the function, and `aws_lambda_permission` for `events.amazonaws.com`.
4. Add a `aws_cloudwatch_metric_alarm` on the `jobs-dlq` `ApproximateNumberOfMessagesVisible > 0` metric. This is a common production alarm.
5. Adjust `memory_size` and compare duration and cost in CloudWatch (Lambda Power Tuning is an optional tool for this).

### Phase 7 — UPGRADE and DECOMMISSION

**Upgrade:**
- Change `runtime` to the next supported version of your language. Read the AWS deprecation notice first, then plan the change, then apply. Note which resource Terraform says it will update in place.
- Update the function's dependencies and re-zip.

**Decommission (order matters):**
1. Remove the `api.ajaydwivedi.in` record so clients stop calling the API.
2. Delete the event-source mapping and the schedule rule (stop new work entering).
3. Drain the `jobs` queue: confirm it is empty, and copy anything left in `jobs-dlq` to a file if you need it.
4. `terraform destroy`.
5. Verify in the console: no Lambda functions, no API, no queues, and log groups are gone (Terraform removes them if they were created in the config).

---

## 6. Expected deliverables

- Terraform code split as in §5 Phase 1, plus `src/` with the handlers.
- `NOTES.md` with:
  - Integration choice for `/jobs` (direct SQS vs Lambda) and why
  - Alias rollout and rollback steps and timings
  - Cold-start duration observed with and without VPC attachment
  - DLQ test results
  - Decommission order and confirmation output

---

## 7. Hints and placeholders

```hcl
variable "function_name"      { type = string, default = "items-api" }
variable "runtime"            { type = string, default = "python3.12" }
variable "memory_size"        { type = number, default = 256 }
variable "timeout_seconds"    { type = number, default = 10 }
variable "domain_name"        { type = string, default = "ajaydwivedi.in" }
variable "api_subdomain"      { type = string, default = "api" }
variable "db_secret_arn"      { type = string }             # from RDS/Aurora project
variable "private_subnet_ids" { type = list(string) }
variable "log_retention_days" { type = number, default = 14 }
```

Useful outputs: `api_invoke_url`, `function_arn`, `alias_arn`, `jobs_queue_url`, `dlq_url`.

---

## 8. Common pitfalls

- **Log group not managed**: Lambda creates `/aws/lambda/<name>` on first invoke. If Terraform creates it too, apply can fail with "already exists". Create it in Terraform first and reference it.
- **Cold starts in a VPC**: first request after idle is slow; measure it, don't guess.
- **`source_code_hash` missing**: Terraform does not detect code changes and skips the deploy.
- **API Gateway 500 with no logs**: the integration's role or the `aws_lambda_permission` is missing. Check the API Gateway access logs.
- **Custom domain not working**: the certificate must be in the same region as the API (regional), and the mapping must point to the correct stage.
- **Infinite retry loop**: no DLQ configured, so a bad message retries forever (and costs money).
- **Alias not updated**: API still on `$LATEST` or on the old version because the integration points at the function name, not the alias.

---

## 9. Stretch goals

- Replace the hand-written handlers with **Lambda container image** (ECR) and compare build and deploy workflow.
- Add **Lambda Layers** for shared dependencies and see how Terraform handles layer versions.
- Add an **API key or JWT authorizer** (Cognito user pool or an `aws_apigatewayv2_authorizer`).
- Use **Provisioned Concurrency** on the `live` alias and measure cold-start change.
- Write a `terraform test` file that checks the function has `architectures = ["arm64"]` and a DLQ attached.

---

## 10. Learning checklist

- [ ] Packaged code with `archive_file` and redeployed on change
- [ ] Managed the log group in Terraform
- [ ] Built an HTTP API with a custom domain `api.ajaydwivedi.in`
- [ ] Processed SQS messages with a DLQ and partial-batch failures
- [ ] Attached a function to the VPC and read a secret with least privilege
- [ ] Used versions and aliases for a safe rollout and rollback
- [ ] Ran a scheduled EventBridge job and a DLQ alarm
- [ ] Destroyed resources in order with nothing left behind
