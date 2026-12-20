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
    """GET /api/orders/list: 注文の一覧を返す。"""
    # 関数 URL はどのメソッドでも関数を呼び出す。メソッドの確認は自分で行う。
    method = event["requestContext"]["http"]["method"]
    if method != "GET":
        return respond(405, {"error": "method not allowed"})

    # Scan はテーブル全体を読む。件数が少ない演習用の実装である。
    orders = table.scan().get("Items", [])
    orders.sort(key=lambda o: o.get("created_at", ""))
    return respond(200, {"orders": orders})
