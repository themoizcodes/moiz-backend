// D4.3: builds the API image and deploys it to the backend EC2 over SSH.
// Jenkins credentials needed: app-ssh-key, db-username, db-password.
pipeline {
  agent any

  options {
    disableConcurrentBuilds()
    timestamps()
  }

  triggers {
    githubPush()
  }

  environment {
    ENV_NAME           = 'dev'
    AWS_DEFAULT_REGION = 'ap-southeast-1'
    IMAGE              = "moiz-backend:${env.BUILD_NUMBER}"
    SSH_OPTS           = '-o StrictHostKeyChecking=accept-new'
  }

  stages {
    stage('Checkout') {
      steps { checkout scm }
    }

    stage('Install and test') {
      steps {
        // Runs in a copy inside the container, so no root-owned files land in the workspace
        sh '''
          docker run --rm -v "$WORKSPACE:/src:ro" node:22-alpine sh -ec '
            mkdir /app && cp /src/*.js /src/package*.json /app && cd /app
            npm install --no-fund --no-audit
            for f in *.js; do node --check "$f"; done
            npm test --if-present'
        '''
      }
    }

    stage('Build image') {
      steps { sh 'docker build -t "$IMAGE" .' }
    }

    stage('Find servers') {
      steps {
        script {
          env.BACKEND_IP = sh(returnStdout: true, script: '''
            aws ec2 describe-instances \
              --filters "Name=tag:Name,Values=moiz-$ENV_NAME-backend" "Name=instance-state-name,Values=running" \
              --query "Reservations[0].Instances[0].PrivateIpAddress" --output text''').trim()
          env.DB_HOST = sh(returnStdout: true, script: '''
            aws rds describe-db-instances --db-instance-identifier "moiz-$ENV_NAME-rds" \
              --query "DBInstances[0].Endpoint.Address" --output text''').trim()
          if (env.BACKEND_IP == 'None' || env.DB_HOST == 'None') {
            error 'Backend EC2 or RDS not found. Run the infra pipeline first.'
          }
        }
      }
    }

    stage('Deploy') {
      environment {
        DB_USER     = credentials('db-username')
        DB_PASSWORD = credentials('db-password')
      }
      steps {
        sshagent(['app-ssh-key']) {
          // Settings travel over stdin into a private file, never on a command line.
          // server.js creates the schema at startup, so there is no separate migration step.
          sh '''#!/bin/bash
            set -euo pipefail
            TARGET="ubuntu@$BACKEND_IP"
            docker save "$IMAGE" | gzip | ssh $SSH_OPTS "$TARGET" 'gunzip | docker load'
            printf 'DB_HOST=%s\\nDB_NAME=taskboard\\nDB_SSL=Amazon RDS\\nDB_USER=%s\\nDB_PASSWORD=%s\\n' \
              "$DB_HOST" "$DB_USER" "$DB_PASSWORD" |
              ssh $SSH_OPTS "$TARGET" 'umask 077; cat > backend.env'
            ssh $SSH_OPTS "$TARGET" "
              docker rm -f backend 2>/dev/null || true
              docker run -d --name backend --restart unless-stopped \
                --env-file backend.env -p 5000:5000 $IMAGE
              docker image prune -af"
          '''
        }
      }
    }

    stage('Smoke test') {
      steps {
        sshagent(['app-ssh-key']) {
          // /api/health answers 200 even when the DB is down, so the body is checked too
          sh '''
            ssh $SSH_OPTS "ubuntu@$BACKEND_IP" '
              for i in $(seq 1 30); do
                body=$(curl -fsS -m 5 http://localhost:5000/api/health) || body=
                case "$body" in *\\"db\\":\\"up\\"*) echo "$body"; exit 0;; esac
                sleep 3
              done
              docker logs --tail 30 backend; exit 1'
          '''
        }
      }
    }
  }

  post {
    success { echo "SUCCESS: ${env.IMAGE} is live on ${env.ENV_NAME}" }
    failure { echo "FAILED: ${env.BUILD_URL}console" }
    always  { sh 'docker image rm "$IMAGE" || true' }
  }
}
