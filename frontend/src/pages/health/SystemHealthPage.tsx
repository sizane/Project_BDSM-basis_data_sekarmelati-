import React, { useState, useEffect } from 'react';
import { ResponsiveContainer, LineChart, Line, XAxis, YAxis, Tooltip, Legend, CartesianGrid } from 'recharts';
import { Activity, Server, Database, Globe, ShieldCheck } from 'lucide-react';

interface MetricPoint {
  time: string;
  Database: number;
  MainServer: number;
  CDN: number;
}

export const SystemHealthPage = () => {
  const [metricsHistory, setMetricsHistory] = useState<MetricPoint[]>([]);
  const [currentStatus, setCurrentStatus] = useState<any>({
    database: { latency: 0, status: 'OK' },
    mainServer: { latency: 0, status: 'OK' },
    cdn: { latency: 0, status: 'OK' },
    nginx: { latency: 0, status: 'OK' },
  });

  const fetchHealth = async () => {
    try {
      const res = await fetch('/api/health');
      const data = await res.json();
      
      setCurrentStatus(data.services);

      const newPoint: MetricPoint = {
        time: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' }),
        Database: data.services.database.latency,
        MainServer: data.services.mainServer.latency,
        CDN: data.services.cdn.latency,
      };

      setMetricsHistory((prev) => [...prev.slice(-30), newPoint]); // Simpan 30 data poin terakhir
    } catch (err) {
      console.error("Gagal mengambil status health", err);
    }
  };

  useEffect(() => {
    fetchHealth();
    const interval = setInterval(fetchHealth, 3000); // Polling setiap 3 detik
    return () => clearInterval(interval);
  }, []);

  return (
    <div style={{ background: '#0d0e15', color: '#fff', padding: '24px', borderRadius: '12px' }}>
      <h2>System Health Status</h2>
      <p style={{ color: '#888' }}>Last updated: {new Date().toLocaleString()}</p>

      {/* Cards Status */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, 1fr)', gap: '16px', margin: '20px 0' }}>
        {[
          { title: 'Database', data: currentStatus.database },
          { title: 'Main server', data: currentStatus.mainServer },
          { title: 'CDN', data: currentStatus.cdn },
          { title: 'Nginx', data: currentStatus.nginx },
        ].map((item, idx) => (
          <div key={idx} style={{ background: '#161922', padding: '16px', borderRadius: '8px', border: '1px solid #2a2e3d' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between' }}>
              <strong>{item.title}</strong>
              <small style={{ color: '#aaa' }}>{item.data.latency} ms</small>
            </div>
            <div style={{ marginTop: '12px', background: '#1b382b', color: '#4ade80', textAlign: 'center', padding: '6px', borderRadius: '4px' }}>
              {item.data.status}
            </div>
          </div>
        ))}
      </div>

      {/* Chart Latency / Response Times */}
      <div style={{ background: '#161922', padding: '20px', borderRadius: '8px', border: '1px solid #2a2e3d' }}>
        <h3>Response times</h3>
        <div style={{ width: '100%', height: 300, marginTop: '20px' }}>
          <ResponsiveContainer width="100%" height="100%">
            <LineChart data={metricsHistory}>
              <CartesianGrid strokeDasharray="3 3" stroke="#2a2e3d" />
              <XAxis dataKey="time" stroke="#666" />
              <YAxis stroke="#666" unit="ms" />
              <Tooltip contentStyle={{ background: '#0d0e15', borderColor: '#2a2e3d' }} />
              <Legend />
              <Line type="monotone" dataKey="Database" stroke="#22c55e" dot={false} strokeWidth={2} />
              <Line type="monotone" dataKey="MainServer" stroke="#ef4444" dot={false} strokeWidth={2} />
              <Line type="monotone" dataKey="CDN" stroke="#eab308" dot={false} strokeWidth={2} />
            </LineChart>
          </ResponsiveContainer>
        </div>
      </div>
    </div>
  );
};