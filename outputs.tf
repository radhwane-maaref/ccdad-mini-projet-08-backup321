output "ccdad_backup_bucket_name" {
  description = "The name of the S3 bucket created for CCDAD backups"
  value       = aws_cloudformation_stack.ccdad_backup.outputs["BucketName"]
}
