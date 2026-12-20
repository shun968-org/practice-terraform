import base64
import gzip
import json
import os
from datetime import datetime, timezone

import boto3

sns = boto3.client("sns")

# 1 件のログ本文として通知に載せる最大文字数。SNS のメッセージ上限に備える。
MAX_MESSAGE_CHARS = 1000


def handler(event, context):
    """サブスクリプションフィルターから渡されたログを SNS に発行する。"""
    # イベントは {"awslogs": {"data": "..."}} の形で届く。
    # data は、JSON を gzip で圧縮し、base64 でエンコードしたものである。
    payload = json.loads(gzip.decompress(base64.b64decode(event["awslogs"]["data"])))

    # 宛先の疎通確認として CONTROL_MESSAGE が届くことがある。通知はしない。
    if payload.get("messageType") != "DATA_MESSAGE":
        return {"published": 0}

    lines = []
    levels = set()
    for log_event in payload["logEvents"]:
        # アプリケーションは JSON を 1 行で出している。念のため、
        # JSON として読めない行は本文をそのまま載せる。
        try:
            record = json.loads(log_event["message"])
            level = str(record.get("level", "UNKNOWN"))
            message = record.get("message", "")
        except (ValueError, AttributeError):
            level = "UNKNOWN"
            message = log_event["message"]

        levels.add(level)
        # timestamp はエポックミリ秒である。
        logged_at = datetime.fromtimestamp(
            log_event["timestamp"] / 1000, tz=timezone.utc
        ).isoformat(timespec="milliseconds")
        lines.append(f"[{level}] {logged_at}\n{str(message)[:MAX_MESSAGE_CHARS]}")

    # 一度に届いた複数のログは、1 通の通知にまとめる。
    header = "\n".join(
        [
            f"Log group : {payload['logGroup']}",
            f"Log stream: {payload['logStream']}",
            f"Events    : {len(lines)}",
        ]
    )
    body = "\n\n".join([header, *lines])

    sns.publish(
        TopicArn=os.environ["TOPIC_ARN"],
        # 件名は 100 文字までである。
        Subject=f"[{','.join(sorted(levels))}] {payload['logGroup']}"[:100],
        Message=body,
    )

    return {"published": len(lines)}
