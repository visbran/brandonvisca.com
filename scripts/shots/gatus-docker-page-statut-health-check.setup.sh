#!/bin/bash
# Pas de compte à créer : Gatus n'a pas d'écran de connexion.
# On laisse juste tourner les health checks quelques cycles pour peupler l'historique.
set -uo pipefail

for i in $(seq 1 30); do
  curl -sf -o /dev/null http://localhost:8080/ && break
  sleep 2
done

sleep 60
