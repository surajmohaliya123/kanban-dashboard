pipeline {
    agent any

    environment {
        DOCKER_IMAGE = 'surajmohaliya123/kanbantaskmanager'
        IMAGE_TAG    = "${env.BUILD_NUMBER}"
        DOCKER_CREDS = 'dockerhub-creds'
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
                    docker.withRegistry('', "${DOCKER_CREDS}") {
                        docker.image("${DOCKER_IMAGE}:${IMAGE_TAG}").push()
                        docker.image("${DOCKER_IMAGE}:${IMAGE_TAG}").push('latest')
                    }
                }
            }
        }

        stage('Deploy New Container (Blue-Green)') {
            steps {
                sh '''
                    if grep -q "8081" /etc/nginx/conf.d/kanban-upstream.inc; then
                        NEW_NAME="kanban-green"
                        NEW_PORT="8082"
                        OLD_NAME="kanban-blue"
                    else
                        NEW_NAME="kanban-blue"
                        NEW_PORT="8081"
                        OLD_NAME="kanban-green"
                    fi

                    echo "Starting ${NEW_NAME} on port ${NEW_PORT} alongside ${OLD_NAME}..."
                    echo "${NEW_NAME}" > .new_container
                    echo "${NEW_PORT}" > .new_port
                    echo "${OLD_NAME}" > .old_container

                    docker rm -f ${NEW_NAME} || true
                    docker run -d --name ${NEW_NAME} --restart unless-stopped --cpus="0.5" --memory="256m" -p ${NEW_PORT}:8080 ${DOCKER_IMAGE}:${IMAGE_TAG}
                '''
            }
        }

        stage('Health Check New Container') {
            steps {
                sh '''
                    NEW_NAME=$(cat .new_container)
                    sleep 30
                    STATUS=$(docker inspect --format='{{.State.Health.Status}}' ${NEW_NAME})
                    echo "New container (${NEW_NAME}) health status: $STATUS"
                    [ "$STATUS" = "healthy" ] || exit 1
                '''
            }
        }

        stage('Switch Traffic & Stop Old Container') {
            steps {
                sh '''
                    NEW_PORT=$(cat .new_port)
                    OLD_NAME=$(cat .old_container)

                    echo "server 127.0.0.1:${NEW_PORT};" > /etc/nginx/conf.d/kanban-upstream.inc
                    sudo /usr/sbin/nginx -s reload

                    echo "Traffic routed to port ${NEW_PORT}! Stopping old container: ${OLD_NAME}"
                    docker rm -f ${OLD_NAME} || true
                '''
            }
        }
    }

    post {
        success {
            echo "Zero-downtime deployment succeeded! Promoting ${DOCKER_IMAGE}:${IMAGE_TAG} to :stable..."
            script {
                docker.withRegistry('', "${DOCKER_CREDS}") {
                    docker.image("${DOCKER_IMAGE}:${IMAGE_TAG}").push('stable')
                }
            }
        }
        failure {
            echo "Health check failed! Removing failed new container while old container stays live..."
            sh '''
                NEW_NAME=$(cat .new_container 2>/dev/null || echo "")
                if [ -n "${NEW_NAME}" ]; then
                    docker rm -f ${NEW_NAME} || true
                fi
            '''
        }
        always {
            sh 'rm -f .new_container .new_port .old_container && docker image prune -f || true'
        }
    }
}
