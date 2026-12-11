{
  k8s = {
    images = {
      beszel = "0.21.2";
      homepage = "v2.9.1";
      jellyfin = "12.4";
      matterbridge = "3.11.7";
      mosquitto = "2.0.23";
      busybox = "1.38.0";
      qbittorrent = "5.3.1-1";
    };
    plugins = {
      matterbridgeMqttGateway = "1.0.42";
    };
    charts = {
      traefik = "43.0.1";
      certManager = "v1.21.3";
    };
  };
  flux2 = "2.20.0";
}
