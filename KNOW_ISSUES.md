Known Issues \& Production Troubleshooting Log



This document records the real-world infrastructure, Kubernetes networking, reverse proxy, and application integration issues encountered during the deployment of this 3-tier stack on AWS, along with their root causes and permanent resolutions.



Summary Matrix





Layer	Symptom	Root Cause	Resolution

AWS / Terraform

&#x09;S3 backend initialization failure (NoSuchBucket) \& SSH connection timeouts	Region mismatch between S3 bucket (us-east-1) and provider block, plus insufficient EC2 CPU/RAM (t3.small) during kubeadm initialization	Aligned infra-ec2/backend.tf and main.tf to us-east-1, upgraded nodes to t3.medium / c7i-flex.large, and added SSH port 22 polling

Kubernetes Service

&#x09;External browser ERR\_CONNECTION\_REFUSED on http://<WORKER-IP>:30080	frontend-service routed NodePort 30080 to targetPort: 80, while the unprivileged Nginx container listens on port 4200	Updated k8s/frontend.yaml targetPort from 80 to 4200

Frontend Build

&#x09;Signup/Login requests failed with Network Error (ERR\_CONNECTION\_REFUSED) in browser	React frontend axios configuration hardcoded baseURL: "http://localhost:8080", pointing user browsers to their local machine	Updated src/frontend/ API service baseURL to "" (relative paths) and rebuilt the Docker image

Nginx Reverse Proxy

&#x09;API calls returned 404 Not Found or 405 Not Allowed (POST /signup)	Default Nginx SPA configuration lacked reverse proxy rules to forward backend API routes to backend-service	Added proxy\_pass http://backend-service:8080; blocks in nginx.conf for /signup, /login, /authenticate, /hobbies, and /user

Database Persistence

&#x09;User registrations succeeded (200 OK) but disappeared after MySQL pod restarts	k8s/db.yaml used ephemeral container storage without a persistent volume mount	Verified schema initialization (threetierdb) and documented PersistentVolumeClaim (PVC) requirements for stateful production workloads





Detailed Root-Cause Analysis \& Fixes





1\. AWS Infrastructure \& kubeadm Resource Starvation (infra-ec2/)



• Symptom: terraform init failed to locate the remote S3 state bucket, and ansible-playbook hung or failed during kubeadm init due to container runtime timeouts.

• Root Cause:

&#x09;1. The Terraform provider region did not match the region where the S3 state bucket (student-k8s-tfstate-2026) was created.

&#x09;2. t3.small instances lacked sufficient CPU/memory headroom to run containerd, etcd, API Server, and Calico CNI pods simultaneously.

• Fix:

&#x09;• Standardized region = "us-east-1" across both infra-ec2/backend.tf and infra-ec2/main.tf.

&#x09;• Upgraded EC2 instance types for k8s-master and k8s-worker to t3.medium (c7i-flex.large) and added an explicit Wait for EC2 SSH stage in Jenkinsfile.infra before executing Ansible.



2\. Kubernetes Service targetPort Mismatch (k8s/frontend.yaml)



• Symptom: All pods showed Running (1/1 Ready), and port 30080 was open in the AWS Security Group, yet external requests to http://<WORKER-IP>:30080 were refused.

• Root Cause: The frontend container runs an unprivileged Nginx process bound to port 4200, whereas k8s/frontend.yaml originally configured targetPort: 80.

• Fix: Updated the frontend-service specification in k8s/frontend.yaml:yaml

ports:

&#x20; - protocol: TCP

&#x20;   port: 80

&#x20;   targetPort: 4200

&#x20;   nodePort: 30080

Use code with caution.



3\. Hardcoded localhost API Endpoint in React (src/frontend/)



• Symptom: The React UI loaded properly on port 30080, but submitting the Signup or Login form threw a browser console error (POST http://localhost:8080/signup net::ERR\_CONNECTION\_REFUSED).

• Root Cause: The frontend source code configured Axios with baseURL: "http://localhost:8080", causing client browsers to send API requests to the end user's local PC instead of the Kubernetes cluster.

• Fix: Replaced http://localhost:8080 with relative routing (baseURL: "") in the React API configuration so API calls route back to the same origin (http://<WORKER-IP>:30080) where Nginx intercepts them.



4\. Missing Nginx Reverse Proxy Rules (405 Not Allowed)



• Symptom: After switching React to relative API paths, POST /signup and POST /authenticate requests failed with HTTP 405 Not Allowed from Nginx.

• Root Cause: Nginx was configured purely as a static file server (try\_files $uri /index.html;) and attempted to serve POST API requests as static files instead of forwarding them to the Spring Boot backend service.

• Fix: Configured reverse proxy locations in src/frontend/nginx.conf to forward API endpoints internally over Kubernetes DNS to backend-service:8080:nginx

location \~ ^/(signup|login|authenticate|hobbies|user) {

&#x20;   proxy\_pass http://backend-service:8080;

&#x20;   proxy\_set\_header Host $host;

&#x20;   proxy\_set\_header X-Real-IP $remote\_addr;

&#x20;   proxy\_set\_header X-Forwarded-For $proxy\_add\_x\_forwarded\_for;

}

Use code with caution.



5\. Jenkins Workspace \& kubeconfig Permissions



• Symptom: 2-App-Deployer failed at the Deploy to Kubernetes stage with The connection to the server localhost:8080 was refused.

• Root Cause: kubectl executed as the jenkins system user could not locate /var/lib/jenkins/.kube/config when running standalone before 1-Infra-Provisioner transferred admin.conf.

• Fix: Automated admin.conf retrieval in ansible/k8s-cluster.yml directly into /var/lib/jenkins/.kube/config with owner: jenkins, group: jenkins, and mode: '0600'.

