provider "aws" {
  region = var.aws_region
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# Utilisation de CloudFormation pour contourner les limitations de l'API Terraform AWS avec Object Lock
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
          ObjectLockEnabled = true
          ObjectLockConfiguration = {
            ObjectLockEnabled = "Enabled"
            Rule = {
              DefaultRetention = {
                Mode = "GOVERNANCE" # Permet de vider le bucket en fin de projet via la console
                Days = 1
              }
            }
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
