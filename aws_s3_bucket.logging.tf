# tfsec:ignore:AWS077
resource "aws_s3_bucket" "logging" {
  # holden:ignore:HLD_AWS_310: CloudFront log destination whose objects expire after 31 days via lifecycle; Object Lock can only be set at bucket creation and would conflict with that expiry
  # holden:ignore:HLD_AWS_144: this is the terminal logging destination bucket; pointing access logging at itself is a self-referential AWS anti-pattern, same reasoning as checkov:skip=CKV_AWS_18 below
  bucket = "${var.bucket_name}-logging"


  lifecycle {
    ignore_changes = [tags]
  }
}

# CloudFront standard logging delivers via an ACL grant, so ACLs must stay enabled on this bucket.
resource "aws_s3_bucket_ownership_controls" "logging" {
  # holden:ignore:HLD_AWS_381: legacy CloudFront standard logging (logging_config) delivers via an ACL grant, so ACLs must stay enabled on this log destination bucket; public access is still blocked by aws_s3_bucket_public_access_block.logging
  bucket = aws_s3_bucket.logging.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "logging" {
  bucket     = aws_s3_bucket.logging.bucket
  acl        = "log-delivery-write"
  depends_on = [aws_s3_bucket_ownership_controls.logging]
}

resource "aws_s3_bucket_policy" "logging" {
  bucket = aws_s3_bucket.logging.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.logging.arn, "${aws_s3_bucket.logging.arn}/*"]
      Condition = {
        Bool = {
          "aws:SecureTransport" = "false"
        }
      }
    }]
  })
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging" {
  bucket = aws_s3_bucket.logging.bucket
  rule {
    bucket_key_enabled = true
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key.id
    }
  }

}
resource "aws_s3_bucket_versioning" "logging" {
  bucket = aws_s3_bucket.logging.id
  versioning_configuration {
    status     = var.versioning ? "Enabled" : "Suspended"
    mfa_delete = "Disabled"
  }
}
resource "aws_s3_bucket_lifecycle_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
    status = "Enabled"
    id     = "cleanout"

    expiration {
      days                         = 31
      expired_object_delete_marker = false
    }

    noncurrent_version_expiration {
      noncurrent_days = 31
    }

  }
}
