# provider ブロックは 1 つにつき 1 リージョンしか扱えない。
# 複数リージョンにリソースを作るため、リージョンごとに provider を用意する。

# alias のない provider がデフォルトになる。
# リソース側で provider を指定しなければ、こちら(東京)が使われる。
provider "aws" {
  region = var.primary_region

  default_tags {
    tags = local.default_tags
  }
}

# alias を付けた provider は、リソース側で `provider = aws.secondary` と
# 明示したときだけ使われる。
provider "aws" {
  alias  = "secondary"
  region = var.secondary_region

  # default_tags は provider ごとの設定のため、こちらにも同じものを書く。
  default_tags {
    tags = local.default_tags
  }
}
