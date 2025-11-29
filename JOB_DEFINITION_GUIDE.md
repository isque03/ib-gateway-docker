# Job Definition Guide: Understanding the Build Path

## Build Path Overview

The container build process follows this hierarchy:

```
1. Base Image (veloxly/pysystemtrade:latest)
   ↓
2. Job Image (veloxly/pysystemtrade-gcsfuse-job:latest)
   ↓
3. Container Execution (via docker-compose)
```

## Step-by-Step Build Path

### 1. Base Image: `veloxly/pysystemtrade:latest`

**Location:** `PYSYS_STAGING/Dockerfile`

**Build Command:**
```bash
cd PYSYS_STAGING
./build.sh
# or
./build-gcp.sh  # (also tags and pushes to GCP)
```

**What it builds:**
- Multi-stage Docker build
- Stage 1 (builder): Installs Python dependencies from `pysystemtrade/requirements.txt`
- Stage 2 (final): 
  - Copies dependencies from builder
  - Copies pysystemtrade source code to `/pysystemtrade/`
  - Sets environment variables:
    - `PYSYS_CODE=/pysystemtrade`
    - `SCRIPT_PATH=/pysystemtrade/sysproduction/linux/scripts`
    - `PYTHONPATH=/pysystemtrade`
  - Default CMD: `bash`

**Key Files:**
- `PYSYS_STAGING/Dockerfile` - Base image definition
- `PYSYS_STAGING/build.sh` - Local build script
- `PYSYS_STAGING/build-gcp.sh` - Build + push to GCP registry

### 2. Job Image: `veloxly/pysystemtrade-gcsfuse-job:latest`

**Location:** `PYSYS_STAGING/Dockerfile.gcsfuse.job`

**Build Command:**
```bash
cd ib-gateway-docker
./build-job.sh
```

**What it builds:**
- Extends `veloxly/pysystemtrade:latest`
- Adds GCS FUSE support:
  - Installs `gcsfuse`, `fuse`, `socat`, `netcat-openbsd`
  - Installs `dnspython`
- Copies entrypoint script: `entrypoint.sh`
- Sets `ENTRYPOINT ["/entrypoint.sh"]`

**Key Files:**
- `PYSYS_STAGING/Dockerfile.gcsfuse.job` - Job image definition
- `PYSYS_STAGING/entrypoint.sh` - Container entrypoint that:
  - Mounts GCS buckets via gcsfuse
  - Validates `JOB_COMMAND` environment variable
  - Executes the script from `$SCRIPT_PATH/$JOB_COMMAND`
- `ib-gateway-docker/build-job.sh` - Build script (uses docker-compose)

### 3. Container Execution

**Location:** `ib-gateway-docker/docker-compose.pysys-gcs.yml`

**Service Definition:**
```yaml
pysystemtrade-job:
  build:
    context: ../PYSYS_STAGING
    dockerfile: Dockerfile.gcsfuse.job
  environment:
    JOB_COMMAND: "run_capital_update"  # <-- This is the job name
    DO_CONNECTIVITY_CHECK: "true"
```

## How Jobs Work

### Job Script Structure

Jobs are bash scripts located in:
```
/pysystemtrade/sysproduction/linux/scripts/
```

**Example:** `run_capital_update`
```bash
#!/bin/bash
. ~/.profile
. p sysproduction.run_capital_update.run_capital_update
```

The `p` script is a wrapper that:
1. Activates Python virtual environment
2. Sets PYTHONPATH
3. Calls `run.py` with the module path

### Available Jobs

All scripts in `PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/` are valid jobs (which get copied to `/pysystemtrade/sysproduction/linux/scripts/` in the container):

- `run_capital_update` - Updates capital
- `run_reports` - Generates reports
- `run_cleaners` - Runs cleanup tasks
- `run_backups` - Runs backup tasks
- `run_systems` - Runs trading systems
- `run_strategy_order_generator` - Generates strategy orders
- `run_stack_handler` - Handles order stack
- `run_daily_price_updates` - Daily price updates
- `run_daily_fx_and_contract_updates` - Daily FX/contract updates
- `update_total_capital` - Updates total capital
- `update_fx_prices` - Updates FX prices
- `update_historical_prices` - Updates historical prices
- ... and more (see full list in directory)

## How to Define a New Job

### Option 1: Use Existing Script (Recommended)

If a script already exists in `pysystemtrade/sysproduction/linux/scripts/`, just reference it:

1. **Update docker-compose.yml:**
   ```yaml
   pysystemtrade-job:
     environment:
       JOB_COMMAND: "your_script_name"  # No .sh extension
   ```

2. **Rebuild and run:**
   ```bash
   cd ib-gateway-docker
   ./build-job.sh
   docker compose -f docker-compose.pysys-gcs.yml up pysystemtrade-job
   ```

### Option 2: Create New Script

1. **Create script in PYSYS_STAGING/pysystemtrade:**
   ```bash
   # Create: PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/my_new_job
   #!/bin/bash
   . ~/.profile
   . p sysproduction.my_module.my_function
   ```

2. **Make it executable:**
   ```bash
   chmod +x PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/my_new_job
   ```

3. **Rebuild base image** (since script is in pysystemtrade source):
   ```bash
   cd PYSYS_STAGING
   ./build-gcp.sh  # Rebuilds base image with new script
   ```

4. **Rebuild job image:**
   ```bash
   cd ib-gateway-docker
   ./build-job.sh
   ```

5. **Update docker-compose.yml:**
   ```yaml
   pysystemtrade-job:
     environment:
       JOB_COMMAND: "my_new_job"
   ```

6. **Run:**
   ```bash
   docker compose -f docker-compose.pysys-gcs.yml up pysystemtrade-job
   ```

### Option 3: Create Python Module Job

1. **Create Python module:**
   ```python
   # PYSYS_STAGING/pysystemtrade/sysproduction/my_module.py
   def my_function():
       # Your job logic here
       pass
   ```

2. **Create script wrapper:**
   ```bash
   # PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/my_new_job
   #!/bin/bash
   . ~/.profile
   . p sysproduction.my_module.my_function
   ```

3. **Follow steps from Option 2** (rebuild base, rebuild job, update compose, run)

## Complete Build Workflow

### First Time Setup (Base Image)

```bash
# 1. Build base image
cd PYSYS_STAGING
./build-gcp.sh

# This creates: veloxly/pysystemtrade:latest
# And pushes to: us-east4-docker.pkg.dev/veloxly/pysystemtrade/pysystemtrade:latest
```

### Building Job Container

```bash
# 2. Build job image (extends base)
cd ib-gateway-docker
./build-job.sh

# This creates: veloxly/pysystemtrade-gcsfuse-job:latest
# Uses: docker-compose.pysys-gcs.yml
```

### Running a Job

```bash
# 3. Run specific job
cd ib-gateway-docker

# Edit docker-compose.pysys-gcs.yml to set JOB_COMMAND
# Then:
docker compose -f docker-compose.pysys-gcs.yml up pysystemtrade-job
```

## Environment Variables

The job container accepts these environment variables:

- `JOB_COMMAND` - **Required**: Name of script in `$SCRIPT_PATH` to execute
- `DO_CONNECTIVITY_CHECK` - If "true", runs connectivity tests before job
- `CLOUD_RUN_TASK_INDEX` - Task index (for parallel jobs)
- `CLOUD_RUN_TASK_COUNT` - Total task count (for parallel jobs)

## File Locations Summary

```
TRADING/
├── PYSYS_STAGING/
│   ├── Dockerfile                    # Base image definition
│   ├── Dockerfile.gcsfuse.job        # Job image definition
│   ├── build.sh                      # Build base locally
│   ├── build-gcp.sh                  # Build base + push to GCP
│   ├── entrypoint.sh                 # Job container entrypoint
│   └── pysystemtrade/                # ⚠️ THIS IS THE ONE USED FOR BUILDING
│       └── sysproduction/
│           └── linux/
│               └── scripts/           # All job scripts live here
│                   ├── run_capital_update
│                   ├── run_reports
│                   └── ... (all other jobs)
│
├── ib-gateway-docker/
│   ├── build-job.sh                  # Builds job container
│   └── docker-compose.pysys-gcs.yml  # Compose file with job service
│
└── pysystemtrade/                    # ⚠️ NOT USED FOR BUILDING (separate copy)
    └── sysproduction/
        └── linux/
            └── scripts/
```

## ⚠️ Important: Which pysystemtrade Folder?

**There are TWO pysystemtrade folders:**

1. **`PYSYS_STAGING/pysystemtrade/`** ← **THIS IS THE ONE USED FOR BUILDING**
   - This is what gets copied into the Docker container
   - The Dockerfile in `PYSYS_STAGING/` uses `COPY pysystemtrade/ /pysystemtrade/`
   - Build context is `PYSYS_STAGING/`, so it copies from `PYSYS_STAGING/pysystemtrade/`
   - **Edit scripts here** if you want them in the container

2. **`TRADING/pysystemtrade/`** ← Separate copy (not used for building)
   - This appears to be a separate copy or different version
   - Not used in the Docker build process
   - May be used for local development or other purposes

**To add a new job script:**
- Create it in: **`PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/`**
- Then rebuild the base image

## Quick Reference: Adding a New Job

1. **Script exists?** → Just set `JOB_COMMAND` in docker-compose
2. **Need new script?** → Create in **`PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/`**
3. **Rebuild base?** → Only if you added/modified scripts in pysystemtrade
4. **Rebuild job?** → Always run `./build-job.sh` after base changes
5. **Run job?** → `docker compose -f docker-compose.pysys-gcs.yml up pysystemtrade-job`
