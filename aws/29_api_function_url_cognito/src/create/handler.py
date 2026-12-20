import base64
import json
import os
import uuid
from datetime import datetime, timezone

import boto3

from auth import authenticate

# テーブルは関数の外で用意する。同じ実行環境が再利用されるあいだ使い回される。
table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])


def respond(status, body):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body, ensure_ascii=False),
    }


def read_body(event):
    """リクエストの本文を JSON として読む。読めなければ空の dict を返す。"""
    raw = event.get("body") or ""
    if event.get("isBase64Encoded"):
        raw = base64.b64decode(raw).decode("utf-8")
    try:
        data = json.loads(raw)
    except ValueError:
        return {}
    return data if isinstance(data, dict) else {}


def handler(event, context):
    """POST /api/orders/create: 注文を登録する。本文は {"item": "..."} である。"""
    # 関数 URL はどのメソッドでも関数を呼び出す。メソッドの確認は自分で行う。
    method = event["requestContext"]["http"]["method"]
    if method != "POST":
        return respond(405, {"error": "method not allowed"})

    # 認証: トークンを確かめる。関数 URL には入口の認証がないため、関数が行う。
    user_id = authenticate(event)
    if user_id is None:
        return respond(401, {"error": "unauthorized"})

    item = str(read_body(event).get("item", "")).strip()
    if not item:
        return respond(400, {"error": "item is required"})

    # 認可: 持ち主は、本文ではなくトークンから決める。
    # 本文で user_id を受け取ると、他人の名義で登録できてしまう。
    order = {
        "user_id": user_id,
        "id": uuid.uuid4().hex[:8],
        "item": item,
        "created_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
    }
    table.put_item(Item=order)
    return respond(201, order)
