cat << 'EOF' > infra-ec2/main.tf
provider "aws" {
  region = "ap-south-1"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_security_group" "k8s_sg" {
  name        = "student-k8s-cluster-sg"
  description = "Allow K8s, SSH, and App NodePort traffic"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 30000
    to_port     = 32767
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    self      = true
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "k8s_master" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.medium"
  key_name               = "k8s-student-key"
  vpc_security_group_ids = [aws_security_group.k8s_sg.id]
  tags                   = { Name = "k8s-master" }
}

resource "aws_instance" "k8s_worker" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.medium"
  key_name               = "k8s-student-key"
  vpc_security_group_ids = [aws_security_group.k8s_sg.id]
  tags                   = { Name = "k8s-worker" }
}

resource "local_file" "ansible_inventory" {
  content = templatefile("${path.module}/inventory.tpl", {
    master_ip = aws_instance.k8s_master.public_ip
    worker_ip = aws_instance.k8s_worker.public_ip
  })
  filename = "${path.module}/../ansible/inventory.ini"
}

output "worker_public_ip" {
  value = aws_instance.k8s_worker.public_ip
}
EOF

