{
  services.homelab = {
    fluxer.enable = true;
  };

  services.fluxer = {
    # shamshel runs in Hetzner Nuremberg (nbg1).
    livekit.defaultRegion = {
      id = "de-nuremberg";
      name = "DE Nuremberg";
      emoji = "🇩🇪";
      latitude = 49.4521;
      longitude = 11.0767;
    };

    # Store Fluxer attachments in Cloudflare R2 instead of running SeaweedFS on
    # the VPS. Keep publicEndpoint unset so browsers continue fetching through
    # Fluxer's media proxy (/media/*) and buckets stay private.
    s3 = {
      seaweedfs.enable = false;
      endpoint = "https://04de66ad96a4d9db030547f44899566f.r2.cloudflarestorage.com";
      region = "auto";
      accessKeyId = "eda0c30aac42be01837735ba4caa77ab";
    };
  };
}
