pipeline {
    agent any

    environment {
        DOCKER_IMAGE   = 'surajmohaliya123/kanbantaskmanager'
        IMAGE_TAG      = "${env.BUILD_NUMBER}"
        DOCKER_CREDS   = 'dockerhub-creds'
        CONTAINER_NAME = 'kanban-app-manager'
    }

    stages {
        stage('Checkout Source') {
            steps {
                checkout scm
            }
        }

        stage('Docker Build + Tag') {
            steps {
                script {
                    docker.build("${DOCKER_IMAGE}:${IMAGE_TAG}")
                }
            }
        }

        stage('Registry Login + Push') {
            steps {
                script {
                    docker.withRegistry('https://docker.io', "${DOCKER_CREDS}") {
                        docker.image("${DOCKER_IMAGE}:${IMAGE_TAG}").push()
                        docker.image("${DOCKER_IMAGE}:${IMAGE_TAG}").push('latest')
                    }
                }
            }
        }

        stage('Deploy to EC2') {
            steps {
                sh '''
                    docker rm -f ${CONTAINER_NAME} || true
                    docker run -d --name ${CONTAINER_NAME} --restart unless-stopped -p 80:8080 ${DOCKER_IMAGE}:${IMAGE_TAG}
                '''
            }
        }

        stage('Health Check New Container') {
            steps {
                sh '''
                    sleep 40
                    STATUS=$(docker inspect --format='{{.State.Health.Status}}' ${CONTAINER_NAME})
                    echo "Container health status: $STATUS"
                    [ "$STATUS" = "healthy" ] || exit 1
                '''
            }
        }
    }

    post {
        success {
            echo "Deployment succeeded! Promoting ${DOCKER_IMAGE}:${IMAGE_TAG} to :stable..."
            script {
                docker.withRegistry('https://docker.io', "${DOCKER_CREDS}") {
                    docker.image("${DOCKER_IMAGE}:${IMAGE_TAG}").push('stable')
                }
            }
        }
        failure {
            echo "Deployment or health check failed! Rolling back to :stable..."
            sh '''
                docker rm -f ${CONTAINER_NAME} || true
                docker run -d --name ${CONTAINER_NAME} --restart unless-stopped -p 80:8080 ${DOCKER_IMAGE}:stable || echo "No :stable image found yet."
            '''
        }
        always {
            sh 'docker image prune -f || true'
        }
    }
}
