# Veridox Ansible Control Node — SSH Connectivity (Item 8)

## Security Groups Already Configured
Terraform allows SSH (`TCP 22`) from `veridox-*-bastion-sg` to:
- `frontend_ec2` (`frontend_ssh_from_bastion`)
- `backend_ec2` (`backend_ssh_from_bastion`)
- `grafana_ec2` (`grafana_ssh_from_bastion`)

## Option 1 (Recommended — no private key stored on Bastion): SSH Agent Forwarding
From your local machine:
```bash
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/devops-key.pem
ssh -A ubuntu@<BASTION_PUBLIC_IP>
```
*(When using `-A` forwarding, run Ansible with `ANSIBLE_PRIVATE_KEY_FILE=""` or comment out `private_key_file` in `ansible.cfg`.)*

## Option 2: Copy `devops-key.pem` to the Bastion Control Node
```bash
scp -i ~/.ssh/devops-key.pem ~/.ssh/devops-key.pem ubuntu@<BASTION_PUBLIC_IP>:~/.ssh/devops-key.pem
ssh -i ~/.ssh/devops-key.pem ubuntu@<BASTION_PUBLIC_IP> "chmod 700 ~/.ssh && chmod 600 ~/.ssh/devops-key.pem"
```

> **Never commit `*.pem` or `.vault_pass` files to Git.** Both are ignored in `.gitignore`.

## Test Dynamic AWS EC2 Inventory & SSH Connectivity (Items 7 & 8)
On the Bastion inside `/opt/ansible`:
```bash
# Install collections (already pre-installed on Bastion by Terraform)
ansible-galaxy collection install -r requirements.yml

# Verify dynamic discovery and auto-generated groups (DEV is default in ansible.cfg)
ansible-inventory --graph
ansible-inventory --list

# Ping all discovered DEV EC2 instances (frontend, backend, grafana)
ansible all -m ping

# Target one role or switch to PROD explicitly
ansible role_backend -m ping
ansible-inventory -i inventories/prod/aws_ec2.yml --graph
```

## Role Dependencies & Execution Order (Item 2)
```text
common (allow_duplicates: false)
  ├── backend   ──(include_role)──▶ docker_app (allow_duplicates: true)
  ├── frontend  ──(include_role)──▶ docker_app (allow_duplicates: true)
  └── grafana
```
`playbooks/site.yml` enforces strict order: `pre_tasks` → `meta/main.yml` deps → `roles` → `flush_handlers` → `verify.yml` (`common` → `backend` → `frontend` → `grafana` → `verify`).
Run a single phase with tags:
```bash
ansible-playbook playbooks/site.yml --tags backend
ansible-playbook playbooks/site.yml --tags "frontend,verify"
```

## Logging & Execution Reporting (Item 1)
On the Bastion control node (install `ansible.posix` + `junit-xml` once if not yet installed):
```bash
ansible-galaxy collection install -r requirements.yml
/opt/ansible-venv/bin/pip install junit-xml

# Run any playbook with timestamped log, JUnit XML report, and text summary
chmod +x scripts/run-with-report.sh
./scripts/run-with-report.sh dev playbooks/site.yml --check --diff --vault-id dev@prompt
./scripts/run-with-report.sh dev playbooks/site.yml --vault-id dev@prompt

# Enable weekly log rotation (keep 4 compressed copies)
sudo cp config/logrotate-ansible /etc/logrotate.d/ansible
```
Outputs are saved under `logs/ansible-<env>-<timestamp>.log` and `logs/reports/` (gitignored; `hide_task_arguments = True` prevents secret leakage into JUnit XML).
