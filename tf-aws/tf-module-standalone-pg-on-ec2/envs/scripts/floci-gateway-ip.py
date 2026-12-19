#!/usr/bin/env python3
"""Terraform external data source: print the floci-aws gateway IP on a VPC network.

Input (stdin, JSON): {"network": "floci-aws-vpc-4566-<region>-<vpc-id>"}
Output (stdout, JSON): {"ip": "<address>", "container": "floci-aws", "network": "<network>"}

Floci creates one Docker network per VPC and attaches the floci-aws container to it.
The container's address on that network is the endpoint an EC2 instance in the VPC uses.
"""
import json
import subprocess
import sys

CONTAINER = "floci-aws"


def fail(message):
    print(message, file=sys.stderr)
    sys.exit(1)


def main():
    query = json.load(sys.stdin)
    network = query.get("network", "")
    if not network:
        fail("missing 'network' in query")

    proc = subprocess.run(["docker", "inspect", CONTAINER], capture_output=True, text=True)
    if proc.returncode != 0:
        fail(f"docker inspect {CONTAINER} failed: {proc.stderr.strip()}")

    networks = json.loads(proc.stdout)[0]["NetworkSettings"]["Networks"]
    if network not in networks:
        fail(f"container {CONTAINER} is not attached to network {network}; "
             f"attached: {', '.join(networks) or 'none'}")

    ip = networks[network].get("IPAddress", "")
    if not ip:
        fail(f"container {CONTAINER} has no IP on network {network} (is it running?)")

    print(json.dumps({"ip": ip, "container": CONTAINER, "network": network}))


if __name__ == "__main__":
    main()
