{ config, lib, pkgs, ... }:

let
  versions = import ../../versions.nix;
in
{
  # Gladys è fuori da k3s: il supervisore delle integrazioni esterne usa
  # l'API Docker, non containerd/CRI. Docker resta quindi solo per Gladys e
  # per i container delle sue integrazioni; il resto del server è su k3s.
  virtualisation.docker.enable = true;

  virtualisation.oci-containers = {
    backend = "docker";
    containers.gladys = {
      image = "gladysassistant/gladys:${versions.host.images.gladys}";
      environment = {
        NODE_ENV = "production";
        SERVER_PORT = "8081";
        SQLITE_FILE_PATH = "/var/lib/gladysassistant/gladys-production.db";
        TZ = "Europe/Rome";
      };
      volumes = [
        "/var/lib/gladysassistant:/var/lib/gladysassistant"
        "/var/run/docker.sock:/var/run/docker.sock"
      ];
      extraOptions = [
        "--network=host"
        "--cgroupns=host"
      ];
    };
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/gladysassistant 0755 root root -"
  ];

  networking.firewall.extraCommands = ''
    # Gladys gira in --network=host e il supervisore crea la rete bridge
    # gladys-integrations (172.30.0.0/24): i container delle integrazioni
    # devono raggiungere la host API su 8081 attraverso il bridge.
    iptables -w -A nixos-fw -i br-+ -p tcp --dport 8081 -j nixos-fw-accept
  '';
}
