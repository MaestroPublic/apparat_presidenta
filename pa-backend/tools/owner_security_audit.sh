#!/usr/bin/env bash
# Read-only owner audit for a Debian-family host. Prints a summary for review.
set +x
set -uo pipefail
export LC_ALL=C
export PATH=/usr/sbin:/usr/bin:/sbin:/bin:/usr/local/sbin:/usr/local/bin

if [[ $(id -u) != 0 ]]; then
    printf 'Run from an independent owner session with sudo.\n' >&2
    exit 1
fi

if [[ -r /etc/os-release ]]; then
    . /etc/os-release
    printf 'OS: %s\n' "${PRETTY_NAME:-unknown}"
fi
printf 'Kernel: %s\n' "$(uname -r)"
for service in ssh.service ssh.socket tailscaled.service k3s.service k3s-agent.service \
    nftables.service ufw.service firewalld.service apt-daily-upgrade.timer; do
    state=$(systemctl is-active "$service" 2>/dev/null || :)
    printf '%s: %s\n' "$service" "${state:-unknown}"
done

if command -v sshd >/dev/null; then
    if sshd -t >/dev/null 2>&1; then
        printf 'OpenSSH configuration: valid\n'
        sshd -T 2>/dev/null | awk '
            $1 ~ /^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication|allowtcpforwarding|allowagentforwarding|x11forwarding)$/ {
                printf "OpenSSH default %s: %s\n", $1, $2
            }'
    else
        printf 'OpenSSH configuration: validation failed. Review locally.\n'
    fi
fi

if command -v tailscale >/dev/null; then
    ssh=$(timeout 8 tailscale get ssh 2>/dev/null || :)
    case "$ssh" in
        true|false) printf 'Tailscale SSH enabled: %s\n' "$ssh" ;;
        *) printf 'Tailscale SSH enabled: could not verify\n' ;;
    esac
fi

if command -v ss >/dev/null; then
    ss -H -lntu | awk '
        {
            endpoint = $5; port = endpoint; sub(/^.*:/, "", port)
            if (port !~ /^(22|80|111|443|445|2049|5432|5678|6379|6443|8472|10250|51820|51821)$/) next
            if (endpoint ~ /^(\*|0\.0\.0\.0|\[::\]):[0-9]+$/) bind = "wildcard"
            else if (endpoint ~ /^(127\.[0-9.]+|\[::1\]):[0-9]+$/) bind = "loopback"
            else bind = "specific-address"
            printf "Listener: %s %s %s\n", $1, port, bind
        }' | sort -u
fi

if command -v nft >/dev/null && command -v python3 >/dev/null; then
    if ! nft -j list ruleset 2>/dev/null | python3 -c '
import collections
import json
import sys

chains = collections.Counter()
for row in json.load(sys.stdin)["nftables"]:
    chain = row.get("chain", {})
    if chain.get("hook") in {"input", "forward"} and chain.get("family") in {"ip", "ip6", "inet", "bridge"}:
        policy = chain.get("policy", "unset")
        if policy not in {"accept", "drop", "unset"}:
            policy = "other"
        chains[chain["family"], chain["hook"], policy] += 1
if not chains:
    print("nftables input/forward base chains: none found")
for (family, hook, policy), count in sorted(chains.items()):
    print(f"nftables {family} {hook} default {policy}: {count} base chain(s)")
' 2>/dev/null; then
        printf 'nftables input/forward policies: could not verify\n'
    fi
fi

for firewall in iptables ip6tables; do
    if command -v "$firewall" >/dev/null; then
        for chain in INPUT FORWARD; do
            "$firewall" -S "$chain" 2>/dev/null | awk -v firewall="$firewall" '
                $1 == "-P" && ($3 == "ACCEPT" || $3 == "DROP") {
                    printf "%s %s default: %s\n", firewall, $2, $3
                }'
        done
    fi
done

if command -v k3s >/dev/null; then
    k3s --version | awk 'NR == 1 {print "K3s version: " $3}'
    if systemctl is-active --quiet k3s.service; then
        if status=$(timeout 15 k3s secrets-encrypt status 2>/dev/null); then
            printf '%s\n' "$status" | awk '
                $1 == "Encryption" && $2 == "Status:" {state = $3; sub(/,$/, "", state); print "K3s encryption: " state; seen = 1}
                $1 == "Current" && $2 == "Rotation" && $3 == "Stage:" {print "K3s encryption rotation: " $4}
                tolower($0) ~ /server.*hash.*match/ {
                    if (tolower($0) ~ /mismatch|not match/) print "K3s encryption server hashes: mismatch"
                    else if (tolower($0) ~ /all.*match/) print "K3s encryption server hashes: match"
                }
                END {if (!seen) print "K3s encryption: status format unrecognized"}'
        else
            printf 'K3s encryption: could not verify\n'
        fi
        if command -v python3 >/dev/null; then
            timeout 15 k3s kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml --request-timeout=8s \
                get nodes -o json 2>/dev/null | python3 -c '
import json
import sys

nodes = json.load(sys.stdin)["items"]
roles = {"node-role.kubernetes.io/control-plane", "node-role.kubernetes.io/master"}
count = sum(bool(node["metadata"].get("labels", {}).keys() & roles) for node in nodes)
print(f"K3s nodes: {len(nodes)}, with control-plane labels: {count}")
' 2>/dev/null || printf 'K3s node count: could not verify\n'
        fi
    fi
fi

if command -v omv-confdbadm >/dev/null; then
    printf 'OpenMediaVault tooling: present\n'
    if command -v exportfs >/dev/null; then
        if exports=$(exportfs -s 2>/dev/null); then
            printf '%s\n' "$exports" | awk '
                NF == 0 {next}
                {entries++}
                /root_squash/ && !/no_root_squash/ {root_squash++}
                /no_root_squash/ {no_root_squash++}
                END {printf "NFS export entries: %d, root squashed: %d, no root squashing: %d\n", entries, root_squash, no_root_squash}'
        else
            printf 'NFS export settings: could not verify\n'
        fi
    fi
fi

printf '\nAdd owner-confirmed facts before sharing:\n'
printf '%s\n' 'Independent console or owner login tested (yes/no):' \
    'K3s datastore type (SQLite, embedded etcd, or external):' \
    'Last datastore and server-token backup (date, token backed up yes/no):' \
    'Last successful restore test (date or pending):' \
    'Router forwards for SSH, k3s, or storage (yes/no/unknown):' \
    'OMV archive backup and restore tested (yes/no/pending):'
