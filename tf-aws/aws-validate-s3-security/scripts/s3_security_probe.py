#!/usr/bin/env python3
"""Read-only S3 security probe for the Terraform `external` data source.

Input  (stdin):  {"bucket": "<name>", "region": "<region>"}
Output (stdout): flat JSON object whose values are all strings.

Only `aws s3api get-*` calls are made; nothing is changed.
"""
import json
import subprocess
import sys

ALL_USERS = "http://acs.amazonaws.com/groups/global/AllUsers"
AUTH_USERS = "http://acs.amazonaws.com/groups/global/AuthenticatedUsers"


def aws_get(args, region, missing_codes=()):
    """Run an aws s3api get-* call. Return parsed JSON, or None if the config is simply absent."""
    cmd = ["aws", "s3api", *args, "--region", region, "--output", "json"]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode == 0:
        return json.loads(proc.stdout) if proc.stdout.strip() else {}
    if any(code in proc.stderr for code in missing_codes):
        return None
    sys.exit(f"aws s3api {args[0]} failed: {proc.stderr.strip()}")


def is_public_principal(principal):
    if principal == "*":
        return True
    return isinstance(principal, dict) and principal.get("AWS") in ("*", ["*"])


def main():
    query = json.load(sys.stdin)
    bucket, region = query["bucket"], query["region"]
    args = lambda *a: [*a, "--bucket", bucket]  # noqa: E731

    # Block Public Access (account-level settings are NOT read here, bucket-level only)
    pab = aws_get(args("get-public-access-block"), region,
                  ["NoSuchPublicAccessBlockConfiguration"]) or {}
    pab_cfg = pab.get("PublicAccessBlockConfiguration", {})
    pab_all = all(pab_cfg.get(k) is True for k in (
        "BlockPublicAcls", "IgnorePublicAcls", "BlockPublicPolicy", "RestrictPublicBuckets"))

    # AWS's own verdict on whether the bucket policy makes the bucket public
    status = aws_get(args("get-bucket-policy-status"), region, ["NoSuchBucketPolicy"])
    policy_is_public = bool(status and status["PolicyStatus"]["IsPublic"])

    # Bucket policy: count Allow statements for everyone with no Condition
    policy_resp = aws_get(args("get-bucket-policy"), region, ["NoSuchBucketPolicy"])
    public_statements = 0
    has_policy = False
    if policy_resp:
        has_policy = True
        doc = json.loads(policy_resp["Policy"])
        stmts = doc.get("Statement", [])
        if isinstance(stmts, dict):
            stmts = [stmts]
        for s in stmts:
            if s.get("Effect") == "Allow" and is_public_principal(s.get("Principal")) \
                    and "Condition" not in s:
                public_statements += 1

    # ACL grants to the public groups
    acl = aws_get(args("get-bucket-acl"), region) or {}
    public_acl = sum(1 for g in acl.get("Grants", [])
                     if g.get("Grantee", {}).get("URI") in (ALL_USERS, AUTH_USERS))

    # Default encryption
    enc = aws_get(args("get-bucket-encryption"), region,
                  ["ServerSideEncryptionConfigurationNotFoundError"])
    algo = "none"
    if enc:
        rules = enc["ServerSideEncryptionConfiguration"]["Rules"]
        algo = rules[0]["ApplyServerSideEncryptionByDefault"]["SSEAlgorithm"]

    # Object ownership (BucketOwnerEnforced = ACLs disabled)
    own = aws_get(args("get-bucket-ownership-controls"), region,
                  ["OwnershipControlsNotFoundError"])
    ownership = "none"
    if own and own.get("OwnershipControls", {}).get("Rules"):
        ownership = own["OwnershipControls"]["Rules"][0]["ObjectOwnership"]

    # Versioning and access logging
    ver = aws_get(args("get-bucket-versioning"), region) or {}
    versioning = ver.get("Status", "Disabled")
    log = aws_get(args("get-bucket-logging"), region) or {}
    logging_on = "LoggingEnabled" in log

    result = {
        "pab_all_blocked": str(pab_all).lower(),
        "policy_is_public": str(policy_is_public).lower(),
        "has_policy": str(has_policy).lower(),
        "public_policy_statements": str(public_statements),
        "public_acl_grants": str(public_acl),
        "encryption": algo,
        "ownership": ownership,
        "versioning": versioning,
        "access_logging": str(logging_on).lower(),
    }
    json.dump(result, sys.stdout)


if __name__ == "__main__":
    main()
