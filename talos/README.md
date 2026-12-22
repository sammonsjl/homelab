# Talos

`patch.yaml` is shared; `lud.yaml` and `vm.yaml` are the two machines. Configs and kubeconfigs
are written to `~/.config/talos-lud/` or `~/.config/talos-lab/`, never into the repo.

## Rehearse in a VM

    ./rehearse.sh                        # needs libvirt, swtpm and the Secure Boot ISO
    ./restore.sh <backup directory>

Remove it: `sudo virsh destroy talos-lab; sudo virsh undefine talos-lab --remove-all-storage --nvram`

## Rebuild lud (erases its disk)

1. In the BIOS: put Secure Boot into setup mode and **clear the security chip** (a TPM owned by an
   earlier system refuses to seal the disk key).
2. Boot the Secure Boot ISO from the Talos factory, enroll the keys, and boot it again.
3. `./install-lud.sh <address shown>`. Pull the stick when it reboots. If it comes back in
   maintenance mode, apply `~/.config/talos-lud/controlplane.yaml` again with
   `talosctl apply-config --insecure`.
4. `VAULT_TOKEN_FILE=<file> ./vault-auth.py`, so the cluster can read Vault.
5. Mount the backups (below), then `CLUSTER=lud ./restore.sh /mnt/nas/backups/<newest>`

`install-lud.sh` reuses an existing `~/.config/talos-lud/`; move it away for new cluster keys.

## Backups

The `backup` CronJob in the `ghost` namespace writes to `/volume1/k8s-nfs-yojimbo/backups` on
the NAS at 03:00 and keeps 14. To read them from the laptop:

    sudo mount --mkdir -t nfs4 192.168.1.4:/volume1/k8s-nfs-yojimbo /mnt/nas

Run one now: `kubectl -n ghost create job --from=cronjob/backup backup-now`
