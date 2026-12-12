# Add a private hostname on adam

Use the full hostname in both DNS settings. The example uses `t3.zekurio.me`.

1. Keep the Caddy virtual host private. The AdGuard Home wildcard on Flint
   already sends LAN clients to `10.0.30.2`.
2. In [AdGuard Home](http://10.0.0.1:3000/#custom_rules), copy the rule
   below and replace `t3` with the new name.

   ```text
   |t3.zekurio.me^$client=100.64.0.0/10,dnsrewrite=NOERROR;A;100.77.212.45
   ```

3. In [Tailscale DNS](https://login.tailscale.com/admin/dns), add Flint
   (`100.107.245.33`) as a custom nameserver restricted to the full hostname.
   Leave global DNS override off. Connected clients use the restricted
   resolver even at home.
4. From home, query both paths. Expect `10.0.30.2` first and
   `100.77.212.45` second.

   ```bash
   dig +short @10.0.0.1 t3.zekurio.me
   dig +short @100.107.245.33 t3.zekurio.me
   ```

## If the tailnet query returns the LAN address

If AdGuard logs the second query as `127.0.0.1`, check Flint's LuCI port
forward `Tailnet DNS to AdGuard`. Redirect TCP and UDP from zone
`tailscale0` addressed to `100.107.245.33:53` to local port `3053`.
Keep subnet route acceptance off on home clients to avoid routing
adam's LAN address back through Flint's tunnel.
