# Forgejo HaNix application

This repository packages Forgejo as an independent registry application. It
uses the NixOS Forgejo module and a pinned package, stores repositories and
attachments under the declared ZFS-backed fleet path, and connects to the
separately managed PostgreSQL app using a SOPS-provided password file.

HaNix owns both `forgejo.service` and `forgejo-secrets.service`; neither starts
from a boot target. Caddy publishes the HTTP endpoint from the live scheduler
owner. Git SSH is enabled on a private listener for the later ingress test.
