import base64
import json
import os

import boto3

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
    """POST /api/orders/cancel: 注文を取り消す。本文は {"id": "..."} である。"""
    # 関数 URL はどのメソッドでも関数を呼び出す。メソッドの確認は自分で行う。
    method = event["requestContext"]["http"]["method"]
    if method != "POST":
        return respond(405, {"error": "method not allowed"})

    # パスは操作名で固定のため、対象の ID は本文で受け取る。
    order_id = str(read_body(event).get("id", "")).strip()
    if not order_id:
        return respond(400, {"error": "id is required"})

    # ReturnValues で、消す前の内容を受け取る。なければ存在しなかったと分かる。
    deleted = table.delete_item(Key={"id": order_id}, ReturnValues="ALL_OLD")
    if "Attributes" not in deleted:
        return respond(404, {"error": "order not found"})
    return respond(200, {"cancelled": order_id})
