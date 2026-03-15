# Cron Job Monitor with S3 Log Archival

A production-grade Shell script that monitors critical cron jobs on EC2, detects failures and missing executions, archives detailed reports to AWS S3, and fires real-time SNS email alerts when issues are detected.

Built from real-world experience monitoring 50+ cron jobs in enterprise production environments.

---

## Architecture

```
Cron Jobs on EC2  →  Shell Script  →  Detect Failed/Missing Jobs
                           |
                           ├──→  Generate Report  →  Archive to S3
                           |
                           └──→  SNS Email Alert (if failure detected)
```

---

## AWS Services Used

| Service | Purpose |
|---|---|
| Amazon EC2 | Hosts cron jobs and the monitoring script |
| Amazon S3 | Archives daily monitoring reports (STANDARD_IA storage class) |
| Amazon SNS | Delivers email alerts when jobs fail or go missing |
| IAM | Least-privilege policy — S3 write + SNS publish only |

---

## Features

- Monitors multiple cron jobs in a single run
- Detects three states: `RUNNING`, `FAILED`, `MISSING`
- Generates a structured report with full summary
- Archives reports to S3 organized by date (`cron-logs/YYYY/MM/DD/`)
- Uses `STANDARD_IA` S3 storage class to minimize cost
- Sends SNS email with failed/missing job names and S3 report link
- Auto-cleans local reports older than 30 days
- Fully configurable — just edit the `CRON_JOBS` array

---

## Project Structure

```
cron-job-monitor-s3/
├── cron_monitor.sh         # Main monitoring script
├── docs/
│   ├── setup-guide.md      # Full AWS setup instructions
│   └── iam-policy.json     # Least-privilege IAM policy
├── .gitignore
└── README.md
```

---

## Quick Start

### Prerequisites
- AWS CLI installed and configured on EC2
- S3 bucket created (see `docs/setup-guide.md`)
- SNS topic created with email subscription confirmed
- IAM user with policy from `docs/iam-policy.json`

### 1. Clone the repo
```bash
git clone https://github.com/Somkhaple/cron-job-monitor-s3.git
cd cron-job-monitor-s3
```

### 2. Edit CONFIG section in `cron_monitor.sh`
```bash
S3_BUCKET="som-cron-monitor-logs"
SNS_TOPIC_ARN="arn:aws:sns:ap-south-1:YOUR_ACCOUNT_ID:cron-job-alerts"
REGION="ap-south-1"

CRON_JOBS=(
    "backup_db.sh"
    "sync_reports.sh"
)
```

### 3. Deploy
```bash
chmod +x cron_monitor.sh
./cron_monitor.sh
```

### 4. Schedule with cron (every hour)
```bash
crontab -e
# Add:
0 * * * * /home/ec2-user/cron_monitor.sh >> /var/log/cron_monitor/monitor.log 2>&1
```

For full AWS setup see [`docs/setup-guide.md`](docs/setup-guide.md).

---

## Sample Report Output

```
============================================================
Cron Job Monitor Report
Host      : ip-172-31-10-25
Generated : 2026-03-15 12:00:01
============================================================

  [OK]      backup_db.sh — completed successfully
  [OK]      sync_reports.sh — currently running
  [FAILED]  cleanup_tmp.sh — errors detected in last run
  [MISSING] health_check.sh — no recent execution found

------------------------------------------------------------
SUMMARY
------------------------------------------------------------
Total jobs monitored : 4
Healthy              : 2
Failed               : 1
Missing              : 1

Failed jobs  : cleanup_tmp.sh
Missing jobs : health_check.sh
============================================================
```

---

## S3 Report Structure

```
s3://som-cron-monitor-logs/
└── cron-logs/
    └── 2026/
        └── 03/
            └── 15/
                ├── cron_report_20260315_120001.log
                └── cron_report_20260315_130001.log
```

---

## Skills Demonstrated

`Shell Scripting` · `AWS S3` · `AWS SNS` · `IAM Least Privilege` · `Cron Automation` · `Log Analysis` · `Alerting Pipelines` · `Linux` · `Production Monitoring`

---

## Author

**Som Khaple** — Application & Technical Support Engineer | SRE-Focused

- LinkedIn: [linkedin.com/in/somkhaple](https://linkedin.com/in/somkhaple)
- GitHub: [github.com/Somkhaple](https://github.com/Somkhaple)
- Email: somkhaple7@gmail.com
