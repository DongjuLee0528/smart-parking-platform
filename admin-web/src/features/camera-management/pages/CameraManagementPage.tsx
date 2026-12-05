import { useEffect, useState } from 'react';
import { Link } from 'react-router';
import { getCameras, testCameraConnection, type Camera, type CameraHealth } from '../api/cameraApi';
import { CameraConnectionStatus } from '../components/CameraConnectionStatus';
import './camera-management.css';

export function CameraManagementPage() {
  const [cameras, setCameras] = useState<Camera[]>([]);
  const [selected, setSelected] = useState('');
  const [result, setResult] = useState<CameraHealth | null>(null);
  const [loading, setLoading] = useState(true);
  const [testing, setTesting] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    let active = true;
    getCameras().then((items) => {
      if (!active) return;
      setCameras(items);
      setSelected(items[0]?.id ?? '');
    }).catch(() => { if (active) setError('Could not load cameras.'); })
      .finally(() => { if (active) setLoading(false); });
    return () => { active = false; };
  }, []);

  async function testConnection() {
    if (!selected || testing) return;
    setTesting(true);
    setError('');
    setResult(null);
    try { setResult(await testCameraConnection(selected)); }
    catch { setError('Connection test could not run. Check the camera probe service configuration.'); }
    finally { setTesting(false); }
  }

  return <main className="shell camera-management">
    <Link to="/">Dashboard</Link>
    <h1>CCTV connection test</h1>
    <p>Read one frame from the camera to check its connection and resolution.</p>
    {loading && <p role="status">Loading cameras…</p>}
    {error && <p role="alert">{error}</p>}
    {!loading && !cameras.length && <p>No cameras are registered.</p>}
    {cameras.length > 0 && <div className="camera-management-controls">
      <label htmlFor="camera-select">Camera</label>
      <select id="camera-select" value={selected} disabled={testing} onChange={(event) => {
        setSelected(event.target.value); setResult(null); setError('');
      }}>
        {cameras.map((camera) => <option key={camera.id} value={camera.id}>{camera.name}</option>)}
      </select>
      <button type="button" disabled={testing} onClick={() => void testConnection()}>
        {testing ? 'Testing…' : 'Test connection'}
      </button>
    </div>}
    {result && <CameraConnectionStatus result={result} />}
  </main>;
}
