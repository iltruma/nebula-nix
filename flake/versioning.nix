# Catalogo centralizzato delle versioni Kubernetes/Flux2 + generazione YAML.
#
# Questa è l'unica fonte da modificare per immagini/chart Kubernetes e Flux2.
# Gli YAML committati in k8s/ sono generati dai template in templates/ e NON
# vanno modificati a mano. `nix run .#sync-k8s` li rigenera.
{ self, nixpkgs, ... }:

let
  system = "x86_64-linux";
  pkgs = nixpkgs.legacyPackages.${system};

  catalog = import ../versions.nix;

  # Commento anteposto a ogni YAML generato.
  header = "# File generato: modificare il template o versions.nix, non questo file.\n";

  # Mappa placeholder -> valore dal catalogo. I placeholder sostituiscono
  # SOLO la versione (tag immagine / versione chart); nome del repo e
  # registry restano nel template.
  placeholders = {
    "@IMAGE_BESZEL@" = catalog.k8s.images.beszel;
    "@IMAGE_HOMEPAGE@" = catalog.k8s.images.homepage;
    "@IMAGE_JELLYFIN@" = catalog.k8s.images.jellyfin;
    "@IMAGE_MATTERBRIDGE@" = catalog.k8s.images.matterbridge;
    "@PLUGIN_MATTERBRIDGE_MQTT_GATEWAY@" = catalog.k8s.plugins.matterbridgeMqttGateway;
    "@IMAGE_MOSQUITTO@" = catalog.k8s.images.mosquitto;
    "@IMAGE_BUSYBOX@" = catalog.k8s.images.busybox;
    "@IMAGE_QBITTORRENT@" = catalog.k8s.images.qbittorrent;
    "@CHART_TRAEFIK@" = catalog.k8s.charts.traefik;
    "@CHART_CERT_MANAGER@" = catalog.k8s.charts.certManager;
  };

  from = builtins.attrNames placeholders;
  to = builtins.attrValues placeholders;

  # template (relativo alla radice del repo) -> output generato.
  files = {
    "templates/k8s/apps/beszel/deployment.yaml" = "k8s/apps/beszel/deployment.yaml";
    "templates/k8s/apps/homepage/deployment.yaml" = "k8s/apps/homepage/deployment.yaml";
    "templates/k8s/apps/jellyfin/deployment.yaml" = "k8s/apps/jellyfin/deployment.yaml";
    "templates/k8s/apps/matterbridge/deployment.yaml" = "k8s/apps/matterbridge/deployment.yaml";
    "templates/k8s/apps/mosquitto/deployment.yaml" = "k8s/apps/mosquitto/deployment.yaml";
    "templates/k8s/apps/qbittorrent/deployment.yaml" = "k8s/apps/qbittorrent/deployment.yaml";
    "templates/k8s/infra/traefik/install/helmrelease.yaml" = "k8s/infra/traefik/install/helmrelease.yaml";
    "templates/k8s/infra/cert-manager/install/helmrelease.yaml" = "k8s/infra/cert-manager/install/helmrelease.yaml";
  };

  # Renderizza un template: sostituisce i placeholder, fallisce se ne resta
  # uno non risolto, antepone l'header.
  render = templateRel:
    let
      body = builtins.readFile (../. + "/${templateRel}");
      replaced = builtins.replaceStrings from to body;
    in
      if builtins.length (builtins.split "@[A-Z][A-Z0-9_]*@" replaced) > 1
      then throw "versions.nix: placeholder non risolto in ${templateRel}"
      else header + replaced;

  # Albero in store con gli otto YAML renderizzati, speculare a k8s/.
  generatedFiles = pkgs.runCommand "k8s-generated" { } (
    builtins.concatStringsSep "\n" (
      builtins.map (templateRel:
        let
          outRel = files.${templateRel};
          content = pkgs.writeText (baseNameOf outRel) (render templateRel);
        in ''
          mkdir -p "$out/${dirOf outRel}"
          cp ${content} "$out/${outRel}"
        ''
      ) (builtins.attrNames files)
    )
  );

  outputList = builtins.attrValues files;

  sync-k8s = pkgs.writeShellApplication {
    name = "sync-k8s";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      # Deve essere eseguito dalla radice del repository: lì vivono
      # versions.nix, flake.lock e gli YAML committati.
      if [ ! -f versions.nix ] || [ ! -f flake.lock ]; then
        echo "errore: eseguire 'nix run .#sync-k8s' dalla radice del repository" >&2
        exit 1
      fi
      gen=${generatedFiles}
      files=( ${builtins.concatStringsSep " " outputList} )
      for f in "''${files[@]}"; do
        if ! cmp -s "$gen/$f" "$f"; then
          install -m 0644 "$gen/$f" "$f"
          echo "aggiornato: $f"
        fi
      done
    '';
  };

  # --- report versioni -----------------------------------------------------

  lock = builtins.fromJSON (builtins.readFile ../flake.lock);

  directInputs = [ "nixpkgs" "nixpkgs-unstable" "sops-nix" "disko" "impermanence" ];

  shortRev = rev: builtins.substring 0 7 rev;

  inputLine = name:
    let
      n = lock.nodes.${name};
      locked = n.locked or { };
      owner = locked.owner or "";
      repo = locked.repo or name;
      rev = shortRev (locked.rev or "?");
      ref = n.original.ref or "default";
    in
      "  ${name}: ${owner}/${repo} @ ${ref} (${rev})";

  reportText = ''
    Input Nix diretti (flake.lock):
    ${builtins.concatStringsSep "\n" (map inputLine directInputs)}

    Catalogo versioni (versions.nix):
      k8s.images.beszel       = ${catalog.k8s.images.beszel}
      k8s.images.homepage     = ${catalog.k8s.images.homepage}
      k8s.images.jellyfin     = ${catalog.k8s.images.jellyfin}
      k8s.images.matterbridge = ${catalog.k8s.images.matterbridge}
      k8s.plugins.matterbridgeMqttGateway = ${catalog.k8s.plugins.matterbridgeMqttGateway}
      k8s.images.mosquitto    = ${catalog.k8s.images.mosquitto}
      k8s.images.busybox      = ${catalog.k8s.images.busybox}
      k8s.images.qbittorrent  = ${catalog.k8s.images.qbittorrent}
      k8s.charts.traefik      = ${catalog.k8s.charts.traefik}
      k8s.charts.certManager  = ${catalog.k8s.charts.certManager}
      flux2                   = ${catalog.flux2}
  '';

  versions = pkgs.writeShellApplication {
    name = "versions";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''cat ${pkgs.writeText "versions-report" reportText}'';
  };

  # --- check: rigenera e confronta con i file committati -------------------

  checkScript =
    let
      entries = builtins.map (templateRel:
        "${../. + "/${files.${templateRel}}"} ${generatedFiles}/${files.${templateRel}}"
      ) (builtins.attrNames files);
    in ''
      set -euo pipefail
      fail=0
      while read -r committed generated; do
        if ! cmp -s "$committed" "$generated"; then
          echo "YAML generato stale o modificato a mano: $generated" >&2
          diff -u "$committed" "$generated" >&2 || true
          fail=1
        fi
      done <<'EOF'
      ${builtins.concatStringsSep "\n" entries}
      EOF
      mkdir -p "$out"
      exit $fail
    '';

  k8s-generated = pkgs.runCommand "k8s-generated-check" { } checkScript;

in {
  apps.${system} = {
    sync-k8s = {
      type = "app";
      program = "${sync-k8s}/bin/sync-k8s";
    };
    versions = {
      type = "app";
      program = "${versions}/bin/versions";
    };
  };
  checks.${system}.k8s-generated = k8s-generated;
}
