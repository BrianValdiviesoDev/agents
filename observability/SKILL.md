# Skill: Observability Stack

Use this skill when setting up, modifying, or instrumenting the observability stack. Covers the full pipeline: logs (Loki + Promtail), traces (OTel Collector + Tempo), and dashboards (Grafana). The stack runs in its own docker-compose, separate from application services.

---

## Architecture

```
Services (Node.js)
  │
  ├── logs (stdout JSON) ──► Promtail ──► Loki ──► Grafana
  │
  └── traces (OTLP) ────────► OTel Collector ──► Tempo ──► Grafana
```

**Two planes:**

- **Control plane** — Grafana, Loki, Tempo. Stores and queries telemetry.
- **Data plane** — Promtail, OTel Collector. Collects and forwards telemetry.

Both planes run in a shared Docker network (`observability`) that application services join. Services never talk directly to Loki or Tempo — they always go through the data plane components.

---

## Docker network

The observability stack uses a dedicated external network. Application stacks join it as an external network.

```bash
# Create once per machine — idempotent
docker network create observability
```

---

## Directory structure

```
infra/
  observability/
    docker-compose.yml          ← the observability stack
    grafana/
      provisioning/
        datasources/
          datasources.yaml      ← Loki + Tempo auto-provisioned
        dashboards/
          dashboards.yaml       ← dashboard provider config
      dashboards/
        services.json           ← default services dashboard
    loki/
      config.yaml
    tempo/
      config.yaml
    promtail/
      config.yaml
    otel-collector/
      config.yaml
```

---

## docker-compose.yml

```yaml
name: observability

networks:
  observability:
    external: true

volumes:
  grafana-data:
  loki-data:
  tempo-data:

services:
  grafana:
    image: grafana/grafana:11.0.0
    container_name: grafana
    ports:
      - "3000:3000"
    environment:
      GF_AUTH_ANONYMOUS_ENABLED: "true"
      GF_AUTH_ANONYMOUS_ORG_ROLE: Admin
      GF_AUTH_DISABLE_LOGIN_FORM: "true"
    volumes:
      - grafana-data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning
      - ./grafana/dashboards:/var/lib/grafana/dashboards
    networks:
      - observability
    restart: unless-stopped

  loki:
    image: grafana/loki:3.0.0
    container_name: loki
    ports:
      - "3100:3100"
    volumes:
      - loki-data:/loki
      - ./loki/config.yaml:/etc/loki/config.yaml
    command: -config.file=/etc/loki/config.yaml
    networks:
      - observability
    restart: unless-stopped

  tempo:
    image: grafana/tempo:2.5.0
    container_name: tempo
    ports:
      - "3200:3200" # Tempo HTTP
      - "4317:4317" # OTLP gRPC (internal — OTel Collector forwards here)
    volumes:
      - tempo-data:/var/tempo
      - ./tempo/config.yaml:/etc/tempo/config.yaml
    command: -config.file=/etc/tempo/config.yaml
    networks:
      - observability
    restart: unless-stopped

  promtail:
    image: grafana/promtail:3.0.0
    container_name: promtail
    volumes:
      - /var/lib/docker/containers:/var/lib/docker/containers:ro
      - /var/run/docker.sock:/var/run/docker.sock
      - ./promtail/config.yaml:/etc/promtail/config.yaml
    command: -config.file=/etc/promtail/config.yaml
    networks:
      - observability
    restart: unless-stopped

  otel-collector:
    image: otel/opentelemetry-collector-contrib:0.103.0
    container_name: otel-collector
    ports:
      - "4318:4318" # OTLP HTTP — services send traces here
      - "4319:4317" # OTLP gRPC — exposed on 4319 to avoid conflict with Tempo's 4317
    volumes:
      - ./otel-collector/config.yaml:/etc/otel-collector/config.yaml
    command: --config=/etc/otel-collector/config.yaml
    networks:
      - observability
    depends_on:
      - tempo
    restart: unless-stopped
```

---

## Component configurations

### loki/config.yaml

```yaml
auth_enabled: false

server:
  http_listen_port: 3100

ingester:
  lifecycler:
    ring:
      kvstore:
        store: inmemory
      replication_factor: 1
  chunk_idle_period: 5m
  chunk_retain_period: 30s

schema_config:
  configs:
    - from: 2024-01-01
      store: tsdb
      object_store: filesystem
      schema: v13
      index:
        prefix: index_
        period: 24h

storage_config:
  tsdb_shipper:
    active_index_directory: /loki/index
    cache_location: /loki/cache
  filesystem:
    directory: /loki/chunks

limits_config:
  reject_old_samples: true
  reject_old_samples_max_age: 168h
  ingestion_rate_mb: 16
  ingestion_burst_size_mb: 32

compactor:
  working_directory: /loki/compactor
```

### tempo/config.yaml

```yaml
server:
  http_listen_port: 3200

distributor:
  receivers:
    otlp:
      protocols:
        grpc:
          endpoint: 0.0.0.0:4317

ingester:
  max_block_duration: 5m

compactor:
  compaction:
    block_retention: 48h

storage:
  trace:
    backend: local
    local:
      path: /var/tempo/blocks
    wal:
      path: /var/tempo/wal

metrics_generator:
  registry:
    external_labels:
      source: tempo
  storage:
    path: /var/tempo/generator/wal

overrides:
  defaults:
    metrics_generator:
      processors: [service-graphs, span-metrics]
```

### promtail/config.yaml

```yaml
server:
  http_listen_port: 9080
  grpc_listen_port: 0

positions:
  filename: /tmp/positions.yaml

clients:
  - url: http://loki:3100/loki/api/v1/push

scrape_configs:
  - job_name: docker
    docker_sd_configs:
      - host: unix:///var/run/docker.sock
        refresh_interval: 5s
    relabel_configs:
      - source_labels: [__meta_docker_container_name]
        regex: /(.*)
        target_label: container
      - source_labels:
          [__meta_docker_container_label_com_docker_compose_service]
        target_label: service
      - source_labels:
          [__meta_docker_container_label_com_docker_compose_project]
        target_label: project
    pipeline_stages:
      - docker: {}
      - json:
          expressions:
            level: level
            message: message
            service: service
            traceId: traceId
      - labels:
          level:
          service:
      - output:
          source: message
```

Promtail scrapes all Docker containers automatically. The `pipeline_stages` parse the JSON log format produced by Winston and extract `level`, `service`, and `traceId` as Loki labels, enabling log-to-trace correlation in Grafana.

### otel-collector/config.yaml

```yaml
receivers:
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
      http:
        endpoint: 0.0.0.0:4318

processors:
  batch:
    timeout: 1s
    send_batch_size: 1024
  memory_limiter:
    limit_mib: 256
    spike_limit_mib: 64
    check_interval: 5s

exporters:
  otlp:
    endpoint: tempo:4317
    tls:
      insecure: true

service:
  pipelines:
    traces:
      receivers: [otlp]
      processors: [memory_limiter, batch]
      exporters: [otlp]
```

### grafana/provisioning/datasources/datasources.yaml

```yaml
apiVersion: 1

datasources:
  - name: Loki
    type: loki
    uid: loki
    url: http://loki:3100
    access: proxy
    isDefault: false
    jsonData:
      derivedFields:
        - datasourceUid: tempo
          matcherRegex: '"traceId":"(\w+)"'
          name: TraceID
          url: "$${__value.raw}"

  - name: Tempo
    type: tempo
    uid: tempo
    url: http://tempo:3200
    access: proxy
    isDefault: false
    jsonData:
      tracesToLogsV2:
        datasourceUid: loki
        filterByTraceID: true
        filterBySpanID: false
      serviceMap:
        datasourceUid: prometheus
      nodeGraph:
        enabled: true
```

The `derivedFields` in Loki extracts `traceId` from log lines and creates a clickable link to the corresponding trace in Tempo. This is the log-to-trace correlation that makes debugging fast.

---

## Instrumenting a Node.js service

### 1. Install dependencies

```bash
npm install @opentelemetry/sdk-node \
            @opentelemetry/auto-instrumentations-node \
            @opentelemetry/exporter-trace-otlp-http
```

### 2. src/framework/tracing.ts

This file must be loaded before anything else — before Express, before the logger.

```typescript
import { NodeSDK } from "@opentelemetry/sdk-node";
import { getNodeAutoInstrumentations } from "@opentelemetry/auto-instrumentations-node";
import { OTLPTraceExporter } from "@opentelemetry/exporter-trace-otlp-http";

const exporter = new OTLPTraceExporter({
  url:
    process.env.OTEL_EXPORTER_OTLP_ENDPOINT ??
    "http://otel-collector:4318/v1/traces",
});

const sdk = new NodeSDK({
  serviceName: process.env.SERVICE_NAME ?? "unknown",
  traceExporter: exporter,
  instrumentations: [
    getNodeAutoInstrumentations({
      "@opentelemetry/instrumentation-fs": { enabled: false }, // too noisy
    }),
  ],
});

sdk.start();

process.on("SIGTERM", () => sdk.shutdown());
process.on("SIGINT", () => sdk.shutdown());
```

### 3. src/framework/app.ts — load tracing first

```typescript
import "./tracing.js"; // ← must be first import
import { logger } from "./logger.js";
import { createServer } from "./server.js";
import { Container } from "./di/container.js";
// ...
```

### 4. Inject traceId into Winston logs

To correlate logs with traces, inject the active trace ID into every log line:

```typescript
// src/framework/logger.ts — add this format
import { trace } from "@opentelemetry/api";

const injectTraceId = winston.format((info) => {
  const span = trace.getActiveSpan();
  if (span) {
    const { traceId } = span.spanContext();
    info.traceId = traceId;
  }
  return info;
});

// Add to the format chain:
format: combine(injectTraceId(), timestamp(), json());
```

Now every log line contains `"traceId": "abc123..."` which Promtail extracts as a label and Grafana uses to link logs to traces.

### 5. Environment variables

```bash
SERVICE_NAME=auth-service
OTEL_EXPORTER_OTLP_ENDPOINT=http://otel-collector:4318/v1/traces
```

---

## Connecting an application service to the observability network

In the application service's docker-compose entry, add the external network:

```yaml
# infra/docker-compose.yml (application stack)
networks:
  observability:
    external: true

services:
  auth-service:
    build: ../services/auth-service
    environment:
      SERVICE_NAME: auth-service
      LOKI_HOST: http://loki:3100
      OTEL_EXPORTER_OTLP_ENDPOINT: http://otel-collector:4318/v1/traces
    networks:
      - default
      - observability
```

The service is on two networks: its own application network (`default`) for service-to-service communication, and `observability` for telemetry.

---

## Starting and stopping

```bash
# Start observability stack first
cd infra/observability
docker compose up -d

# Then start application stack
cd infra
docker compose up -d

# Verify all components are healthy
docker compose -f infra/observability/docker-compose.yml ps

# Grafana UI
open http://localhost:3000
```

---

## Grafana — key URLs

| URL                           | What                     |
| ----------------------------- | ------------------------ |
| http://localhost:3000         | Grafana UI               |
| http://localhost:3000/explore | Log and trace explorer   |
| http://localhost:3100         | Loki API                 |
| http://localhost:3200         | Tempo API                |
| http://localhost:4318         | OTel Collector OTLP HTTP |

---

## Troubleshooting

| Symptom                             | Likely cause                          | Fix                                                           |
| ----------------------------------- | ------------------------------------- | ------------------------------------------------------------- |
| Logs not appearing in Loki          | Promtail can't reach Docker socket    | Check `/var/run/docker.sock` mount                            |
| Logs appear but no labels           | Pipeline stage regex mismatch         | Verify Winston outputs JSON with `level` and `service` fields |
| Traces not appearing in Tempo       | Service not sending to OTel Collector | Check `OTEL_EXPORTER_OTLP_ENDPOINT` env var                   |
| No log-to-trace correlation         | `traceId` not in log lines            | Add `injectTraceId` format to Winston                         |
| OTel Collector OOM                  | Batch size too large                  | Reduce `send_batch_size` in collector config                  |
| Service can't reach `loki` hostname | Not on observability network          | Add `observability` network to service in docker-compose      |

---

## When setting up observability for a new service

1. Confirm the `observability` Docker network exists — create if not
2. Add `observability` network to the service in `infra/docker-compose.yml`
3. Add `SERVICE_NAME` and `OTEL_EXPORTER_OTLP_ENDPOINT` env vars
4. Add `LOKI_HOST` env var (picked up by Winston logger automatically)
5. Install OTel dependencies in the service
6. Create `src/framework/tracing.ts`
7. Import `tracing.ts` as the first line of `app.ts`
8. Add `injectTraceId` format to Winston logger
9. Restart the service and verify logs appear in Grafana Explore
10. Make a request and verify the trace appears in Tempo with a link from the log line
