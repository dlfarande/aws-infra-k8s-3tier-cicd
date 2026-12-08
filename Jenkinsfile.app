cat << 'EOF' > Jenkinsfile.app
pipeline {
    agent any

    environment {
        DOCKERHUB_USER = 'dlfarande'
        BACKEND_IMAGE  = "${DOCKERHUB_USER}/three-tier-backend"
        FRONTEND_IMAGE = "${DOCKERHUB_USER}/three-tier-frontend"
        IMAGE_TAG      = "${BUILD_NUMBER}"
    }

    stages {
        stage('Checkout Code') {
            steps {
                checkout scm
            }
        }

        stage('Build Docker Images') {
            steps {
                sh '''
                    docker build -t ${BACKEND_IMAGE}:${IMAGE_TAG} -t ${BACKEND_IMAGE}:latest ./src/backend
                    docker build -t ${FRONTEND_IMAGE}:${IMAGE_TAG} -t ${FRONTEND_IMAGE}:latest ./src/frontend
                '''
            }
        }

        stage('Push to Docker Hub') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'dockerhub-creds', usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_PASS')]) {
                    sh '''
                        echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin
                        docker push ${BACKEND_IMAGE}:${IMAGE_TAG}
                        docker push ${BACKEND_IMAGE}:latest
                        docker push ${FRONTEND_IMAGE}:${IMAGE_TAG}
                        docker push ${FRONTEND_IMAGE}:latest
                    '''
                }
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                sh '''
                    sed -i "s|placeholder/three-tier-backend:latest|${BACKEND_IMAGE}:${IMAGE_TAG}|g" k8s/backend.yaml
                    sed -i "s|placeholder/three-tier-frontend:latest|${FRONTEND_IMAGE}:${IMAGE_TAG}|g" k8s/frontend.yaml
                    kubectl apply -f k8s/db.yaml
                    kubectl apply -f k8s/backend.yaml
                    kubectl apply -f k8s/frontend.yaml
                '''
            }
        }
    }
}
EOF

