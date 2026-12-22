# 🏠 Homelab

One machine, `lud` (a Lenovo ThinkCentre M910q), running [Talos Linux](https://www.talos.dev) as a
single Kubernetes node, with everything on it deployed from this repo by Argo CD. It is for
learning, and it runs a real site, [neokube.net](https://neokube.net), so that backups, secrets
and upgrades have to be done properly.

## What runs

| Part | What |
|---|---|
| OS | Talos, installed with Secure Boot; disks encrypted with the TPM |
| Network | Cilium: CNI, kube-proxy replacement, LoadBalancer addresses, Gateway API |
| From home | Cilium Gateway on 192.168.1.201, Let's Encrypt wildcard certificate; DNS on Pi-hole |
| From outside | Cloudflare Tunnel, behind Cloudflare Access |
| Secrets | External Secrets, read from HashiCorp Vault on the NAS |
| Storage | Synology iSCSI for MySQL, NFS on the NAS for data directories, local-path for throwaway data; a nightly backup of the site |
| Site | Ghost and MySQL |

## Layout

| Path | What |
|---|---|
| `clusters/talos-lud/` | Argo CD's root Application and one Application per part |
| `clusters/talos-lab/` | The same for the rehearsal VM |
| `apps/ghost/` | The site: `base` plus one overlay per cluster |
| `infrastructure/talos/` | Everything else the clusters run |
| `talos/` | Installing, rebuilding and restoring ([README](talos/README.md)) |
| `docs/` | Lessons from the earlier OpenShift clusters; they describe code at the tag below |

The earlier setups (OpenShift, EKS Anywhere, Flux) are at the tag
[`pre-talos-main`](https://github.com/sammonsjl/homelab/tree/pre-talos-main) and on the branches
`eksa-lud` and `openshift-gitops`.
