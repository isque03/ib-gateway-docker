# Auto Check Roll Status Job - Setup Complete

## What Was Created

1. **Python Automation Script**: `PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/auto_check_roll_status.py`
   - Uses pexpect to automate the interactive_update_roll_status script
   - Handles all prompts automatically:
     - Selects mode 3 (fully automated rolls)
     - Accepts default days ahead
     - Accepts default roll parameters
     - Processes roll state menus and selects "Force" when available
     - Handles confirmation and forward-fill prompts

2. **Bash Wrapper Script**: `PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/auto_check_roll_status`
   - Executable bash script that calls the Python automation script
   - Follows the same pattern as other job scripts

## How to Use

### Step 1: Rebuild the Base Image

Since we added new files to the pysystemtrade source, rebuild the base image:

```bash
cd PYSYS_STAGING
./build-gcp.sh
```

This will:
- Build `veloxly/pysystemtrade:latest` with the new scripts
- Tag and push to GCP registry

### Step 2: Rebuild the Job Image

```bash
cd ib-gateway-docker
./build-job.sh
```

This will:
- Build `veloxly/pysystemtrade-gcsfuse-job:latest` extending the updated base image

### Step 3: Update docker-compose.yml

Edit `ib-gateway-docker/docker-compose.pysys-gcs.yml` and change the `JOB_COMMAND`:

```yaml
pysystemtrade-job:
  environment:
    JOB_COMMAND: "auto_check_roll_status"  # Changed from "run_capital_update"
    DO_CONNECTIVITY_CHECK: "true"
```

### Step 4: Run the Job

```bash
cd ib-gateway-docker
docker compose -f docker-compose.pysys-gcs.yml up pysystemtrade-job
```

## How It Works

1. The container's `entrypoint.sh` receives `JOB_COMMAND=auto_check_roll_status`
2. It validates the command exists in `$SCRIPT_PATH` (which is `/pysystemtrade/sysproduction/linux/scripts/`)
3. It executes: `. "$SCRIPT_PATH/auto_check_roll_status"`
4. The bash wrapper sources `~/.profile` (sets up environment) and runs the Python script
5. The Python script uses pexpect to automate the interactive_update_roll_status script

## Verification

To verify the scripts are in place:

```bash
ls -la PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/auto_check_roll_status*
```

You should see both:
- `auto_check_roll_status` (bash wrapper, executable)
- `auto_check_roll_status.py` (Python script, executable)

## Dependencies

- `pexpect` - Already installed in the base image (see `PYSYS_STAGING/Dockerfile` line 26)
- Python 3 - Available in the container
- The `interactive_update_roll_status` script - Already exists in the container

## Troubleshooting

If the job fails:
1. Check that both scripts are executable: `chmod +x auto_check_roll_status auto_check_roll_status.py`
2. Verify pexpect is installed: The Dockerfile installs it, but you can check in container with `pip list | grep pexpect`
3. Check logs: The Python script outputs to stdout, so docker logs will show the automation progress
4. Verify the interactive script path: In the container, it should be at `/pysystemtrade/sysproduction/linux/scripts/interactive_update_roll_status`
