# Minecraft Server Infrastructure Automation

## Background

This project automates the provisioning and configuration of a Minecraft server on AWS. The goal is to recreate the Minecraft server without manually using the AWS Management Console, SSH, or EC2 `user_data`.

The infrastructure is created with Terraform. After the EC2 instance is provisioned, AWS Systems Manager Run Command is used to run a configuration script on the instance. The configuration script installs Java, downloads the Minecraft server, creates the server configuration files, and installs Minecraft as a `systemd` service so the server starts automatically after reboot.

## Requirements

This project was tested from a WSL Ubuntu environment with the following tools:

* AWS CLI v2
* Terraform
* Git
* nmap
* zip

The user must also have AWS Learner Lab credentials configured for the AWS CLI. In the Learner Lab environment, the AWS CLI credentials can be copied from the lab details page and placed into:

```bash
~/.aws/credentials
```

The credentials file should use this general format:

```ini
[default]
aws_access_key_id=YOUR_ACCESS_KEY
aws_secret_access_key=YOUR_SECRET_KEY
aws_session_token=YOUR_SESSION_TOKEN
```

The AWS config file should be located at:

```bash
~/.aws/config
```

Example:

```ini
[default]
region=us-east-1
output=json
```

Before running Terraform, confirm that the AWS CLI works:

```bash
aws sts get-caller-identity
```

## Pipeline Overview

The automation pipeline works in the following order:

```text
Local WSL machine
    |
    | terraform init / terraform apply
    v
AWS EC2 instance, security group, and instance profile
    |
    | AWS Systems Manager Run Command
    v
Minecraft installation and systemd service configuration
    |
    | nmap scan
    v
Verify Minecraft is reachable on TCP port 25565
```

## Repository Structure

```text
minecraft-iac/
├── README.md
├── scripts/
│   ├── configure_minecraft.sh
│   └── run_configure.sh
└── terraform/
    ├── provider.tf
    ├── variables.tf
    ├── main.tf
    ├── iam.tf
    └── outputs.tf
```

## Terraform Infrastructure

Terraform provisions the AWS infrastructure required for the Minecraft server. The main resources include:

* An EC2 instance running Amazon Linux 2023
* A security group allowing inbound TCP traffic on port 25565
* A public IP address for connecting to the Minecraft server
* An existing AWS Learner Lab instance profile for Systems Manager access

The Terraform files are located in the `terraform/` directory.

## Minecraft Configuration

The Minecraft server is configured by the script:

```bash
scripts/configure_minecraft.sh
```

This script performs the following tasks:

* Installs Java 21 and Python 3
* Creates a dedicated `minecraft` system user
* Downloads Minecraft server version `1.21.1`
* Accepts the Minecraft EULA
* Writes `server.properties`
* Creates a `systemd` service named `minecraft.service`
* Enables the service to start automatically after reboot
* Restarts the service after configuration

The server is configured to listen on TCP port `25565`.

## Commands to Run

Clone the repository:

```bash
git clone https://github.com/dmacomb/minecraft-iac.git
cd minecraft-iac
```

Verify AWS CLI access:

```bash
aws sts get-caller-identity
```

Initialize Terraform:

```bash
cd terraform
terraform init
```

Format and validate the Terraform files:

```bash
terraform fmt
terraform validate
```

Review the planned infrastructure changes:

```bash
terraform plan
```

Provision the AWS resources:

```bash
terraform apply
```

When prompted, type:

```text
yes
```

After Terraform completes, view the output values:

```bash
terraform output
```

Return to the project root:

```bash
cd ..
```

Run the Minecraft configuration script through AWS Systems Manager:

```bash
./scripts/run_configure.sh
```

This script retrieves the Terraform output values, waits for the EC2 instance to appear in Systems Manager, and sends the Minecraft configuration script to the instance using AWS Systems Manager Run Command.

## Verification

After the configuration script finishes, get the public IP address from Terraform:

```bash
cd terraform
PUBLIC_IP=$(terraform output -raw public_ip)
echo $PUBLIC_IP
```

Run the required nmap scan:

```bash
nmap -sV -Pn -p T:25565 $PUBLIC_IP
```

A successful result should show TCP port `25565` as open and identify the service as Minecraft.

Example:

```text
25565/tcp open  minecraft
```

## Connecting to the Minecraft Server

Once the server is running, open Minecraft and connect to the server using the EC2 instance public IP address.

Example:

```text
<public_ip>:25565
```

The server uses the default Minecraft port:

```text
25565
```

## Cleanup

After the demo and recording are complete, the AWS resources can be removed with Terraform:

```bash
cd terraform
terraform destroy
```

When prompted, type:

```text
yes
```

This will terminate the EC2 instance and remove the Terraform-managed AWS resources.

## Notes

This project does not require SSH access to the EC2 instance. Configuration is handled through AWS Systems Manager.

This project does not use EC2 `user_data`.

The AWS Management Console is not required for the final demo, except for retrieving temporary Learner Lab credentials.

AWS credentials and Terraform state files should not be committed to the repository.

## Sources

* AWS Systems Manager Run Command Documentation: https://docs.aws.amazon.com/systems-manager/latest/userguide/run-command.html
* AWS CLI Documentation: https://docs.aws.amazon.com/cli/
* Terraform AWS Provider Documentation: https://registry.terraform.io/providers/hashicorp/aws/latest/docs
* Terraform Documentation: https://developer.hashicorp.com/terraform/docs
* Minecraft Server Download/Version Manifest: https://piston-meta.mojang.com/mc/game/version_manifest_v2.json
