import type { CameraHealth } from '../api/cameraApi';

export function CameraConnectionStatus({ result }: { result: CameraHealth }) {
  return <section aria-label="Connection test result" role="status">
    <h2>{result.connected ? 'Connection successful' : 'Connection failed'}</h2>
    <p>Resolution: {result.connected ? `${result.width} × ${result.height}` : 'Unavailable'}</p>
    <p>Last frame: {result.lastFrameAt ? new Date(result.lastFrameAt).toLocaleString() : 'No frame received'}</p>
  </section>;
}
