**End-to-End Infrastructure Provisioning & 3-Tier Kubernetes CI/CD Automation on AWS**

A production-grade DevOps implementation demonstrating zero-touch infrastructure provisioning, self-managed Kubernetes (kubeadm) cluster bootstrapping, and decoupled CI/CD pipelines for a three-tier web application on AWS.

🎯 **Project Overview**

While the core three-tier application source code (React frontend, Spring Boot backend, and MySQL schema) is sourced from the open-source community, all cloud infrastructure design, Terraform IaC, Ansible cluster automation, Kubernetes manifests, and Jenkins CI/CD pipelines are original engineering work.

![project Diagram](static/images/project.png)

**What I Built**

• Zero-Touch Infrastructure Lifecycle: Parameterized Jenkins pipeline (Jenkinsfile.infra) using Terraform with an S3 remote state backend and IAM Instance Profiles to provision (apply) and tear down (destroy) multi-node AWS EC2 infrastructure on demand.
• Automated Self-Managed Kubernetes (kubeadm) Setup: Idempotent Ansible playbooks (k8s-common.yml, k8s-cluster.yml) using dynamically generated Terraform inventories to configure containerd, initialize the control plane with Calico CNI, join worker nodes, and securely transfer kubeconfig credentials to Jenkins.
• Decoupled Application CI/CD Delivery: Dedicated deployment pipeline (Jenkinsfile.app) that builds and pushes multi-tier Docker images to Docker Hub and orchestrates rolling Kubernetes deployments.
• Production Networking & Troubleshooting: Configured Nginx reverse proxy routing (proxy_pass), unprivileged container port mappings (NodePort 30080 → targetPort 4200), and layered root-cause diagnostics across AWS, Kubernetes, Nginx, and MySQL.

🏗 **Architecture**

![Architecture Diagram](static/images/architecture.png)

**Infrastructure Components**

• Jenkins Control Server (Jenkins-Server): Ubuntu 24.04 LTS EC2 instance (t3.medium / c7i-flex.large) running Jenkins, Terraform, Ansible, Docker, and kubectl, authenticated via an AWS IAM Instance Profile (Jenkins-Control-Role) without hardcoded credentials.
• Kubernetes Master Node (k8s-master): EC2 control plane running the Kubernetes API Server (6443), etcd, Scheduler, Controller Manager, and Calico CNI (192.168.0.0/16).
• Kubernetes Worker Node (k8s-worker): EC2 compute node hosting the application workloads and exposing external HTTP traffic via NodePort (30080).
• Presentation Tier (k8s/frontend.yaml): React SPA served by an unprivileged Nginx reverse proxy container (port 4200), routing API requests to the backend service.
• Application Tier (k8s/backend.yaml): Java 17 Spring Boot REST API exposed internally via ClusterIP (backend-service:8080).
• Data Tier (k8s/db.yaml): MySQL 8.0 database isolated internally via ClusterIP (mysql-service:3306).
• Networking & State: AWS Security Group (student-k8s-cluster-sg) managing ports 22, 6443, and 30000–32767, paired with an Amazon S3 bucket storing remote terraform.tfstate.
Infrastructure Components.


🚀 **DevOps Features**


**Infrastructure as Code (infra-ec2/ & ansible/)**

Show Code
Download diagram SVG

**CI/CD Pipelines (Jenkinsfile.infra & Jenkinsfile.app)**

1. Pipeline 1 — 1-Infra-Provisioner (Jenkinsfile.infra):
	• Checkout SCM: Clones IaC and Ansible configurations from main.
	• Terraform Init & Plan: Connects to the S3 remote backend and plans resource changes based on the ACTION parameter (apply or destroy).
	• Terraform Apply / Destroy: Provisions or destroys the k8s-master and k8s-worker EC2 instances and renders live IPs into ansible/inventory.ini.
	• Wait for EC2 SSH: Polls port 22 on newly provisioned nodes until SSH is reachable.
	• Configure K8s Nodes with Ansible: Runs k8s-common.yml and k8s-cluster.yml via Jenkins SSH Agent (aws-ec2-ssh-key) and copies admin.conf to /var/lib/jenkins/.kube/config.

![Architecture Diagram](static/images/cicd/infra-pipeline.png)

2. Pipeline 2 — 2-App-Deployer (Jenkinsfile.app):
	• Checkout Code: Fetches src/ and k8s/ manifests from GitHub.
	• Build Docker Images: Builds container images for three-tier-backend and three-tier-frontend.
	• Push to Docker Hub: Authenticates via dockerhub-creds and pushes tagged images to Docker Hub.
	• Deploy to Kubernetes: Executes kubectl apply -f k8s/ to deploy MySQL, Spring Boot, and React/Nginx onto the cluster.

![Architecture Diagram](static/images/cicd/app-pipeline.png)

**Key DevOps Practices**

• Decoupled Infra & App Pipelines: Infrastructure lifecycle changes are isolated from frequent application code deployments.
• Keyless Cloud Security: Uses IAM Instance Profiles for AWS API access and Jenkins Credentials Store for SSH keys and Docker Hub tokens.
• Dynamic Inventory Automation: Eliminates manual IP configuration between Terraform provisioning and Ansible execution.
• Version Pinning: Holds kubelet, kubeadm, and kubectl packages via dpkg_selections to prevent unintended cluster drift.
• Cost Governance: Parameterized destroy action tears down all provisioned EC2 nodes cleanly after testing.

🛠 **Technology Stack**


**DevOps & Cloud Infrastructure**

• Cloud Provider: AWS (EC2, IAM Roles, S3, VPC Security Groups)
• Infrastructure as Code: Terraform (S3 Remote Backend, templatefile)
• Configuration Management: Ansible (Dynamic Inventory, kubeadm Automation)
• Containerization & Orchestration: Docker, containerd, Kubernetes (kubeadm, kubectl), Calico CNI
• CI/CD Automation: Jenkins (Declarative Pipelines, SSH Agent, Parameterized Builds)
• Source Control & Registry: Git, GitHub, Docker Hub

**Application Stack**

• Frontend: React.js + Nginx Reverse Proxy (Port 4200, exposed via NodePort 30080)
• Backend: Java 17 + Spring Boot + Maven (ClusterIP 8080)
• Database: MySQL 8.0 (ClusterIP 3306)

📋 **Prerequisites**

1. **AWS Account & Resources:**
	• An S3 bucket for Terraform remote state (configured in infra-ec2/backend.tf).
	• An IAM Role (Jenkins-Control-Role) with AmazonEC2FullAccess and AmazonS3FullAccess.
	• An EC2 Key Pair (.pem) in your target region.
2. **Jenkins Control Server:**
	• Ubuntu 24.04 LTS EC2 instance (t3.medium or c7i-flex.large) with Jenkins-Control-Role attached.
	• Installed tools: Java 17, Jenkins, Docker, Terraform, Ansible, and kubectl.
	• Installed Jenkins plugins: Pipeline, Stage View, and SSH Agent.
	• Configured Jenkins Global Credentials:
		• aws-ec2-ssh-key (SSH Username with private key for ubuntu)
		• dockerhub-creds (Username with password for Docker Hub)

🚀 **Quick Start**


1. **Provision AWS & Kubernetes Infrastructure**

1. Open Jenkins and create a Pipeline job named 1-Infra-Provisioner pointing to Jenkinsfile.infra in this repository.
2. Run Build with Parameters → select apply → click Build.
3. Wait ~6 minutes for Terraform to provision the EC2 nodes and Ansible to bootstrap the Kubernetes cluster.

2. **Build & Deploy the 3-Tier Application**

1. Update DOCKERHUB_USER in Jenkinsfile.app with your Docker Hub username.
2. Create a Pipeline job named 2-App-Deployer pointing to Jenkinsfile.app.
3. Click Build Now to build the Docker images, push them to Docker Hub, and deploy all three tiers to Kubernetes.
4. Access the live application at:text
http://<K8S-WORKER-PUBLIC-IP>:30080
Use code with caution.

3. **Clean Up Resources**

1. Run 1-Infra-Provisioner → Build with Parameters → select destroy → click Build to terminate the Kubernetes EC2 instances.
2. Stop or terminate Jenkins-Server in the AWS EC2 Console.

📁 **Project Structure**

```text
aws-infra-k8s-3tier-cicd/
├── Jenkinsfile.app             # CI/CD Pipeline 2: Docker build, push & K8s deploy
├── Jenkinsfile.infra           # CI/CD Pipeline 1: Terraform & Ansible provisioning
├── KNOWN_ISSUES.md             # Documented troubleshooting & resolution logs
├── README.md                   # Project overview & setup instructions
├── blog.md                     # Architectural walkthrough & deployment notes
├── ansible/                    # Kubernetes Cluster Configuration Management
│   ├── k8s-cluster.yml         # Master init, Calico CNI, Worker join & kubeconfig fetch
│   └── k8s-common.yml          # Containerd, kubeadm, kubelet, kubectl setup
├── infra-ec2/                  # Active Terraform IaC for EC2 K8s Nodes
│   ├── backend.tf              # S3 remote state backend configuration
│   ├── inventory.tpl           # Dynamic Ansible inventory template
│   └── main.tf                 # EC2 Master/Worker & Security Group definitions
├── k8s/                        # Kubernetes 3-Tier Application Manifests
│   ├── backend.yaml            # Spring Boot Deployment & ClusterIP Service
│   ├── db.yaml                 # MySQL 8.0 Deployment & ClusterIP Service
│   └── frontend.yaml           # React/Nginx Deployment & NodePort (30080) Service
├── src/                        # Full-Stack 3-Tier Application Source Code
│   ├── backend/                # Java Spring Boot REST API & Dockerfile
│   ├── db/                     # Database schema & initialization scripts
│   └── frontend/               # React Frontend, Nginx config & Dockerfile
└── static/images/              # Architecture diagrams & deployment screenshots
```


**Contributing**
This project focuses on DevOps practices and cloud infrastructure. Contributions are welcome for:
• Infrastructure improvements and cost optimizations
• CI/CD pipeline enhancements
• Security and compliance hardening
• Documentation and best practices

**How to contribute**:
1. Fork the repository.
2. Create a feature branch (git checkout -b feature/your-improvement).
3. Commit your changes and open a Pull Request.

**Acknowledgments**

• Application Code: Frontend (React) and Backend (Spring Boot) applications are sourced from the open-source community.
• DevOps Implementation: All infrastructure, CI/CD, and deployment automation is original work.
• AWS & Open-Source Community: For documentation, tools, and architectural best practices.

