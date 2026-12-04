{
  k8s = {
    images = {
      beszel = "0.21.2";
      homepage = "v2.8.0";
      jellyfin = "12.4";
      busybox = "1.38";
      qbittorrent = "5.3.0-2";
    };
    charts = {
      traefik = "42.0.0";
      certManager = "v1.21.2";
    };
  };
  flux2 = "2.20.0";
}
