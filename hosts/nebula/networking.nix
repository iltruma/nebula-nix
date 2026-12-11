# nebula static IP, firewall, DNS
{ config, lib, pkgs, ... }:

{
  networking.hostName = "nebula";

  networking.useDHCP = false;
  networking.interfaces.enp1s0.ipv4.addresses = [
    {
      address = "10.0.40.2";
      prefixLength = 24;
    }
  ];
  # ULA per Matter (Google/Alexa): il MikroTik annuncia fd00:40::/64 sulla
  # VLAN 40 via RA (default route inclusa) e fd00:10::/64 sulla VLAN 10.
  networking.interfaces.enp1s0.ipv6.addresses = [
    {
      address = "fd00:40::2";
      prefixLength = 64;
    }
  ];

  networking.defaultGateway = "10.0.40.1";
  networking.nameservers = [
    "10.0.40.2"  # Technitium (LAN); k3s scarta il loopback 127.0.0.1 per i pod
  ];

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [
      22
      53
      80
      443
      6443
      445   # SMB (samba, share /mnt/media)
      6881  # peer BitTorrent (qBittorrent, hostPort)
      1883  # Mosquitto MQTT (Tasmota, VLAN IoT)
    ];
    allowedUDPPorts = [
      53
      6881 # peer BitTorrent/uTP (qBittorrent, hostPort)
      5353 # mDNS (Matter, stesso L2 dei controller)
      5540 # Matterbridge (commissioning/sessioni Matter)
    ];
  };

  networking.enableIPv6 = true;
}
