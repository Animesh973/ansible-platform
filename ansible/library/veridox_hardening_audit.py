#!/usr/bin/python
from ansible.module_utils.basic import AnsibleModule
import os, shutil, stat, subprocess

def run(cmd):
    p = subprocess.run(cmd, capture_output=True, text=True)
    return p.returncode, p.stdout.strip()

def main():
    module = AnsibleModule(
        argument_spec=dict(
            min_score=dict(type="int", default=80),
            max_root_disk_pct=dict(type="int", default=85),
            fail_on_non_compliant=dict(type="bool", default=False),
            required_services=dict(
                type="list", elements="str",
                default=["ssh", "docker", "fail2ban", "auditd", "chrony", "unattended-upgrades"],
            ),
        ),
        supports_check_mode=True,
    )

    checks = {}

    # 1. SSH checks
    rc, out = run(["sshd", "-T"])
    cfg = dict(line.split(None, 1) for line in out.splitlines() if " " in line) if rc == 0 else {}
    checks["ssh_no_root"] = cfg.get("permitrootlogin") == "no"
    checks["ssh_max_auth_tries"] = int(cfg.get("maxauthtries", "99")) <= 4

    # 2. Firewall
    rc, out = run(["ufw", "status"])
    checks["ufw_active"] = (rc == 0 and "Status: active" in out)

    # 3. Required systemd services
    for svc in module.params["required_services"]:
        rc, out = run(["systemctl", "is-active", svc])
        checks[f"svc_{svc}"] = (rc == 0 and out == "active")

    # 4. Kernel sysctl
    rc, out = run(["sysctl", "-n", "net.ipv4.tcp_syncookies"])
    checks["sysctl_syncookies"] = (rc == 0 and out == "1")
    rc, out = run(["sysctl", "-n", "net.ipv4.conf.all.rp_filter"])
    checks["sysctl_rp_filter"] = (rc == 0 and out == "1")

    # 5. Sensitive file permissions & auditd rules
    checks["shadow_mode_0640"] = os.path.exists("/etc/shadow") and oct(stat.S_IMODE(os.stat("/etc/shadow").st_mode)) == "0o640"
    checks["audit_rules_present"] = os.path.exists("/etc/audit/rules.d/veridox.rules")

    # 6. Root disk usage
    usage = shutil.disk_usage("/")
    used_pct = round((usage.used / usage.total) * 100, 1)
    checks["root_disk_ok"] = used_pct <= module.params["max_root_disk_pct"]

    passed = sum(1 for v in checks.values() if v)
    failed_checks = [k for k, v in checks.items() if not v]
    score = round((passed / len(checks)) * 100, 1)
    compliant = score >= module.params["min_score"]

    result = dict(
        changed=False,
        compliant=compliant,
        score_percent=score,
        passed_count=passed,
        total_checks=len(checks),
        root_disk_used_pct=used_pct,
        checks=checks,
        failed_checks=failed_checks,
    )

    if module.params["fail_on_non_compliant"] and not compliant:
        module.fail_json(msg=f"Compliance score {score}% < {module.params['min_score']}%", **result)
    module.exit_json(**result)

if __name__ == "__main__":
    main()