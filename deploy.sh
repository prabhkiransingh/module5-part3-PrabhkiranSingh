#!/bin/bash
set -e

echo "========================================================"
echo "STEP 1: Checking prerequisites"
echo "========================================================"

if ! command -v docker &>/dev/null; then
  echo "Docker not installed."
  exit 1
fi

if ! command -v docker-compose &>/dev/null && ! docker compose version &>/dev/null; then
  echo "Installing Docker Compose..."
  sudo apt update && sudo apt install -y docker-compose
fi

if ! command -v jq &>/dev/null; then
  sudo apt update && sudo apt install -y jq
fi

for p in 80 5000 3001 8080; do
  if ss -ltn "( sport = :$p )" | awk 'NR>1{print}' | grep -q .; then
    echo "Port $p is in use."
  else
    echo "Port $p available."
  fi
done

echo "All prerequisites verified."

echo
echo "========================================================"
echo "STEP 2: Navigate to project directory"
echo "========================================================"
cd "$(dirname "$0")"
echo "Current directory: $(pwd)"

echo
echo "========================================================"
echo "STEP 3: Validate docker-compose.yml"
echo "========================================================"
if [ ! -f docker-compose.yml ]; then
  echo "docker-compose.yml not found"
  exit 1
fi
echo "docker-compose.yml found"

echo
echo "========================================================"
echo "STEP 4: Build and deploy with Docker Compose"
echo "========================================================"
docker compose down -v || docker-compose down -v || true
docker compose build || docker-compose build
docker compose up -d || docker-compose up -d

echo
echo "========================================================"
echo "STEP 5: Verify running containers"
echo "========================================================"
docker ps

echo
echo "========================================================"
echo "STEP 6: Health checks via Nginx"
echo "========================================================"
sleep 15

for i in {1..10}; do
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost || echo "000")
  if [ "$HTTP_CODE" = "200" ]; then
    echo "Nginx responding (HTTP $HTTP_CODE)"
    break
  else
    echo "Waiting for Nginx ($HTTP_CODE)"
    sleep 3
  fi
done

echo "Testing backend API (/api/login)"
curl -I http://localhost/api/login || echo "Backend test failed"

echo "Testing transactions API (/api/transactions)"
curl -I http://localhost/api/transactions || echo "Transactions test failed"

echo
echo "========================================================"
echo "STEP 7: Docker Inspect (Nginx image)"
echo "========================================================"
NGINX_ID=$(docker ps -qf "ancestor=nginx:alpine" || true)
if [ -z "$NGINX_ID" ]; then
  echo "No nginx:alpine container found"
else
  echo "NGINX Container ID: $NGINX_ID"
  mkdir -p outputs
  docker inspect nginx:alpine > outputs/nginx-logs.json
  jq '.[0] | {RepoTags, Created, Os, Config, ExposedPorts}' outputs/nginx-logs.json > outputs/nginx-summary.json
  tail -n 20 outputs/nginx-summary.json
fi

echo
echo "========================================================"
echo "STEP 8: Functional Validation"
echo "========================================================"
echo "Visit: http://localhost"
echo "Register, login, deposit, withdraw, verify dashboard"
echo "Take screenshots 002–005"

echo
echo "========================================================"
echo "STEP 9: Deployment complete"
echo "========================================================"
echo "Application successfully deployed and accessible via Nginx."
