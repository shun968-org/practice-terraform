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
    """DELETE /api/orders/{id}: 注文を削除する。"""
    # メソッドとパスの確認は API Gateway のルートが済ませている。
    # この関数には、route_key に合うリクエストだけが届く。
    # {id} の値は API Gateway がパスから取り出し、pathParameters に入れて渡す。
    order_id = (event.get("pathParameters") or {}).get("id", "")
    if not order_id:
        return respond(400, {"error": "id is required"})

    # ReturnValues で、消す前の内容を受け取る。なければ存在しなかったと分かる。
    deleted = table.delete_item(Key={"id": order_id}, ReturnValues="ALL_OLD")
    if "Attributes" not in deleted:
        return respond(404, {"error": "order not found"})
    return respond(200, {"deleted": order_id})
