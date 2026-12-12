#!/bin/bash
# Attendre que Glances réponde, puis générer de l'activité pour que les graphiques
# CPU/réseau et le panneau conteneurs ne soient pas plats au moment de la capture.
for i in $(seq 1 30); do
  curl -sf http://localhost:61208/ >/dev/null && break
  sleep 2
done

docker exec web-frontend sh -c 'for i in $(seq 1 20); do wget -q -O /dev/null http://localhost/; done' 2>/dev/null || true
docker exec cache-redis sh -c 'redis-cli set demo ok >/dev/null; for i in $(seq 1 200); do redis-cli set "k$i" "v$i" >/dev/null; done' 2>/dev/null || true

# Un peu de charge CPU côté hôte pour que le graphique CPU de Glances ne soit pas vide
(yes >/dev/null &) ; sleep 6 ; pkill -f "^yes$" 2>/dev/null || true

sleep 3
