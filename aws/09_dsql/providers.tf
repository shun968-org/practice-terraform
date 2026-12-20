provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "09_dsql"
    }
  }
}
