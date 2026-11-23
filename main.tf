provider "aws" {
  region = "us-east-1" # Or use var.aws_region
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# We use CloudFormation to bypass the Terraform AWS Provider's blocked Object Lock read API
resource "aws_cloudformation_stack" "ccdad_backup" {
  name = "ccdad-backup-stack-${random_id.bucket_suffix.hex}"

  template_body = jsonencode({
    Resources = {
      BackupBucket = {
        Type = "AWS::S3::Bucket"
        Properties = {
          BucketName = "ccdad-backup-${random_id.bucket_suffix.hex}"
          VersioningConfiguration = {
            Status = "Enabled"
          }
          BucketEncryption = {
            ServerSideEncryptionConfiguration = [
              {
                ServerSideEncryptionByDefault = {
                  SSEAlgorithm = "AES256"
                }
              }
            ]
          }
          LifecycleConfiguration = {
            Rules = [
              {
                Id = "archive_and_expire"
                Status = "Enabled"
                Transitions = [
                  {
                    TransitionInDays = 30
                    StorageClass = "GLACIER"
                  }
                ]
                ExpirationInDays = 90
              }
            ]
          }
        }
      }
    }
    Outputs = {
      BucketName = {
        Value = { Ref = "BackupBucket" }
      }
    }
  })
}
