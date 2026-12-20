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
    """GET /api/orders: 注文の一覧を返す。"""
    # メソッドとパスの確認は API Gateway のルートが済ませている。
    # この関数には、route_key に合うリクエストだけが届く。
    # Scan はテーブル全体を読む。件数が少ない演習用の実装である。
    orders = table.scan().get("Items", [])
    orders.sort(key=lambda o: o.get("created_at", ""))
    return respond(200, {"orders": orders})
