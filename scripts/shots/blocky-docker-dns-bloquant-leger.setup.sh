#!/bin/bash
# Blocky n'a pas de compte ni d'interface web : on attend juste l'API REST,
# puis on génère des requêtes DNS (bloquées et autorisées) pour peupler
# /api/stats et /metrics, sinon les captures seraient vides.
set -e

for i in $(seq 1 30); do
  curl -sf http://localhost:4000/api/blocking/status >/dev/null && break
  sleep 2
done

docker exec blocky-client apk add --no-cache bind-tools >/dev/null

for domain in doubleclick.net adservice.exemple-demo.invalid ads.exemple-demo.invalid tracker.exemple-demo.invalid; do
  for i in 1 2 3 4; do
    docker exec blocky-client dig +short @blocky -p 53 "$domain" >/dev/null 2>&1 || true
  done
done

for domain in example.com wikipedia.org github.com debian.org; do
  for i in 1 2 3; do
    docker exec blocky-client dig +short @blocky -p 53 "$domain" >/dev/null 2>&1 || true
  done
done

sleep 3
