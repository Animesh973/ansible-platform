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
`playbooks/playbook.yml` enforces strict order: `pre_tasks` → `meta/main.yml` deps → `roles` → `flush_handlers` → pre-deployment AWS infra checks (`validate_infra.yml`) → `backend` → `frontend` → `grafana` → `verify.yml`.
Run a single phase with tags:
```bash
ansible-playbook playbooks/playbook.yml --tags backend
ansible-playbook playbooks/playbook.yml --tags "frontend,verify"
```

## Advanced Deployment Strategies (Versioning, Batch Size & Rollback)
- **Pin a version (immutable ECR commit SHA tag):**
  ```bash
  ./scripts/run-with-report.sh dev playbooks/playbook.yml -e image_tag=<git-sha> --vault-id dev@prompt
  ```
- **Override rolling batch size per tier:**
  ```bash
  ./scripts/run-with-report.sh dev playbooks/playbook.yml -e backend_deploy_batch_size=1 -e frontend_deploy_batch_size="50%" --vault-id dev@prompt
  ```
- **Inspect version state & history on an EC2 host:**
  ```bash
  cat /opt/veridox/backend/release_state.json
  cat /opt/veridox/backend/releases.log
  docker images veridox-backend
  ```
- **Automatic rollback:** Built into `roles/docker_app/tasks/main.yml` (`block`/`rescue`). Before overwriting a running container, its image ID is tagged locally as `<container_name>:previous`. If deployment or health check fails, Ansible restores `:previous`, re-verifies HTTP `200`, logs `ROLLED_BACK`, and fails the play to stop further hosts.
- **Manual rollback:**
  ```bash
  # Restore local :previous backup
  ./scripts/run-with-report.sh dev playbooks/rollback.yml -e target_role=backend -e use_local_previous=true --vault-id dev@prompt

  # Or roll back to a specific ECR tag
  ./scripts/run-with-report.sh prod playbooks/rollback.yml -e target_role=backend -e image_tag=<good-git-sha> --vault-id prod@prompt
  ```

## Logging & Execution Reporting (Item 1)
On the Bastion control node (install `ansible.posix` + `junit-xml` once if not yet installed):
```bash
ansible-galaxy collection install -r requirements.yml
/opt/ansible-venv/bin/pip install junit-xml

# Run any playbook with timestamped log, JUnit XML report, and text summary
chmod +x scripts/run-with-report.sh
./scripts/run-with-report.sh dev playbooks/playbook.yml --check --diff --vault-id dev@prompt
./scripts/run-with-report.sh dev playbooks/playbook.yml --vault-id dev@prompt

# Enable weekly log rotation (keep 4 compressed copies)
sudo cp config/logrotate-ansible /etc/logrotate.d/ansible
```
Outputs are saved under `logs/ansible-<env>-<timestamp>.log` and `logs/reports/` (gitignored; `hide_task_arguments = True` prevents secret leakage into JUnit XML).
