#!/usr/bin/env python3
"""Let lud's External Secrets log in to Vault. Run once after lud is (re)built.

Needs a Vault token that may manage auth methods and policies, from VAULT_TOKEN or the
file named by VAULT_TOKEN_FILE, and a kubeconfig for lud (KUBECONFIG).
"""
import base64, json, os, subprocess, sys, time, urllib.error, urllib.request

VAULT = os.environ.get("VAULT_ADDR", "http://192.168.1.4:8200")
token = os.environ.get("VAULT_TOKEN") or open(os.environ["VAULT_TOKEN_FILE"]).read().strip()


def vault(method, path, body=None):
    req = urllib.request.Request(f"{VAULT}/v1/{path}", method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"X-Vault-Token": token})
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {path}: {e.code} {e.read().decode()[:300]}")


def kube(*args):
    return subprocess.run(["kubectl", *args], check=True, capture_output=True, text=True).stdout


for _ in range(60):  # Argo CD may still be creating the token Secret
    try:
        data = json.loads(kube("-n", "external-secrets", "get", "secret", "vault-token-reviewer", "-o", "json"))["data"]
        if "token" in data:
            break
    except subprocess.CalledProcessError:
        pass
    time.sleep(5)
else:
    sys.exit("no vault-token-reviewer token yet")
host = kube("config", "view", "--minify", "-o", "jsonpath={.clusters[0].cluster.server}")

if "kubernetes-lud/" not in vault("GET", "sys/auth")["data"]:
    vault("POST", "sys/auth/kubernetes-lud", {"type": "kubernetes", "description": "lud (Talos)"})
vault("POST", "auth/kubernetes-lud/config", {
    "kubernetes_host": host,
    "kubernetes_ca_cert": base64.b64decode(data["ca.crt"]).decode(),
    "token_reviewer_jwt": base64.b64decode(data["token"]).decode(),
})
# Only what lud uses. Add a path here when an app needs another secret.
vault("PUT", "sys/policies/acl/lud-eso", {"policy": "".join(
    f'path "secrets/{name}" {{ capabilities = ["read"] }}\n' for name in ("cloudflare", "synology", "pihole", "homepage", "minecraft", "grafana", "homelab-noc", "tailscale"))})
vault("POST", "auth/kubernetes-lud/role/external-secrets", {
    "bound_service_account_names": ["external-secrets"],
    "bound_service_account_namespaces": ["external-secrets"],
    "audience": host,
    "token_policies": ["lud-eso"],
    "token_ttl": 900,
})
print("Vault is ready for lud")
