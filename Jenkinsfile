pipeline {
  agent { label 'ea2-lab' }
  options { timestamps(); disableConcurrentBuilds() }
  stages {
    stage('Checkout') { steps { checkout scm } }
    stage('Tests') { steps { powershell 'python -m unittest discover -s tests -v' } }
    stage('Lambda ZIP') { steps { powershell '.\\scripts\\package_lambda.ps1' } }
    stage('Terraform validate and plan') { steps { powershell 'terraform -chdir=terraform init -input=false; terraform -chdir=terraform fmt -check -recursive; terraform -chdir=terraform validate; terraform -chdir=terraform plan -out=ea2.tfplan -input=false' } }
    stage('Build frontend') { steps { powershell "docker build -t sise-equipos-frontend:${env.BUILD_NUMBER} frontend" } }
    stage('Deploy local and smoke') { steps { powershell 'docker compose up -d floci; terraform -chdir=terraform apply -auto-approve ea2.tfplan; $env:API_BASE_URL = terraform -chdir=terraform output -raw api_base_url_compose; docker compose up -d frontend; ./scripts/smoke.ps1 -ApiBaseUrl (terraform -chdir=terraform output -raw api_base_url_host)' } }
  }
  post { always { archiveArtifacts artifacts: 'lambda/lambda.zip', fingerprint: true, onlyIfSuccessful: false } }
}
