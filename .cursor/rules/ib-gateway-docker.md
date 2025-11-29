# IB Gateway Docker - Orchestration Layer

## Purpose

The `ib-gateway-docker` directory is the **orchestration layer** that coordinates Docker containers for algorithmic trading. It manages:

1. **IB Gateway Container** - Interactive Brokers API gateway for trading
2. **Pysystemtrade Job Containers** - Executable job containers that run trading system tasks
3. **Network Configuration** - Docker networking to connect services

This directory does NOT contain the pysystemtrade source code or build the base pysystemtrade image. It orchestrates pre-built containers.

## Key Files

### Docker Compose Configuration
- **`docker-compose.pysys-gcs.yml`** - Main compose file defining:
  - `ib-gateway` service - IB Gateway container (from `./latest` context)
  - `pysystemtrade-job` service - Job execution container (from `../PYSYS_STAGING` context)
  - `pysystemtrade` service - Interactive container (optional)
  - `ibnet` network - Bridge network connecting all services

### Build Scripts
- **`rebuild-all.sh`** - **RECOMMENDED**: Rebuilds both base and job images in correct order:
  ```bash
  ./rebuild-all.sh              # Build and push base to GCP, then build job
  ./rebuild-all.sh --no-push    # Build base locally only, then build job
  ```
  This is the convenient way to rebuild everything after adding new jobs or modifying source code.

- **`build-job.sh`** - Builds only the job container using docker-compose:
  ```bash
  docker compose -f docker-compose.pysys-gcs.yml build pysystemtrade-job
  ```
  This builds from `../PYSYS_STAGING/Dockerfile.gcsfuse.job`
  **Note**: Use `rebuild-all.sh` if you've modified source code or added new jobs.

### Job Execution
- **`run_job.sh`** - Convenience script to execute jobs:
  ```bash
  ./run_job.sh <JOB_COMMAND> [detached]
  ```
  - Creates unique container names with timestamps
  - Sets `JOB_COMMAND` environment variable
  - Runs via docker-compose with proper networking

### IB Gateway Configuration
- **`latest/`** - Contains IB Gateway Dockerfile and configuration templates
- **`stable/`** - Alternative stable version of IB Gateway
- **`image-files/`** - Shared configuration templates for IB Gateway

## Architecture

```
┌─────────────────────────────────────────┐
│  ib-gateway-docker (Orchestration)      │
│                                         │
│  ┌──────────────┐  ┌─────────────────┐ │
│  │ ib-gateway   │  │ pysystemtrade-  │ │
│  │ Container    │  │ job Container   │ │
│  │              │  │                 │ │
│  │ Ports:       │  │ Runs:           │ │
│  │ 4001:4003    │  │ - Jobs from     │ │
│  │ 4002:4004    │  │   PYSYS_STAGING │ │
│  │ 5900:5900    │  │ - GCS FUSE      │ │
│  └──────┬───────┘  └────────┬────────┘ │
│         │                   │          │
│         └───────┬───────────┘          │
│                 │                      │
│         ┌───────▼────────┐            │
│         │  ibnet network │            │
│         │  172.21.0.0/16 │            │
│         └────────────────┘            │
└─────────────────────────────────────────┘
```

## Relationship with PYSYS_STAGING

**Critical Understanding:**
- `ib-gateway-docker` **references** `PYSYS_STAGING` but does NOT contain it
- The `docker-compose.pysys-gcs.yml` uses `context: ../PYSYS_STAGING` to build job containers
- Job containers are built FROM `veloxly/pysystemtrade:latest` (built in PYSYS_STAGING)
- Job scripts come from `PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/`

## Job Execution Flow

1. **User runs**: `./run_job.sh auto_check_roll_status`
2. **Script sets**: `JOB_COMMAND=auto_check_roll_status`
3. **Docker Compose**:
   - Builds/uses `pysystemtrade-job` service
   - Connects to `ibnet` network
   - Sets environment variables
4. **Container entrypoint** (`entrypoint.sh` from PYSYS_STAGING):
   - Mounts GCS buckets via gcsfuse
   - Validates `JOB_COMMAND` exists in `$SCRIPT_PATH`
   - Executes: `. "$SCRIPT_PATH/$JOB_COMMAND"`
5. **Job script** (from PYSYS_STAGING):
   - Runs the actual trading system task
   - Can connect to IB Gateway via network (hostname: `ib-gateway`)

## Important Conventions

### Container Naming
- Job containers: `job_<JOB_NAME>_<TIMESTAMP>`
- IB Gateway: `ib-gateway` (fixed name)

### Network Access
- Jobs connect to IB Gateway via hostname: `ib-gateway`
- IB Gateway API ports: `4001` (live), `4002` (paper)
- Internal container ports: `4003`, `4004` (via socat)

### Environment Variables
- `JOB_COMMAND` - Required: Name of script to execute
- `DO_CONNECTIVITY_CHECK` - Optional: Run connectivity tests
- `CLOUD_RUN_TASK_INDEX` - For parallel job execution
- `CLOUD_RUN_TASK_COUNT` - For parallel job execution

## Build Process

### Recommended: Rebuild Everything
**After adding new jobs or modifying source code, use the convenience script:**
```bash
cd ib-gateway-docker
./rebuild-all.sh              # Builds base (pushes to GCP) and job images
./rebuild-all.sh --no-push    # Builds base locally and job images
```

This script:
1. Rebuilds base image in `PYSYS_STAGING` (using `build-gcp.sh` or `build.sh`)
2. Rebuilds job image in `ib-gateway-docker` (using `build-job.sh`)
3. Shows progress and handles errors

### Manual: Rebuild Job Only
**If only job image needs rebuilding (base unchanged):**
```bash
cd ib-gateway-docker
./build-job.sh
```

**Note:** This assumes the base image `veloxly/pysystemtrade:latest` was already rebuilt in PYSYS_STAGING.

## Adding New Jobs

**DO NOT add job scripts here!** Jobs are defined in `PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/`.

To use a new job:
1. Ensure job script exists in PYSYS_STAGING
2. Rebuild everything: `./rebuild-all.sh` (or `./rebuild-all.sh --no-push` for local only)
3. Run: `./run_job.sh <job_name>`

**Alternative manual steps:**
1. Rebuild base image in PYSYS_STAGING: `cd ../PYSYS_STAGING && ./build-gcp.sh`
2. Rebuild job image: `./build-job.sh`
3. Run: `./run_job.sh <job_name>`

## Key Differences from PYSYS_STAGING

| Aspect | ib-gateway-docker | PYSYS_STAGING |
|--------|-------------------|---------------|
| **Purpose** | Orchestration | Container building |
| **Contains** | Docker compose, run scripts | Dockerfiles, source code |
| **Builds** | Job containers (extends base) | Base pysystemtrade image |
| **Job Scripts** | References them | Contains them |
| **IB Gateway** | Builds/manages container | Not involved |

## Common Tasks

### Run a job
```bash
./run_job.sh run_capital_update
```

### Run job in background
```bash
./run_job.sh run_capital_update detached
```

### Rebuild all containers (recommended)
```bash
./rebuild-all.sh              # Builds base and job, pushes base to GCP
./rebuild-all.sh --no-push    # Builds base and job locally only
```

### Rebuild job container only
```bash
./build-job.sh                 # Only rebuilds job image (base must exist)
```

### View running containers
```bash
docker compose -f docker-compose.pysys-gcs.yml ps
```

### Check logs
```bash
docker compose -f docker-compose.pysys-gcs.yml logs pysystemtrade-job
```

## Troubleshooting

- **Job not found**: Check that script exists in `PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/`
- **Build fails**: Ensure base image `veloxly/pysystemtrade:latest` exists (build in PYSYS_STAGING first)
- **Network issues**: Verify `ibnet` network exists and containers are connected
- **GCS mount fails**: Check that `/key.json` volume is mounted correctly
