<#
.SYNOPSIS
  Automatically locates the running Veridox Bastion EC2 instance and syncs
  the Ansible repository files into /opt/ansible via AWS SSM.

.EXAMPLE
  .\scripts\sync-ansible-to-bastion.ps1
  .\scripts\sync-ansible-to-bastion.ps1 -Environment prod -Branch main
#>
param(
  [ValidateSet("dev", "prod")]
  [string]$Environment = "dev",

  [string]$Region = "ap-southeast-2",

  [string]$RepoUrl = "https://github.com/Animesh973/ansible-platform.git",

  [string]$Branch = "terraform",

  [string]$TargetDir = "/opt/ansible"
)

$ErrorActionPreference = "Stop"
$ProjectName = "veridox-$Environment"

Write-Host "Looking up running Bastion for $ProjectName in $Region..." -ForegroundColor Cyan
$InstanceId = aws ec2 describe-instances `
  --region $Region `
  --filters `
    "Name=instance-state-name,Values=running" `
    "Name=tag:Project,Values=$ProjectName" `
    "Name=tag:Environment,Values=$Environment" `
    "Name=tag:Role,Values=Bastion" `
  --query "Reservations[].Instances[] | sort_by(@, &LaunchTime) | [-1].InstanceId" `
  --output text

if (-not $InstanceId -or $InstanceId -eq "None") {
  throw "No running Bastion EC2 instance found for Project=$ProjectName, Environment=$Environment."
}

$PublicIp = aws ec2 describe-instances `
  --region $Region `
  --instance-ids $InstanceId `
  --query "Reservations[0].Instances[0].PublicIpAddress" `
  --output text

Write-Host "Found Bastion: $InstanceId (Public IP: $PublicIp)" -ForegroundColor Green

$PingStatus = aws ssm describe-instance-information `
  --region $Region `
  --filters "Key=InstanceIds,Values=$InstanceId" `
  --query "InstanceInformationList[0].PingStatus" `
  --output text

if ($PingStatus -ne "Online") {
  throw "Bastion $InstanceId SSM PingStatus is '$PingStatus' (expected 'Online')."
}

$Payload = @{
  commands = @(
    "set -eu",
    "mkdir -p $TargetDir/collections $TargetDir/logs $TargetDir/playbooks $TargetDir/roles",
    "rm -rf /tmp/ansible-platform-sync",
    "git clone --branch '$Branch' --depth 1 '$RepoUrl' /tmp/ansible-platform-sync",
    "cp -r /tmp/ansible-platform-sync/ansible/. $TargetDir/",
    "chown -R ubuntu:ubuntu $TargetDir",
    "chmod +x $TargetDir/scripts/run-with-report.sh 2>/dev/null || true",
    "if [ -f $TargetDir/config/logrotate-ansible ]; then cp $TargetDir/config/logrotate-ansible /etc/logrotate.d/ansible; fi",
    "rm -rf /tmp/ansible-platform-sync",
    "/opt/ansible-venv/bin/pip install -q junit-xml",
    "echo '=== Synced Playbooks ==='",
    "ls -1 $TargetDir/playbooks",
    "echo '=== Syntax Checks ==='",
    "su - ubuntu -c 'cd $TargetDir && ansible-playbook --syntax-check playbooks/playbook.yml && ansible-playbook --syntax-check playbooks/rollback.yml'"
  )
} | ConvertTo-Json -Compress

$TmpJson = Join-Path $env:TEMP "ssm-sync-ansible-$Environment.json"
Set-Content -Path $TmpJson -Value $Payload -Encoding Ascii

try {
  Write-Host "Sending SSM sync command to $InstanceId ($TargetDir)..." -ForegroundColor Cyan
  $CommandId = aws ssm send-command `
    --region $Region `
    --instance-ids $InstanceId `
    --document-name "AWS-RunShellScript" `
    --parameters "file://$($TmpJson -replace '\\','/')" `
    --query "Command.CommandId" `
    --output text

  aws ssm wait command-executed `
    --region $Region `
    --command-id $CommandId `
    --instance-id $InstanceId

  $Result = aws ssm get-command-invocation `
    --region $Region `
    --command-id $CommandId `
    --instance-id $InstanceId `
    --output json | ConvertFrom-Json

  Write-Host $Result.StandardOutputContent
  if ($Result.Status -ne "Success") {
    Write-Error $Result.StandardErrorContent
    exit 1
  }

  Write-Host "Sync completed successfully on $InstanceId ($PublicIp) -> $TargetDir" -ForegroundColor Green
}
finally {
  Remove-Item -Path $TmpJson -ErrorAction SilentlyContinue
}
