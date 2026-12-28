# Ansible Vault Setup Guide (Item 3)

Sensitive values are separated from non-secret `vars.yml` using **Ansible Vault** with separate Vault IDs per environment (`dev` and `prod`).
All tasks that consume secrets (`docker_app`, `grafana`) already set `no_log: true` so secrets never leak into `ansible/logs/ansible.log`.

## 1. Create Encrypted Vault Files (run on the Bastion Control Node)

```bash
cd /opt/ansible

# DEV vault (separate password from PROD)
cp inventories/dev/group_vars/all/vault.yml.example inventories/dev/group_vars/all/vault.yml
# Edit values first, then encrypt:
ansible-vault encrypt --vault-id dev@prompt inventories/dev/group_vars/all/vault.yml

# PROD vault
cp inventories/prod/group_vars/all/vault.yml.example inventories/prod/group_vars/all/vault.yml
ansible-vault encrypt --vault-id prod@prompt inventories/prod/group_vars/all/vault.yml
```

Verify the file starts with `$ANSIBLE_VAULT;1.1;AES256` before committing `vault.yml`.

## 2. Everyday Vault Commands

```bash
# View encrypted secrets
ansible-vault view --vault-id dev@prompt inventories/dev/group_vars/all/vault.yml

# Edit encrypted secrets safely in-place
ansible-vault edit --vault-id dev@prompt inventories/dev/group_vars/all/vault.yml

# Rotate / change the Vault password
ansible-vault rekey --vault-id dev@prompt inventories/dev/group_vars/all/vault.yml
```

## 3. Run Playbooks with Vault

```bash
# Interactive prompt
ansible-playbook -i inventories/dev playbooks/site.yml --vault-id dev@prompt

# Non-interactive (CI/CD or automated control node)
# Store password in ~/.vault_pass (chmod 600, gitignored)
chmod 600 ~/.vault_pass
ansible-playbook -i inventories/dev playbooks/site.yml --vault-id dev@~/.vault_pass

# PROD
ansible-playbook -i inventories/prod playbooks/site.yml --vault-id prod@prompt
```
