# Building a Zero-Touch 3-Tier Kubernetes CI/CD Pipeline on AWS with Terraform, Ansible, and Jenkins

Deploying a three-tier web application on Kubernetes looks straightforward in tutorials—until you move away from managed services like EKS and automate the entire lifecycle from bare EC2 instances up. 

In this post, I walk through how I architected and automated an end-to-end, self-managed Kubernetes (`kubeadm`) platform on AWS using **Terraform**, **Ansible**, **Jenkins**, and **Docker** to host a React, Spring Boot, and MySQL application.

---

## 1. Architectural Design: Decoupling Infrastructure from Application Delivery

One of the most common anti-patterns in early CI/CD setups is coupling infrastructure provisioning with application deployments in a single monolithic pipeline. Every time a developer tweaks a CSS file or API endpoint, the pipeline needlessly evaluates Terraform state or re-runs configuration management.

To solve this, I split the automation into **two decoupled Jenkins pipelines**:

1. **`1-Infra-Provisioner` (`Jenkinsfile.infra`):** Owns the cloud infrastructure lifecycle (`apply` and `destroy`) and Kubernetes cluster bootstrapping.
2. **`2-App-Deployer` (`Jenkinsfile.app`):** Owns container image builds, Docker Hub publishing, and declarative Kubernetes rollouts.

### High-Level Workflow
* **Identity & State:** The Jenkins controller runs on Ubuntu 24.04 LTS with an attached AWS IAM Instance Profile (`Jenkins-Control-Role`), eliminating hardcoded `AWS_ACCESS_KEY_ID` secrets. Terraform stores its state remotely in an Amazon S3 bucket (`student-k8s-tfstate-2026`).
* **Dynamic Handoff:** When Terraform provisions the `k8s-master` and `k8s-worker` EC2 nodes, it uses `templatefile()` (`infra-ec2/inventory.tpl`) to dynamically generate `ansible/inventory.ini` with the newly assigned public IP addresses.
* **Cluster Bootstrapping:** After polling port `22` to confirm SSH readiness, Jenkins triggers Ansible (`k8s-common.yml` and `k8s-cluster.yml`) to configure `containerd` with `SystemdCgroup = true`, initialize `kubeadm` with Calico CNI (`192.168.0.0/16`), join the worker node, and copy `/etc/kubernetes/admin.conf` into `/var/lib/jenkins/.kube/config`.

---

## 2. Orchestrating the 3-Tier Workload on Kubernetes

Once the cluster is healthy, `2-App-Deployer` builds the Docker images and applies three declarative manifests under `k8s/`:

* **Data Tier (`k8s/db.yaml`):** Runs MySQL 8.0 (`threetierdb`) exposed strictly inside the cluster via a `ClusterIP` service (`mysql-service:3306`).
* **Application Tier (`k8s/backend.yaml`):** Runs the Java 17 Spring Boot REST API, connecting to `mysql-service` via JDBC environment variables and exposing port `8080` via `ClusterIP` (`backend-service:8080`).
* **Presentation Tier (`k8s/frontend.yaml`):** Serves the compiled React SPA through an unprivileged Nginx container listening on port `4200`, exposed externally via `NodePort` `30080`.

---

## 3. Real-World Troubleshooting Wins

Moving from local `docker-compose` to a multi-node Kubernetes cluster uncovered several subtle networking and configuration mismatches:

### Challenge 1: `ERR_CONNECTION_REFUSED` on `NodePort 30080`
Even with all pods in `Running` state and port `30080` open in the AWS Security Group, external requests failed. Inspecting the frontend container revealed that Nginx ran as a non-root user bound to port **`4200`**, while `k8s/frontend.yaml` routed `NodePort 30080` to `targetPort: 80`. Aligning `targetPort: 4200` immediately restored UI access.

### Challenge 2: Hardcoded `localhost` API Calls in React
While the React UI loaded in the browser, signup and login submissions failed with `POST http://localhost:8080/signup net::ERR_CONNECTION_REFUSED`. Because React runs client-side in the user's browser, `localhost` pointed to the user's own laptop rather than the Kubernetes cluster. Switching the Axios `baseURL` to relative paths (`""`) routed API requests back to the frontend origin (`<WORKER-IP>:30080`).

### Challenge 3: HTTP `405 Not Allowed` on `POST` Requests
Once API calls reached the Nginx container on port `4200`, Nginx rejected `POST /signup` requests with `405 Not Allowed` because it treated them as static file requests. Adding regex-matched `proxy_pass` blocks in `nginx.conf` allowed Nginx to act as an API gateway, forwarding `/signup`, `/login`, `/authenticate`, `/hobbies`, and `/user` internally over Kubernetes DNS to `http://backend-service:8080`.

---

## 4. Key Takeaways & Cost Governance

* **Version Pinning Matters:** Holding `kubelet`, `kubeadm`, and `kubectl` versions in Ansible (`dpkg_selections: hold`) prevents unattended OS upgrades from breaking control plane compatibility.
* **Ephemeral Cloud Environments:** Parameterizing `Jenkinsfile.infra` with an `ACTION` choice (`apply` vs. `destroy`) makes it effortless to spin up a full multi-node cluster for testing and tear it down in minutes to avoid idle AWS charges.

---

*Explore the full Terraform, Ansible, Kubernetes, and Jenkins source code in the repository: [aws-infra-k8s-3tier-cicd](https://github.com).*
