# INT333 • HomeLoanAI deployment

Terraform provisions a single Ubuntu 24.04 EC2 instance. Ansible bootstraps Puppet and runs the manifest locally. Puppet installs Docker, Compose, Apache, Nagios Core and monitoring plugins. Ansible deploys the current Git commit and activates the Nagios checks. This lab uses standalone Puppet. A separate Puppet server and external outage monitoring are future work.

## 1. Provision the host

Use Bash on Linux or WSL with Git, Terraform 1.5+, Ansible Core, SSH and AWS credentials. Run from the repository root. Use an existing EC2 key pair and public subnet in the same region. Replace the example inputs. Review costs for the t3.medium, 20 GiB disk and public IP before applying.

```bash
export TF_VAR_region=ap-south-1
export TF_VAR_key_name=my-ec2-key
export TF_VAR_subnet_id=subnet-REPLACE
export TF_VAR_admin_ip=203.0.113.10   # your public IPv4, without /32
KEY="$HOME/.ssh/my-ec2-key.pem"
chmod 600 "$KEY"
terraform -chdir=devops/terraform init
terraform -chdir=devops/terraform validate
terraform -chdir=devops/terraform plan
terraform -chdir=devops/terraform apply
IP=$(terraform -chdir=devops/terraform output -raw public_ip)
ssh -i "$KEY" ubuntu@"$IP" true
```

Wait for SSH and verify the host fingerprint against the EC2 console system log on first connection. Keep Terraform state private and retain it for teardown.

## 2. Configure and deploy

Revoke the keys previously committed to Compose. Use a new key, and keep it out of Git and frontend builds. The app initializes Supabase on startup. Both build inputs are required. Use a publishable key or a legacy anon key. The backend receives GEMINI_API_KEY under the environment name expected by server.js. Docker administrators can inspect container variables.

```bash
read -rp "Supabase project URL: " VITE_SUPABASE_URL
read -rsp "Supabase publishable key: " VITE_SUPABASE_ANON_KEY && echo
export VITE_SUPABASE_URL VITE_SUPABASE_ANON_KEY
read -rsp "New Gemini key: " GEMINI_API_KEY && echo
read -rsp "Nagios password (12+ characters): " NAGIOS_PASSWORD && echo
export GEMINI_API_KEY NAGIOS_PASSWORD
ansible-playbook -i "$IP," -u ubuntu --private-key "$KEY" devops/ansible/deploy.yml
unset GEMINI_API_KEY NAGIOS_PASSWORD
```

Rerun this step after committing updates. Ansible sends HEAD, so local uncommitted edits are excluded. The temporary source is removed after the build. Containers restart on reboot.

For a frontend-only rebuild on an existing installation, export the two Supabase values above and run the following from the controller. This skips server setup, backend replacement and Nagios changes. Verify rendering in a browser after deployment because the HTTP checks do not execute JavaScript.

```bash
ansible-playbook -i "$IP," -u ubuntu --private-key "$KEY" devops/ansible/deploy.yml -e frontend_only=true
```

## 3. Demonstrate and monitor

Only SSH from the controller IP is allowed inbound. Keep this tunnel open while testing.

```bash
ssh -N -i "$KEY" -L 4173:127.0.0.1:4173 -L 8080:127.0.0.1:80 ubuntu@"$IP"
```

- Open [HomeLoanAI](http://127.0.0.1:4173/) and try a sample application with fictional data. Send one AI request to test the actual key and model.
- Open [Nagios Core](http://127.0.0.1:8080/nagios4/) as **nagiosadmin**. The Ubuntu package uses /nagios4/ for the dashboard. Under Services, find **homeloan-ec2** and allow a few minutes for results.
- The web check looks for the page title. The API check expects Express to return 404 and “Cannot GET /api/gemini” on the POST-only route. It detects a broken proxy or stopped backend without calling Gemini. Disk and load checks run locally. If EC2 stops completely, the dashboard also stops.
- For a demo, capture the Terraform output, Puppet task and Ansible recap, running containers and Nagios results. Hide credentials and IPs in screenshots.

In another shell with KEY and IP set, inspect the deployment using

```bash
ssh -i "$KEY" ubuntu@"$IP" 'sudo docker ps && sudo systemctl is-active docker nagios4 apache2'
```

## 4. Clean up

Close the tunnel with Ctrl+C. In the original shell, review the deletion plan and confirm only when finished with the lab.

```bash
terraform -chdir=devops/terraform destroy
```
