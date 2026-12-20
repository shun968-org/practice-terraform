import json
import os

import boto3
from boto3.dynamodb.conditions import Key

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
    """GET /api/orders/list: ログインしている利用者の注文の一覧を返す。"""
    # 関数 URL はどのメソッドでも関数を呼び出す。メソッドの確認は自分で行う。
    method = event["requestContext"]["http"]["method"]
    if method != "GET":
        return respond(405, {"error": "method not allowed"})

    # 認証: トークンを確かめる。関数 URL には入口の認証がないため、関数が行う。
    user_id = authenticate(event)
    if user_id is None:
        return respond(401, {"error": "unauthorized"})

    # 認可: 自分の user_id の注文だけを読む。ほかの利用者の注文は対象にならない。
    orders = table.query(KeyConditionExpression=Key("user_id").eq(user_id)).get("Items", [])
    orders.sort(key=lambda o: o.get("created_at", ""))
    return respond(200, {"orders": orders})
