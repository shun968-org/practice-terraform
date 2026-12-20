"""SQS のメッセージを処理する Lambda 関数(アラーム確認用)。

本文に FAIL を含むメッセージを受け取ると例外を送出する。
例外で終わった呼び出しは Lambda の Errors メトリクスに数えられ、
メッセージはキューに残って再試行されたのち DLQ に移る。
"""

FAIL_MARKER = "FAIL"


def handler(event, context):
    # バッチサイズは 1 のため、Records は常に 1 件である。
    for record in event["Records"]:
        body = record["body"]

        if FAIL_MARKER in body:
            raise RuntimeError(f"意図的な失敗: {body}")

        print(f"OK id={record['messageId']} body={body}")
