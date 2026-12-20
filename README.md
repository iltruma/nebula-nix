# nebula-nix

Flake NixOS minimale per **nebula** (Dell Optiplex 3050): k3s + Technitium DNS +
Flux GitOps. Cartella di lavoro per la config di rete VLAN (hEX S MikroTik).

## Struttura

```
flake.nix            entry point (nixpkgs 26.11 + unstable per Technitium)
versions.nix         catalogo versioni Kubernetes/Flux2 (unica fonte manuale)
flake/versioning.nix render dei template + apps .#sync-k8s e .#versions
templates/k8s/       template dei nove YAML generati (placeholder @…@)
hosts/nebula/        tutta la config del server
  networking.nix     IP statico 10.0.40.2 (VLAN 40 dell'hEX S), firewall
  k3s.nix            k3s server + bootstrap manifests Flux + CoreDNS custom
  technitium.nix     DNS (split-horizon, blocklist)
  disko.nix          partizionamento ZFS dichiarativo (tank)
  hardware.nix       kernel, initrd, boot, hostId
  impermanence.nix   persistenza /persist
  beszel-agent.nix   monitoring host
  samba.nix          SMB (share /mnt/media, solo cosimo)
  backup.nix         rclone → R2 (in pausa, non importato)
  dns/               zona BIND lab.paroparo.it + blocklist (import manuale)
modules/             helper cross-host: common (utenti, SSH, sops), keys
secrets/             secret host cifrati SOPS + age (*.enc.yaml)
k8s/                 manifesti GitOps, sincronizzati da Flux (kustomization nebula)
.github/             CI (workflows/ci.yml) + dependabot.yml (aggiorna flake.lock)
renovate.json        aggiornamenti CI (azioni + kubeconform, vedi sotto)
```

## Versioni Kubernetes e Flux2

Le versioni di immagini/chart Kubernetes e Flux2 vivono in `versions.nix`,
l'unica fonte modificata a mano; `flake.lock` resta la fonte delle dipendenze
Nix. I nove YAML sotto sono **generati** dai template in `templates/k8s/` e
committati in `k8s/`: Flux continua a consumarli così come sono, senza
sostituzioni runtime.

| File generato | Template |
|---|---|
| `k8s/apps/beszel/deployment.yaml` | `templates/k8s/apps/beszel/deployment.yaml` |
| `k8s/apps/home-assistant/deployment.yaml` | `templates/k8s/apps/home-assistant/deployment.yaml` |
| `k8s/apps/homepage/deployment.yaml` | `templates/k8s/apps/homepage/deployment.yaml` |
| `k8s/apps/jellyfin/deployment.yaml` | `templates/k8s/apps/jellyfin/deployment.yaml` |
| `k8s/apps/matter-hub/deployment.yaml` | `templates/k8s/apps/matter-hub/deployment.yaml` |
| `k8s/apps/mosquitto/deployment.yaml` | `templates/k8s/apps/mosquitto/deployment.yaml` |
| `k8s/apps/qbittorrent/deployment.yaml` | `templates/k8s/apps/qbittorrent/deployment.yaml` |
| `k8s/infra/traefik/install/helmrelease.yaml` | `templates/k8s/infra/traefik/install/helmrelease.yaml` |
| `k8s/infra/cert-manager/install/helmrelease.yaml` | `templates/k8s/infra/cert-manager/install/helmrelease.yaml` |

I template sono copie esatte degli YAML, con i valori di versione sostituiti da
placeholder (`@IMAGE_BESZEL@`, `@CHART_TRAEFIK@`, …). Le modifiche strutturali
vanno nei template; gli altri YAML in `k8s/` restano modificabili direttamente.

Flusso di aggiornamento delle versioni:

1. Modifica `versions.nix` (immagini, chart o `flux2`).
2. Rigenera gli YAML dalla radice del repo: `nix run .#sync-k8s`.
3. Rivedi il report: `nix run .#versions` (versioni del catalogo + ref e
   revisione breve degli input Nix diretti).
4. Verifica: `nix flake check` — include il check `k8s-generated`, che fallisce
   se un YAML generato non corrisponde al template o resta un placeholder
   irrisolto.
5. Diff, commit e push dell'utente.
6. Per immagini e chart Kubernetes, il push su `main` avvia la riconciliazione
   Flux (~10 min). Per `flux2`, sincronizza il repository su nebula ed esegui il
   rebuild manuale: quel chart è installato da NixOS, non riconciliato da Flux.

Le PR di Dependabot e Renovate non hanno merge automatico: le mergi tu. Gli
aggiornamenti del catalogo seguono invece il flusso manuale appena descritto.
Il push o il merge su `main` di modifiche a `k8s/` è un deploy; il merge di una
PR su `flake.lock` **non** applica nulla, il rebuild resta manuale.

### Chi aggiorna cosa

| Superficie | Strumento | Config |
|---|---|---|
| `flake.lock` (nixpkgs, unstable, sops-nix, disko, impermanence) | Dependabot | `.github/dependabot.yml` |
| azioni CI e `KUBECONFORM_VERSION` (`.github/workflows/ci.yml`) | Renovate | `renovate.json` |
| immagini/chart Kubernetes e Flux2 (`versions.nix`) | manuale | — |

Dependabot funziona da solo, appena il file è su `main`. Renovate invece va
installato una volta come app hosted sul repo (`https://github.com/apps/renovate`,
*only select repositories* → `iltruma/nebula-nix`): senza l'app il file
`renovate.json` non produce nulla.

Perché due strumenti e non uno: la lock Nix va rigenerata col binario `nix`, che
Renovate non ha, quindi resta a Dependabot; Renovate copre solo le superfici CI
(azioni GitHub e kubeconform). Da qui anche `"nix": { "enabled": false }` in
`renovate.json`: il manager nix di Renovate è in beta e quindi spento, ma se un
giorno diventasse attivo di default proverebbe a toccare la lock senza
riuscirci. Nessun bot tocca `versions.nix`, i template o gli YAML generati.

Quando: Renovate apre le PR lunedì mattina (`schedule` in `renovate.json`),
Dependabot secondo la propria coda settimanale. Per forzare una run:
*Insights → Dependency graph → Dependabot → Check for updates* per Dependabot,
la casella in fondo alla issue *Dependency Dashboard* per Renovate.

Restano manuali: il cambio canale in `flake.nix` (es. `nixos-26.11` →
`nixos-27.05`), che nessuno dei due propone, e il rebuild su nebula.

## Comandi

```bash
# verifica
nix flake check

# rebuild (SU nebula, da sessione SSH):
sudo nixos-rebuild switch --flake ~/nebula-nix#nebula
```

## Regole operative

- Il rebuild di nebula va eseguito in sessione SSH sul server, non da remoto
  via `--target-host`
- Secret: mai plaintext in repo — `sops` (`.sops.yaml`, chiave age in
  `/persist/sops/age/keys.txt` su nebula)
- Commit: `<tipo>(<scope>): <descrizione>` in italiano (nix/k8s/ci/docs)
- Il cluster k8s sincronizza da `k8s/` (Flux, ~10 min); il deploy key GitHub
  è in `secrets/flux-git-auth.enc.yaml`
