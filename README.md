# TLS Configuration Comparison (Nginx, OpenSSL, Nmap)

I set up an HTTPS site on Nginx and tested it twice: once allowing only TLS 1.2 and 1.3, and once with the old TLS 1.0 and 1.1 switched back on. Then I checked what actually happens with OpenSSL, curl and Nmap.

This was done as one of my cybersecurity lab projects. Everything runs on one Kali Linux machine, nothing is exposed to the internet.

## Setup

| Thing | Value |
|---|---|
| OS | Kali Linux |
| Web server | Nginx |
| Test domain | `lab.local` (added to `/etc/hosts`, points to 127.0.0.1) |
| Ports | 80 (HTTP), 443 (HTTPS) |
| Certificate | Self-signed, RSA 2048, SHA-256, valid 1 year, SAN: `lab.local`, `localhost`, `127.0.0.1` |
| Tools | OpenSSL, curl, Nmap 7.991 |

The certificate was made like this:

```bash
sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/nginx/ssl/server.key -out /etc/nginx/ssl/server.crt \
  -subj "/CN=lab.local" \
  -addext "subjectAltName=DNS:lab.local,DNS:localhost,IP:127.0.0.1"
sudo chmod 600 /etc/nginx/ssl/server.key
```

The only line that really changes between the two configs is `ssl_protocols`:

```nginx
# secure
ssl_protocols TLSv1.2 TLSv1.3;

# insecure (temporary, for the experiment only)
ssl_protocols TLSv1 TLSv1.1 TLSv1.2 TLSv1.3;
```

For the insecure test I also bound Nginx to `127.0.0.1` only (`listen 127.0.0.1:443 ssl;`) so the weak setup could never be reached from outside the machine.

## What I did

1. Installed Nginx and generated the certificate.
2. Configured HTTPS and checked it with `curl -k`.
3. Ran a baseline Nmap scan on the secure config.
4. Backed up the config, then enabled TLS 1.0 and 1.1 and restarted Nginx.
5. Scanned and tested again with Nmap, `openssl s_client` and curl.
6. Restored the backup and repeated every test.

The commands I used to test each protocol:

```bash
nmap --script ssl-enum-ciphers -p 443 lab.local

for v in tls1 tls1_1 tls1_2 tls1_3; do
  echo "== $v =="
  openssl s_client -connect lab.local:443 -servername lab.local -$v \
    -cipher 'DEFAULT:@SECLEVEL=0' </dev/null 2>&1 | grep -E "Protocol|Cipher is|alert"
done

curl -kI https://lab.local
curl -vk --tlsv1.0 --tls-max 1.0 https://lab.local 2>&1 | grep -iE "alert|error|SSL connection"
```

## Results

| Test | Insecure config | Secure config |
|---|---|---|
| `ssl_protocols` | TLSv1 TLSv1.1 TLSv1.2 TLSv1.3 | TLSv1.2 TLSv1.3 |
| Nmap found | TLS 1.0, 1.1, 1.2, 1.3 | TLS 1.2, 1.3 |
| `s_client -tls1` | Worked, `ECDHE-RSA-AES256-SHA` | Rejected, alert 70, cipher `(NONE)` |
| `s_client -tls1_1` | Worked, `ECDHE-RSA-AES256-SHA` | Rejected, alert 70, cipher `(NONE)` |
| `s_client -tls1_2` | Worked, `ECDHE-RSA-AES256-GCM-SHA384` | Worked, same cipher |
| `s_client -tls1_3` | Worked, `TLS_AES_256_GCM_SHA384` | Worked, same cipher |
| curl forced to TLS 1.0 | Connected using TLSv1 | Failed, protocol version alert |
| `curl -kI https://lab.local` | 200 OK | 200 OK |
| Nmap "least strength" | A | A |

Full notes are in [`results/comparison.md`](results/comparison.md). Raw scan output is in `scans/` and the 13 screenshots are in `screenshots/`.

## Things I noticed

**Nmap gave TLS 1.0 an "A".** I expected a bad grade for the old protocols. It didn't happen, because that script grades the strength of each cipher, not how old the protocol is. The TLS 1.0 and 1.1 ciphers were fine on their own (AES-based), but both protocols are deprecated in RFC 8996. So a clean grade doesn't mean the setup is good. You have to read which protocol versions are listed.

**A failed test only means something if the test itself can succeed.** Newer OpenSSL builds can refuse old protocols on the client side. If my client had refused TLS 1.0 by itself, I'd have blamed the server for nothing. That's why I used `-cipher 'DEFAULT:@SECLEVEL=0'` in the tests, and why I checked the insecure config first to prove the client could connect over TLS 1.0 at all. It did.

**The error to look for is alert 70.** On the secure config, `Protocol: TLSv1` still prints in the s_client output, but that's only the version the client asked for. The proof that the server said no is `Cipher is (NONE)` together with `alert number 70` (protocol_version).

**The older protocols use older cipher modes.** In the insecure test, TLS 1.0 and 1.1 negotiated a CBC cipher (`-SHA`), while TLS 1.2 and 1.3 picked GCM. GCM is the authenticated mode used by modern TLS.

## Limits of this test

- It's a self-signed cert on localhost, so browsers would warn. I used `-k` in curl and did not test certificate trust.
- I only changed protocol versions. Cipher suite ordering, HSTS and OCSP stapling were not part of this project.
- Nmap's `ssl-enum-ciphers` is a quick check, not a full audit.

## Repo contents

```
configs/      Nginx config, secure and insecure versions
scans/        Raw Nmap and OpenSSL output
screenshots/  Terminal screenshots used in the report
results/      Comparison write-up
```

The private key is not in this repo, on purpose. To rebuild the lab, generate your own key with the OpenSSL command above.
