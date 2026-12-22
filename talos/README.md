# Talos on lud: rehearsal

    ./rehearse.sh                      # VM with Talos, Cilium, Argo CD (needs libvirt)
    ./restore.sh <backup directory>    # load neokube.net

Kubeconfig and talosconfig: `~/.config/talos-lab/`. Site: http://192.168.122.200/

Remove the VM: `sudo virsh destroy talos-lab; sudo virsh undefine talos-lab --remove-all-storage --nvram`

Not rehearsed: Cloudflare tunnel, Let's Encrypt, Gateway API, Sealed Secrets, backups,
monitoring, Minecraft, and anything specific to lud's hardware (disk, network card, static address).
