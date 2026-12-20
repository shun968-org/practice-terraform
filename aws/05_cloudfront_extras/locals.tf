locals {
  site_dir = "${path.module}/site"

  # site/ 以下のすべてのファイルの相対パス(例: "about/index.html")の集合。
  # これを for_each に渡し、ファイルの数だけ aws_s3_object を作る。
  site_files = fileset(local.site_dir, "**")

  # 拡張子から Content-Type を引く表。S3 は自動判定しないため自分で指定する。
  content_types = {
    css  = "text/css; charset=utf-8"
    html = "text/html; charset=utf-8"
    ico  = "image/x-icon"
    js   = "text/javascript; charset=utf-8"
    json = "application/json"
    png  = "image/png"
    svg  = "image/svg+xml"
    txt  = "text/plain; charset=utf-8"
  }

  s3_origin_id = "s3-site"
}
