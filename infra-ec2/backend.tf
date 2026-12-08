cat << 'EOF' > infra-ec2/backend.tf
terraform {
  backend "s3" {
    bucket = "student-k8s-tfstate-2026"
    key    = "k8s-cluster/terraform.tfstate"
    region = "ap-south-1"
  }
}
EOF

