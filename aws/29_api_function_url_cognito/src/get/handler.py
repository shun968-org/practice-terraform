import json
import os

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


def handler(event, context):
    """GET /api/orders/get?id=...: ログインしている利用者の注文を 1 件返す。"""
    # 関数 URL はどのメソッドでも関数を呼び出す。メソッドの確認は自分で行う。
    method = event["requestContext"]["http"]["method"]
    if method != "GET":
        return respond(405, {"error": "method not allowed"})

    # 認証: トークンを確かめる。関数 URL には入口の認証がないため、関数が行う。
    user_id = authenticate(event)
    if user_id is None:
        return respond(401, {"error": "unauthorized"})

    order_id = (event.get("queryStringParameters") or {}).get("id", "")
    if not order_id:
        return respond(400, {"error": "id is required"})

    # 認可: キーに自分の user_id を含める。他人の注文の ID を指定しても見つからない。
    order = table.get_item(Key={"user_id": user_id, "id": order_id}).get("Item")
    if order is None:
        return respond(404, {"error": "order not found"})
    return respond(200, order)
