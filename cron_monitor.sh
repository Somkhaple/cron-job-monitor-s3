#!/bin/bash

# ============================================================
# Project : Cron Job Monitor with S3 Log Archival
# Author  : Som Khaple
# GitHub  : github.com/Somkhaple/cron-job-monitor-s3
# Purpose : Monitors critical cron jobs, detects failures,
#           logs results locally and archives logs to S3.
#           Sends SNS alert if any cron job fails or misses.
# ============================================================

# ---------- CONFIG (edit these before running) ----------
S3_BUCKET="som-cron-monitor-logs"
S3_PREFIX="cron-logs"
REGION="ap-south-1"
SNS_TOPIC_ARN="arn:aws:sns:ap-south-1:YOUR_ACCOUNT_ID:cron-job-alerts"
LOG_DIR="/var/log/cron_monitor"
REPORT_FILE="$LOG_DIR/cron_report_$(date '+%Y%m%d_%H%M%S').log"
SCRIPT_LOG="$LOG_DIR/monitor.log"
HOSTNAME=$(hostname)
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
ALERT_NEEDED=false

# List of cron jobs to monitor (add your actual job names here)
CRON_JOBS=(
    "backup_db.sh"
    "sync_reports.sh"
    "cleanup_tmp.sh"
    "health_check.sh"
)
# --------------------------------------------------------

# Create log directory if it doesn't exist
mkdir -p "$LOG_DIR"

log() {
    echo "[$TIMESTAMP] $1" | tee -a "$SCRIPT_LOG"
}

log "===== Cron Job Monitor started on $HOSTNAME ====="

# Write report header
cat <<EOF > "$REPORT_FILE"
============================================================
Cron Job Monitor Report
Host      : $HOSTNAME
Generated : $TIMESTAMP
============================================================

EOF

# ---- Check each cron job status ----
FAILED_JOBS=()
MISSING_JOBS=()
HEALTHY_JOBS=()

for JOB in "${CRON_JOBS[@]}"; do

    # Check if job is currently running
    if pgrep -f "$JOB" > /dev/null 2>&1; then
        STATUS="RUNNING"
        HEALTHY_JOBS+=("$JOB")
        log "OK     : $JOB is running"
        echo "  [OK]      $JOB — currently running" >> "$REPORT_FILE"

    # Check if job ran successfully in last 24 hours via syslog
    elif grep -q "$JOB" /var/log/syslog 2>/dev/null || \
         grep -q "$JOB" /var/log/cron 2>/dev/null; then

        # Check if last run had errors
        LAST_EXIT=$(grep "$JOB" /var/log/syslog 2>/dev/null | \
                    grep -i "error\|failed\|killed" | tail -1)

        if [ -n "$LAST_EXIT" ]; then
            STATUS="FAILED"
            FAILED_JOBS+=("$JOB")
            ALERT_NEEDED=true
            log "FAILED : $JOB — last run had errors"
            echo "  [FAILED]  $JOB — errors detected in last run" >> "$REPORT_FILE"
            echo "            $LAST_EXIT" >> "$REPORT_FILE"
        else
            STATUS="OK"
            HEALTHY_JOBS+=("$JOB")
            log "OK     : $JOB ran successfully"
            echo "  [OK]      $JOB — completed successfully" >> "$REPORT_FILE"
        fi

    else
        # Job not found in logs — possibly missed
        STATUS="MISSING"
        MISSING_JOBS+=("$JOB")
        ALERT_NEEDED=true
        log "MISSING: $JOB — not found in cron logs"
        echo "  [MISSING] $JOB — no recent execution found" >> "$REPORT_FILE"
    fi

done

# ---- Write summary to report ----
cat <<EOF >> "$REPORT_FILE"

------------------------------------------------------------
SUMMARY
------------------------------------------------------------
Total jobs monitored : ${#CRON_JOBS[@]}
Healthy              : ${#HEALTHY_JOBS[@]}
Failed               : ${#FAILED_JOBS[@]}
Missing              : ${#MISSING_JOBS[@]}

Failed jobs  : ${FAILED_JOBS[*]:-None}
Missing jobs : ${MISSING_JOBS[*]:-None}
============================================================
EOF

log "Report generated: $REPORT_FILE"

# ---- Upload report to S3 ----
S3_KEY="$S3_PREFIX/$(date '+%Y/%m/%d')/$(basename $REPORT_FILE)"

aws s3 cp "$REPORT_FILE" "s3://$S3_BUCKET/$S3_KEY" \
    --region "$REGION" \
    --storage-class STANDARD_IA

if [ $? -eq 0 ]; then
    log "Report archived to S3: s3://$S3_BUCKET/$S3_KEY"
else
    log "ERROR: Failed to upload report to S3"
fi

# ---- Send SNS alert if any jobs failed or missing ----
if [ "$ALERT_NEEDED" = true ]; then
    log "ALERT: Issues detected. Sending SNS notification."

    MESSAGE="ALERT: Cron Job Issues Detected on $HOSTNAME
Time     : $TIMESTAMP
Host     : $HOSTNAME

Failed jobs  : ${FAILED_JOBS[*]:-None}
Missing jobs : ${MISSING_JOBS[*]:-None}

Full report : s3://$S3_BUCKET/$S3_KEY

Action: Please investigate the failed/missing cron jobs immediately."

    aws sns publish \
        --topic-arn "$SNS_TOPIC_ARN" \
        --subject "ALERT: Cron Job Failure on $HOSTNAME" \
        --message "$MESSAGE" \
        --region "$REGION"

    log "SNS alert sent successfully."
else
    log "Status: All cron jobs healthy. No alert needed."
fi

# ---- Clean up local logs older than 30 days ----
find "$LOG_DIR" -name "cron_report_*.log" -mtime +30 -delete
log "Old local reports cleaned up (>30 days)"

log "===== Cron Job Monitor completed ====="
