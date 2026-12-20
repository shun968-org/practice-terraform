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


def handler(event, context):
    """GET /api/orders/get?id=...: 注文を 1 件返す。"""
    # 関数 URL はどのメソッドでも関数を呼び出す。メソッドの確認は自分で行う。
    method = event["requestContext"]["http"]["method"]
    if method != "GET":
        return respond(405, {"error": "method not allowed"})

    # パスは操作名で固定のため、対象の ID はクエリ文字列で受け取る。
    order_id = (event.get("queryStringParameters") or {}).get("id", "")
    if not order_id:
        return respond(400, {"error": "id is required"})

    order = table.get_item(Key={"id": order_id}).get("Item")
    if order is None:
        return respond(404, {"error": "order not found"})
    return respond(200, order)
