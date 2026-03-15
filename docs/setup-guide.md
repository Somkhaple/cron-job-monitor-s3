# AWS Setup Guide

Follow these steps once before running the script.

---

## Step 1 — Create S3 Bucket

```bash
aws s3api create-bucket \
  --bucket som-cron-monitor-logs \
  --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1
```

Enable versioning (good practice):
```bash
aws s3api put-bucket-versioning \
  --bucket som-cron-monitor-logs \
  --versioning-configuration Status=Enabled
```

---

## Step 2 — Create SNS Topic and subscribe your email

```bash
aws sns create-topic --name cron-job-alerts --region ap-south-1
```

```bash
aws sns subscribe \
  --topic-arn arn:aws:sns:ap-south-1:YOUR_ACCOUNT_ID:cron-job-alerts \
  --protocol email \
  --notification-endpoint your-email@gmail.com \
  --region ap-south-1
```

Go to your inbox and click **Confirm subscription**.

---

## Step 3 — Create IAM user with least-privilege permissions

1. Go to AWS Console → IAM → Users → **Create user**
2. Name: `cron-monitor-user`
3. Attach the policy in `docs/iam-policy.json` as an inline policy
4. Replace `YOUR_ACCOUNT_ID` in the policy with your actual AWS account ID
5. Create access keys and configure AWS CLI:

```bash
aws configure
```

---

## Step 4 — Edit the CONFIG section in cron_monitor.sh

```bash
S3_BUCKET="som-cron-monitor-logs"
SNS_TOPIC_ARN="arn:aws:sns:ap-south-1:YOUR_ACCOUNT_ID:cron-job-alerts"
REGION="ap-south-1"

# Add your actual cron job names
CRON_JOBS=(
    "your_job1.sh"
    "your_job2.sh"
)
```

---

## Step 5 — Deploy and test

```bash
chmod +x cron_monitor.sh
./cron_monitor.sh
```

---

## Step 6 — Schedule with cron (runs every hour)

```bash
crontab -e
```

Add this line:
```
0 * * * * /home/ec2-user/cron_monitor.sh >> /var/log/cron_monitor/monitor.log 2>&1
```

---

## Step 7 — Verify S3 archival

```bash
aws s3 ls s3://som-cron-monitor-logs/cron-logs/ --recursive
```

You should see your report files organized by date:
```
cron-logs/2026/03/15/cron_report_20260315_120000.log
```

---

## Testing — Simulate a missing job alert

```bash
# Temporarily add a fake job name to CRON_JOBS list
# e.g. "fake_job.sh"
# Run the script — it will detect it as MISSING and send SNS alert
./cron_monitor.sh
```

Check your email for the SNS alert.
