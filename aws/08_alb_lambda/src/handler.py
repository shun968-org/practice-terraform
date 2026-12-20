import json
import os

import boto3
from botocore.config import Config

REGION = os.environ["AWS_REGION"]
BUCKET_NAME = os.environ["BUCKET_NAME"]
OBJECT_KEY = os.environ["OBJECT_KEY"]
LAMBDA_IN_VPC = os.environ.get("LAMBDA_IN_VPC") == "true"

# S3 への経路がない場合に関数ごとタイムアウトしないよう、短い時間であきらめる。
# 接続と応答をそれぞれ 3 秒で打ち切り、再試行もしない。
s3 = boto3.client(
    "s3",
    region_name=REGION,
    # リージョンのエンドポイントを明示する。ゲートウェイ型 VPC エンドポイントは
    # 同じリージョンの S3 宛ての通信だけを扱うためである。
    endpoint_url=f"https://s3.{REGION}.amazonaws.com",
    config=Config(
        connect_timeout=3,
        read_timeout=3,
        retries={"total_max_attempts": 1},
    ),
)


def read_object():
    """S3 のオブジェクトを読み、成功・失敗を辞書で返す。例外は外に出さない。"""
    try:
        response = s3.get_object(Bucket=BUCKET_NAME, Key=OBJECT_KEY)
        content = response["Body"].read().decode("utf-8")
        return {"s3_read": "ok", "s3_content": content}
    except Exception as error:  # 失敗しても ALB には正しい形の応答を返す。
        return {"s3_read": "failed", "s3_error": type(error).__name__}


def handler(event, context):
    """ALB から呼ばれ、関数の置き場所と S3 の読み取り結果を JSON で返す。"""
    # ALB は HTTP リクエストを JSON のイベントに変換して Lambda に渡す。
    result = {
        "message": "Hello from Lambda behind ALB",
        "path": event.get("path"),
        "lambda_in_vpc": LAMBDA_IN_VPC,
        **read_object(),
    }
    print(json.dumps({"method": event.get("httpMethod"), **result}))

    # ALB は決まった形のレスポンスを要求する。形が違うと 502 を返す。
    return {
        "isBase64Encoded": False,
        "statusCode": 200,
        "statusDescription": "200 OK",
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(result),
    }
