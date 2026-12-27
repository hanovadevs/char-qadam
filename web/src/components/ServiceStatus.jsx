import React from 'react';
import { useAdminQuery } from '../hooks/use-admin-query';
import Badge from './Badge';

export default function ServiceStatus() {
  const { data, isRefreshing, error, refresh } = useAdminQuery('/health/ready');
  const ready = !error && data?.status === 'ready' && data?.database?.status === 'connected';
  const label = isRefreshing ? 'Checking' : ready ? 'Operational' : 'Unavailable';
  return (
    <section className="stepsy-card service-status" aria-label="Service status">
      <div>
        <h2>Service status</h2>
        <p>API and database readiness</p>
      </div>
      <div role="status" className="service-status-details">
        <Badge status={isRefreshing ? 'PENDING' : ready ? 'ACTIVE' : 'FAILED'} label={label} />
        {ready && Number.isFinite(data.database.latency_ms) && <span>Database ping {data.database.latency_ms} ms</span>}
        {ready && data.time && <span>Checked {new Date(data.time).toLocaleTimeString()}</span>}
        {!isRefreshing && error && <span>{error}</span>}
      </div>
      <button className="btn btn-secondary btn-sm" onClick={refresh} disabled={isRefreshing}>Check now</button>
    </section>
  );
}
