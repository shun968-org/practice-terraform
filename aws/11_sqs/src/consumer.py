"""SQS のメッセージを処理する Lambda 関数。

本文に FAIL を含むメッセージだけを意図的に失敗させ、
DLQ に移る様子を観察できるようにしている。
"""

FAIL_MARKER = "FAIL"


def handler(event, context):
    failures = []

    for record in event["Records"]:
        message_id = record["messageId"]
        body = record["body"]
        # 何回目の受信かを SQS が数えている。maxReceiveCount と比べられる値である。
        receive_count = record["attributes"]["ApproximateReceiveCount"]

        if FAIL_MARKER in body:
            print(f"NG id={message_id} receive_count={receive_count} body={body}")
            failures.append({"itemIdentifier": message_id})
        else:
            print(f"OK id={message_id} receive_count={receive_count} body={body}")

    # 部分バッチ応答。ここに載せた ID のメッセージだけがキューに残り、再試行される。
    return {"batchItemFailures": failures}
