#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

echo "========================================"
echo "  SERVERLESS TASK API - DEMO STARTUP"
echo "========================================"

# 1. Ensure Docker is available.
docker info >/dev/null

# 2. Create the persistent volume if missing.
docker volume create dynamodb-data >/dev/null

# 3. Create DynamoDB Local container if missing.
if ! docker container inspect dynamodb-local >/dev/null 2>&1; then
    echo "[1/5] Creating DynamoDB Local container..."

    docker run -d \
      --name dynamodb-local \
      -p 8000:8000 \
      -v dynamodb-data:/home/dynamodblocal/data \
      amazon/dynamodb-local:latest \
      -jar DynamoDBLocal.jar -sharedDb -dbPath ./data
else
    echo "[1/5] Reusing existing DynamoDB Local container..."
    docker start dynamodb-local >/dev/null 2>&1 || true
fi

# 4. Fix SQLite data directory permissions.
docker exec -u 0 dynamodb-local \
  chown -R 1000:1000 /home/dynamodblocal/data

docker restart dynamodb-local >/dev/null

echo "[2/5] Waiting for DynamoDB Local..."
for i in $(seq 1 30); do
    if AWS_ACCESS_KEY_ID=local \
       AWS_SECRET_ACCESS_KEY=local \
       AWS_EC2_METADATA_DISABLED=true \
       aws dynamodb list-tables \
         --endpoint-url http://127.0.0.1:8000 \
         --region us-east-1 \
         --no-cli-pager >/dev/null 2>&1; then
        break
    fi
    sleep 1
done

# 5. Create Docker network if missing and connect DynamoDB.
docker network inspect serverless-local >/dev/null 2>&1 \
  || docker network create serverless-local >/dev/null

docker network connect serverless-local dynamodb-local \
  >/dev/null 2>&1 || true

echo "[3/5] Checking Tasks table..."

export AWS_ACCESS_KEY_ID=local
export AWS_SECRET_ACCESS_KEY=local
export AWS_DEFAULT_REGION=us-east-1
export AWS_EC2_METADATA_DISABLED=true

if ! aws dynamodb describe-table \
    --table-name Tasks \
    --endpoint-url http://127.0.0.1:8000 \
    --region us-east-1 \
    --no-cli-pager >/dev/null 2>&1; then

    echo "Creating Tasks table..."

    aws dynamodb create-table \
      --table-name Tasks \
      --attribute-definitions AttributeName=id,AttributeType=S \
      --key-schema AttributeName=id,KeyType=HASH \
      --billing-mode PAY_PER_REQUEST \
      --endpoint-url http://127.0.0.1:8000 \
      --region us-east-1
fi

# 6. Build the local Lambda binary.
echo "[4/5] Building Go Lambda for x86_64..."

GOARCH=amd64 sam build \
  --template-file template.local.yaml \
  --build-dir .aws-sam/build-local

echo "[5/5] Starting SAM Local API..."

echo ""
echo "API endpoints:"
echo "POST http://127.0.0.1:3000/tasks"
echo "GET  http://127.0.0.1:3000/tasks"
echo "GET  http://127.0.0.1:3000/tasks/{id}"
echo ""
echo "Keep this terminal open during the demo."
echo ""

exec sam local start-api \
  --template .aws-sam/build-local/template.yaml \
  --docker-network serverless-local \
  --host 0.0.0.0
