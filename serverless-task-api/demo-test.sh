#!/usr/bin/env bash
set -euo pipefail

API="http://127.0.0.1:3000"

echo "========================================"
echo "  SERVERLESS TASK API - LIVE DEMO"
echo "========================================"

echo ""
echo "1. CREATE TASK - POST /tasks"

RESPONSE=$(curl -fsS -X POST "$API/tasks" \
  -H "Content-Type: application/json" \
  -d '{
    "title": "Live Serverless Demo",
    "status": "pending"
  }')

echo "$RESPONSE"

TASK_ID=$(echo "$RESPONSE" | python3 -c \
  'import json,sys; print(json.load(sys.stdin)["id"])')

echo ""
echo "Created Task ID: $TASK_ID"

echo ""
echo "2. GET TASK BY ID"

curl -fsS "$API/tasks/$TASK_ID"
echo ""

echo ""
echo "3. GET ALL TASKS"

curl -fsS "$API/tasks"
echo ""

echo ""
echo "4. VERIFY DIRECTLY IN DYNAMODB"

AWS_ACCESS_KEY_ID=local \
AWS_SECRET_ACCESS_KEY=local \
AWS_EC2_METADATA_DISABLED=true \
aws dynamodb scan \
  --table-name Tasks \
  --endpoint-url http://127.0.0.1:8000 \
  --region us-east-1

echo ""
echo "========================================"
echo "  DEMO COMPLETED SUCCESSFULLY"
echo "========================================"
