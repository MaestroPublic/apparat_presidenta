# Linux and PA security hardening

Keep a recovery session available and change one host or service at a time. The owner handles host firewall, SSH, k3s control plane, and OMV changes from an approved session. PA fixture operations use a short-lived namespace credential. Record what was checked, the effective settings, and the result of a fresh login or service check after each change. Keep host names, firewall exports, credentials, and live configuration in the owner’s private records.

## 1. Inventory and recovery

The owner can run `sudo bash pa-backend/tools/owner_security_audit.sh` from a reviewed checkout on each Debian host. It prints a summary without raw firewall rules, addresses, credentials, or backup locations. Add the owner-confirmed facts printed at the end. Use the detailed local checks below when preparing the maintenance change. A summarized firewall policy alone cannot establish reachability.

Run the following on each Debian host. Run the `sudo` lines from the owner's terminal. They inspect the current configuration. Keep their output local and share a summary without addresses or credentials. Check the actual ruleset even if the firewall service is inactive because k3s and Tailscale install runtime rules. [K3s networking requirements](https://docs.k3s.io/installation/requirements#inbound-rules-for-k3s-nodes) · [Tailscale netfilter modes](https://tailscale.com/docs/reference/netfilter-modes)

```bash
cat /etc/os-release
uname -r
systemctl is-active ssh.service ssh.socket tailscaled k3s k3s-agent
systemctl list-timers 'apt-daily*' --all
apt list --upgradable
sudo ss -lntup
sudo nft list ruleset
sudo iptables-save
sudo ip6tables-save
```

On a machine that runs an OpenSSH server, use `sudo sshd -t` to check its configuration. Use `sudo sshd -T -C user=OWNER_USER,addr=CLIENT_IP,laddr=SERVER_IP,lport=22` with the actual owner connection details to inspect the effective configuration, including `Match` blocks. On each k3s server, record `sudo k3s --version` and `sudo k3s secrets-encrypt status`. Identify the CNI, datastore, server count, node network, pod and service ranges, storage clients, and cluster endpoint. On the OMV host, check the intended export with `sudo exportfs -v` and verify its backing filesystem. Check router port forwards and tailscale access rules separately from local listeners. [Debian OpenSSH reference](https://manpages.debian.org/bookworm/openssh-server/sshd.8.en.html) · [K3s Secrets encryption](https://docs.k3s.io/security/secrets-encryption)

1. Verify console access or an independent owner login. Keep it open during any SSH, firewall, or Tailscale change.
2. Save protected copies of the active SSH, firewall, and k3s configuration before edits. Back up the datastore using the procedure for its actual mode. Back up the k3s server token separately because it protects bootstrap data needed during restore. Preserve the PA and n8n databases, n8n encryption key, and OMV data as described in the [restore runbook](runbook.md#backups-and-restore-rehearsal). [K3s backup and restore](https://docs.k3s.io/datastore/backup-restore) · [OMV FAQ](https://docs.openmediavault.org/en/latest/faq.html)
3. Rehearse restore on separate systems. Record the backup timestamp, age of recoverable data, restore duration, and successful checks for database access, n8n credential decryption, and archive checksums. Schedule disruptive work after recovery passes.

## 2. Host access and patching

1. Establish a named owner account with a tested key-based OpenSSH login if OpenSSH is needed. Save the effective settings before setting `PermitRootLogin no` and disabling password and keyboard-interactive authentication where policy permits. Validate syntax and the effective policy before reloading the SSH service. Test a second, fresh login before closing the previous session. If it fails, restore the saved configuration from the recovery session and revalidate. [Debian OpenSSH configuration](https://manpages.debian.org/bookworm/openssh-server/sshd_config.5.en.html)
2. For Tailscale SSH, grant TCP 22 only from approved identities to the designated host tag. Add a separate SSH rule for the named Linux account, with check mode for interactive access. Test the intended identity and an identity that should be denied, and review overlapping grants because they are additive. Keep the deployment account outside privileged groups. Test the owner fallback independently before restarting Tailscale or changing SSH interception. [Tailscale SSH](https://tailscale.com/docs/features/tailscale-ssh) · [Tailscale grants](https://tailscale.com/docs/features/access-control/grants/grants-explained)
3. Confirm usable security repositories and review available Debian updates using refreshed package lists in the maintenance window. Verify the actual automatic-upgrade configuration and logs before relying on its timer. Apply upgrades and necessary reboots one node at a time and verify k3s readiness, DNS, and storage after each. Coordinate reboots with cluster quorum and local volumes. [Debian periodic updates](https://wiki.debian.org/PeriodicUpdates)

## 3. Firewall and private services

Map each required flow to its source, destination, protocol, and interface before writing rules. Keep SSH and owner UIs on the approved administrative path. Restrict the k3s API on TCP 6443 to authorized administration and node paths. Limit TCP 10250 to required cluster peers. When the cluster uses Flannel VXLAN, limit UDP 8472 to trusted k3s node peers. Preserve any applicable datastore, Flannel WireGuard, DNS, and NFS flows. Verify both IPv4 and IPv6 and check the router for public forwards. [K3s inbound requirements](https://docs.k3s.io/installation/requirements#inbound-rules-for-k3s-nodes)

Validate candidate rules with the native tool before applying them. For a prepared nftables ruleset, `sudo nft --check --file /path/to/reviewed-rules.nft` checks syntax without applying it. Test an owner login, k3s node readiness, cross-node pod communication, private n8n-to-PA HTTP, DNS, and archive access after applying each host's rules. Use the console and previous rules if a dependency breaks. PA uses ClusterIP and an outbound Base44 bridge. Give n8n editor access through a protected admin path and use HTTPS with secure cookies when it is accessed across the network. [n8n security guidance](https://docs.n8n.io/hosting/securing/overview/) · [Tailscale firewall ports](https://tailscale.com/docs/reference/faq/firewall-ports)

## 4. Kubernetes and application controls

- The owner overlay requires Kubernetes Restricted Pod Security for PA. The fixture requires Baseline and reports Restricted findings. Before tightening fixture enforcement, verify the specific n8n, PostgreSQL, and Redis images with non-root settings and their writable paths and PVCs. Use server dry-runs and record warnings. Keep Kubernetes tokens disabled for application pods that do not call the API. [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- Give everyday monitoring a read-only, namespaced role. Keep Secret access, workload creation, pod execution, and port-forward privileges separate and time-bounded. Workload creation can indirectly grant access to a namespace's Secrets. Keep the k3s system-admin kubeconfig owner-only. Revoke the fixture credential and role binding when deployment work ends. Remove temporary Tailscale SSH rules and revoke any temporary enrolled device separately when access is no longer needed. [Kubernetes RBAC good practices](https://kubernetes.io/docs/concepts/security/rbac-good-practices/) · [K3s cluster access](https://docs.k3s.io/cluster-access) · [Tailscale auth keys](https://tailscale.com/docs/features/access-control/auth-keys#revoke-an-auth-key)
- Verify Secret encryption on every k3s server. If it needs enabling or rotation, follow the installed k3s version's maintenance procedure after backups and test restores. Serve short-lived, narrowly scoped credentials wherever the integration supports them. Keep migration and runtime database logins separate. Rotate one integration credential at a time, restart any workloads consuming it through environment variables, verify connectivity with the new value, then revoke the previous value. Preserve the n8n encryption key in protected backups. A key change needs a tested credential migration or restore procedure. [K3s Secrets encryption](https://docs.k3s.io/security/secrets-encryption)
- Enforce inbound policy for the verified n8n workload labels and test a denied source. Before adding owner egress policy, enumerate DNS, PostgreSQL, model, Firefox, provider, Base44, and Rocket.Chat destinations. Verify that the network controller enforces the policies. Apply least-privilege egress using approved network destinations or an egress proxy for external APIs that require DNS-based rules. Standard Kubernetes NetworkPolicy selects peers and CIDRs. [Kubernetes NetworkPolicy](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- Record immutable image digests for the node architecture. Scan the exact delivered image and keep a dependency inventory. Rebuild and repeat fixture checks after upgrades. Keep production Secrets and rendered owner overlays outside build contexts and release archives.

## 5. OpenMediaVault archive

Set up a dedicated export through OMV. Limit clients to the k3s nodes that can host PA, use root squashing, and verify the mapped UID/GID 10001 access with the actual client identity. Permit only those nodes through the storage firewall. Keep the OMV admin UI on the approved management path. Determine whether the chosen NFS transport and private network meet the owner's encryption requirements. Keep independent OMV data backups and recovery credentials, and restore them as part of the rehearsal. [OMV NFS](https://docs.openmediavault.org/en/latest/administration/services/nfs.html) · [Debian NFS export options](https://manpages.debian.org/bookworm/nfs-kernel-server/exports.5.en.html)

Verify directory permissions, create and read a test artifact, rename it atomically, compare SHA-256, and repeat the read after rescheduling PA to a second eligible node. Verify an unrelated client is denied. Retain the archive volume on PVC release and verify its contents from an independent backup before using it for owner research. [PA installation and recovery runbook](runbook.md)
