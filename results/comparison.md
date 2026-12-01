# Results: secure vs insecure TLS configuration

Date of testing: 30 Nov 2026, Kali Linux, Nginx on 127.0.0.1, domain `lab.local`.

## Protocol support

| Protocol | Insecure config | Secure config |
|---|---|---|
| TLS 1.0 | Accepted | Rejected |
| TLS 1.1 | Accepted | Rejected |
| TLS 1.2 | Accepted | Accepted |
| TLS 1.3 | Accepted | Accepted |

## Negotiated ciphers (openssl s_client)

| Protocol | Insecure config | Secure config |
|---|---|---|
| TLS 1.0 | ECDHE-RSA-AES256-SHA | none (alert 70) |
| TLS 1.1 | ECDHE-RSA-AES256-SHA | none (alert 70) |
| TLS 1.2 | ECDHE-RSA-AES256-GCM-SHA384 | ECDHE-RSA-AES256-GCM-SHA384 |
| TLS 1.3 | TLS_AES_256_GCM_SHA384 | TLS_AES_256_GCM_SHA384 |

## curl

| Command | Insecure | Secure |
|---|---|---|
| `curl -vk --tlsv1.0 --tls-max 1.0 https://lab.local` | `SSL connection using TLSv1 / ECDHE-RSA-AES256-SHA` | `TLS alert, protocol version`, curl error 35 |
| `curl -kI https://lab.local` | not recorded | `HTTP/1.1 200 OK`, `Server: nginx` |

## Nmap (`--script ssl-enum-ciphers -p 443`)

| | Insecure | Secure |
|---|---|---|
| Port 443 | open | open |
| Protocols listed | TLSv1.0, 1.1, 1.2, 1.3 | TLSv1.2, 1.3 |
| TLS 1.3 key exchange shown | X25519MLKEM768 | X25519MLKEM768 |
| Least strength | A | A |

## Conclusion

Restricting `ssl_protocols` to TLS 1.2 and 1.3 removed the deprecated protocols without breaking normal HTTPS access. The Nmap grade didn't change, so the grade alone can't be used to judge whether a server is configured well. The protocol list has to be checked as well.

## Screenshots

| File | What it shows |
|---|---|
| `01-nginx-status.png` | Nginx running |
| `02-certificate-generation.png` | Self-signed certificate and key created |
| `03-certificate-details.png` | `openssl x509 -text` output, SAN and validity |
| `04-secure-ssl-protocols.png` | `ssl_protocols TLSv1.2 TLSv1.3` in the active config |
| `05-nmap-secure.png` | Nmap on the secure config, TLS 1.2 and 1.3 only |
| `06-secure-tls1-rejected.png` | `s_client -tls1` rejected, alert 70 |
| `07-secure-tls12-works.png` | `s_client -tls1_2` works on the secure config |
| `08-insecure-ports-and-handshake.png` | Nginx on 127.0.0.1 and a TLS 1.0 handshake |
| `09-nmap-insecure.png` | Nmap on the insecure config, TLS 1.0 and 1.1 listed |
| `10-insecure-protocol-loop.png` | All four protocols accepted |
| `11-insecure-curl-tls10.png` | curl connects using TLSv1 |
| `12-restored-nmap.png` | Config restored, Nmap shows TLS 1.2 and 1.3 only |
| `13-restored-loop-and-curl.png` | TLS 1.0/1.1 rejected, 200 OK, curl TLS 1.0 fails |
