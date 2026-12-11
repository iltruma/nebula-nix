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
  # Niente temporary address RFC4941 su enp1s0: con temporanea+stabile
  # sulla stessa interfaccia il kernel risponde dalla temporanea anche
  # quando il commissioner ha scelto la stabile -> tupla asimmetrica
  # droppata dal firewall stateful del MikroTik (PASE peer-unresponsive).
  networking.interfaces.enp1s0.tempAddress = "disabled";
  # Nessun indirizzo ULA statico su enp1s0: se Matterbridge annuncia una
  # ULA, il commissioner la sceglie come destinazione ma il kernel
  # risponde dalla GUA (source selection RFC 6724); la risposta, con
  # sorgente diversa dalla tupla originale, non e' "established" per il
  # firewall stateful del MikroTik e viene droppata => commissioning
  # PASE in timeout (peer-unresponsive). Usare solo SLAAC GUA da RA.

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
