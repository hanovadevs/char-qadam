import React, { useState } from 'react';
import { useAdminQuery } from '../hooks/use-admin-query';
import { downloadCsv } from '../utils/csv';

const columns = [
  { key: 'created_at', label: 'Timestamp' },
  { key: 'actor', label: 'Actor' },
  { key: 'action', label: 'Action' },
  { key: 'object_type', label: 'Object type' },
  { key: 'object_id', label: 'Object ID' },
];

export default function Audit() {
  const { data: logs, loading, isRefreshing, error, refresh: fetchAuditLogs } = useAdminQuery('/admin/audit-logs', []);
  const [search, setSearch] = useState('');
  const [objectType, setObjectType] = useState('');
  const types = [...new Set(logs.map(log => log.object_type).filter(Boolean))].sort();
  const terms = search.trim().toLowerCase().split(/\s+/);
  const visibleLogs = logs.filter(log => {
    const searchable = columns.map(({ key }) => log[key] ?? '').join(' ').toLowerCase();
    return (!objectType || log.object_type === objectType) && terms.every(term => searchable.includes(term));
  });

  return (
    <div className="container-main">
      {/* Header */}
      <div style={{ marginBottom: '24px' }}>
        <h1 style={{ fontSize: '26px', fontWeight: '800', color: 'var(--brand-dark)' }}>
          Security Audit Logs
        </h1>
        <p style={{ fontSize: '13px', color: 'var(--text-muted)', marginTop: '4px' }}>
          Search and export the latest 100 administrative and security events.
        </p>
      </div>

      <div className="stepsy-card audit-tools">
        <label>Search events
          <input type="search" className="input-control" value={search} onChange={event => setSearch(event.target.value)} placeholder="Actor, action, or object ID" />
        </label>
        <label>Object type
          <select className="input-control" value={objectType} onChange={event => setObjectType(event.target.value)}>
            <option value="">All object types</option>
            {(objectType && !types.includes(objectType) ? [...types, objectType] : types).map(type => <option key={type}>{type}</option>)}
          </select>
        </label>
        <button className="btn btn-secondary" onClick={fetchAuditLogs} disabled={isRefreshing}>Refresh</button>
        <button className="btn btn-secondary" disabled={!visibleLogs.length} onClick={() => downloadCsv('stepsy-audit-events.csv', visibleLogs, columns)}>Export CSV</button>
        <span role="status">{loading ? 'Loading events…' : `${visibleLogs.length} of ${logs.length} events`}</span>
      </div>

      {error && (
        <div style={{ padding: '12px 16px', background: '#FFF1F2', border: '1px solid #FECDD3', color: '#9F1239', borderRadius: 'var(--radius-sm)', marginBottom: '20px', fontSize: '13px' }}>
          {error}
        </div>
      )}

      {/* Audit Table */}
      <div className="table-container">
        <table className="stepsy-table">
          <thead>
            <tr>
              <th>Timestamp</th>
              <th>Actor</th>
              <th>Security Action</th>
              <th>Object Target</th>
              <th>Object ID</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr>
                <td colSpan={5} style={{ textAlign: 'center', padding: '40px 0', color: 'var(--text-muted)' }}>
                  Loading audit trail...
                </td>
              </tr>
            ) : visibleLogs.length > 0 ? (
              visibleLogs.map((log) => (
                <tr key={log.id}>
                  <td style={{ fontSize: '12px', color: 'var(--text-muted)' }}>
                    {log.created_at ? new Date(log.created_at).toLocaleString() : 'N/A'}
                  </td>
                  <td>
                    <span style={{ fontWeight: '700', color: 'var(--text-primary)' }}>
                      {log.actor}
                    </span>
                  </td>
                  <td>
                    <span
                      style={{
                        fontSize: '11px',
                        fontWeight: '700',
                        fontFamily: 'monospace',
                        color: 'var(--brand-teal)',
                        background: 'var(--tint-mint-subtle)',
                        padding: '3px 8px',
                        borderRadius: 'var(--radius-xs)',
                        border: '1px solid rgba(0, 210, 160, 0.25)',
                      }}
                    >
                      {log.action}
                    </span>
                  </td>
                  <td style={{ color: 'var(--text-secondary)' }}>
                    {log.object_type}
                  </td>
                  <td className="font-mono" style={{ fontSize: '11px', color: 'var(--text-subtle)' }}>
                    {log.object_id || 'N/A'}
                  </td>
                </tr>
              ))
            ) : (
              <tr>
                <td colSpan={5} style={{ textAlign: 'center', padding: '40px 0', color: 'var(--text-muted)' }}>
                  {error ? 'Audit events are unavailable.' : logs.length ? 'No events match these filters.' : 'No audit events recorded.'}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
