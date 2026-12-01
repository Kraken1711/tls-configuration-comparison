#!/bin/bash
# Run from the repo folder on Kali, with the SECURE config active.
# Copies your real config and saves the secure scan output into the repo.
set -e

sudo cp /etc/nginx/sites-available/tls-lab configs/tls-lab-secure.conf
sudo chown "$USER" configs/tls-lab-secure.conf

# insecure version = same file, with the protocol line swapped (not applied to Nginx)
sed 's/ssl_protocols .*/ssl_protocols TLSv1 TLSv1.1 TLSv1.2 TLSv1.3;/' \
  configs/tls-lab-secure.conf > configs/tls-lab-insecure.conf

nmap --script ssl-enum-ciphers -p 443 lab.local > scans/nmap-secure.txt

for v in tls1 tls1_1 tls1_2 tls1_3; do
  echo "== $v =="
  openssl s_client -connect lab.local:443 -servername lab.local -$v \
    -cipher 'DEFAULT:@SECLEVEL=0' </dev/null 2>&1 | grep -E "Protocol|Cipher is|alert"
done > scans/openssl-secure.txt

echo "Done. Check configs/ and scans/ before committing."
