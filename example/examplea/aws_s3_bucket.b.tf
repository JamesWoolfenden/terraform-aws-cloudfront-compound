resource "aws_s3_bucket" "b" {
  # holden:ignore:HLD_AWS_144: access logging not required for this example bucket, same as checkov:skip=CKV_AWS_18 above
  # holden:ignore:HLD_AWS_310: static-site CloudFront origin bucket; Object Lock can only be set at bucket creation and isn't suited to content that is overwritten on deploy
  bucket = var.bucket_name

  lifecycle {
    ignore_changes = [tags]
  }
}

resource "aws_s3_bucket_public_access_block" "b" {
  bucket = aws_s3_bucket.b.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_server_side_encryption_configuration" "b" {
  bucket = aws_s3_bucket.b.bucket
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.encryption.id
    }
  }

}
resource "aws_s3_bucket_versioning" "b" {
  bucket = aws_s3_bucket.b.id
  versioning_configuration {
    status     = "Enabled"
    mfa_delete = "Disabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "b" {
  # holden:ignore:HLD_AWS_384: current objects are the live website content and must not expire or transition; only noncurrent versions are bounded here
  bucket = aws_s3_bucket.b.id

  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}
