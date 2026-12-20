#!/usr/bin/env python3
"""Terraform external data source: print the floci-aws gateway IP on a VPC network.

Input (stdin, JSON): {"network": "floci-aws-vpc-4566-<region>-<vpc-id>",
                      "fallback_network": "floci_default"}   (fallback_network is optional)
Output (stdout, JSON): {"ip": "<address>", "container": "floci-aws", "network": "<network>"}

Floci creates one Docker network per VPC and attaches the floci-aws container to it.
The container's address on that network is the endpoint an EC2 instance in the VPC uses.

floci-aws is not always attached to the VPC network (it may only be on floci_default).
EC2 instances are also attached to floci_default, so the lookup falls back to that network.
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

    # Use the VPC network when floci-aws is on it; otherwise the fallback network.
    fallback = query.get("fallback_network", "")
    chosen = network if network in networks else fallback
    if not chosen or chosen not in networks:
        fail(f"container {CONTAINER} is not attached to network {network}"
             + (f" or fallback {fallback}" if fallback else "")
             + f"; attached: {', '.join(networks) or 'none'}")

    ip = networks[chosen].get("IPAddress", "")
    if not ip:
        fail(f"container {CONTAINER} has no IP on network {chosen} (is it running?)")

    print(json.dumps({"ip": ip, "container": CONTAINER, "network": chosen}))


if __name__ == "__main__":
    main()
