import { useEffect, useState } from 'react';
import { Link } from 'react-router';
import axios from 'axios';
import { captureReferenceImage, generateCandidates, getCameras, getReferenceImageBlob,
  getReferenceImages, testCameraConnection, type Camera, type CameraHealth,
  type CandidateResult, type ReferenceImage } from '../api/cameraApi';
import { CameraConnectionStatus } from '../components/CameraConnectionStatus';
import './camera-management.css';

export function CameraManagementPage() {
  const [cameras, setCameras] = useState<Camera[]>([]);
  const [selected, setSelected] = useState('');
  const [result, setResult] = useState<CameraHealth | null>(null);
  const [loading, setLoading] = useState(true);
  const [testing, setTesting] = useState(false);
  const [error, setError] = useState('');
  const [images, setImages] = useState<ReferenceImage[]>([]);
  const [selectedImage, setSelectedImage] = useState('');
  const [previewUrl, setPreviewUrl] = useState('');
  const [capturing, setCapturing] = useState(false);
  const [imageError, setImageError] = useState('');
  const [generating, setGenerating] = useState(false);
  const [candidateResult, setCandidateResult] = useState<CandidateResult | null>(null);
  const [candidateError, setCandidateError] = useState('');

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

  useEffect(() => {
    if (!selected) return;
    let active = true;
    setImages([]);
    setSelectedImage('');
    getReferenceImages(selected).then((items) => {
      if (!active) return;
      setImages(items);
      setSelectedImage(items[0]?.id ?? '');
      setImageError('');
    }).catch(() => { if (active) setImageError('Could not load reference images.'); });
    return () => { active = false; };
  }, [selected]);

  useEffect(() => {
    if (!selected || !selectedImage) return;
    let active = true;
    getReferenceImageBlob(selected, selectedImage).then((blob) => {
      if (!active) return;
      setPreviewUrl(URL.createObjectURL(blob));
    }).catch(() => { if (active) setImageError('Could not load the selected image.'); });
    return () => { active = false; };
  }, [selected, selectedImage]);

  useEffect(() => () => { if (previewUrl) URL.revokeObjectURL(previewUrl); }, [previewUrl]);

  async function testConnection() {
    if (!selected || testing) return;
    setTesting(true);
    setError('');
    setResult(null);
    try { setResult(await testCameraConnection(selected)); }
    catch { setError('Connection test could not run. Check the camera probe service configuration.'); }
    finally { setTesting(false); }
  }

  async function captureImage() {
    if (!selected || capturing || !window.confirm('Capture a reference image now? Choose a time with few vehicles.')) return;
    setCapturing(true);
    setImageError('');
    try {
      const image = await captureReferenceImage(selected);
      setImages((current) => [image, ...current]);
      setPreviewUrl('');
      setSelectedImage(image.id);
      setCandidateResult(null);
      setCandidateError('');
    } catch { setImageError('Could not capture the reference image. Check the camera connection.'); }
    finally { setCapturing(false); }
  }

  async function requestCandidates() {
    if (!selected || !selectedImage || generating) return;
    setGenerating(true);
    setCandidateResult(null);
    setCandidateError('');
    try {
      setCandidateResult(await generateCandidates(selected, selectedImage));
    } catch (error) {
      const code = axios.isAxiosError<{ code?: string }>(error) ? error.response?.data?.code : undefined;
      setCandidateError(code === 'VERSION_CONFLICT'
        ? 'Camera settings changed. Capture a new reference image.'
        : 'Candidate generation failed. Check the AI service and reference image.');
    } finally {
      setGenerating(false);
    }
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
      <select id="camera-select" value={selected} disabled={testing || capturing || generating} onChange={(event) => {
        setSelected(event.target.value); setResult(null); setError(''); setPreviewUrl('');
        setCandidateResult(null); setCandidateError('');
      }}>
        {cameras.map((camera) => <option key={camera.id} value={camera.id}>{camera.name}</option>)}
      </select>
      <button type="button" disabled={testing || generating} onClick={() => void testConnection()}>
        {testing ? 'Testing…' : 'Test connection'}
      </button>
    </div>}
    {result && <CameraConnectionStatus result={result} />}
    {selected && <section className="camera-reference-images" aria-label="Reference images">
      <h2>Reference images</h2>
      <p>Capture when few vehicles are present. Saved images can be used for parking space candidate generation.</p>
      <button type="button" disabled={capturing || testing || generating} onClick={() => void captureImage()}>
        {capturing ? 'Capturing…' : 'Capture reference image'}
      </button>
      {imageError && <p role="alert">{imageError}</p>}
      {images.length > 0 ? <>
        <label htmlFor="reference-image-select">Saved image</label>
        <select id="reference-image-select" value={selectedImage} disabled={generating} onChange={(event) => {
          setSelectedImage(event.target.value); setPreviewUrl('');
          setCandidateResult(null); setCandidateError('');
        }}>
          {images.map((image) => <option key={image.id} value={image.id}>
            {new Date(image.capturedAt).toLocaleString()} · {image.width} × {image.height}
          </option>)}
        </select>
        <button type="button" disabled={!selectedImage || generating || capturing}
          onClick={() => void requestCandidates()}>
          {generating ? 'Generating…' : 'Generate line candidates'}
        </button>
        {generating && <p role="status">Generating line candidates…</p>}
        {candidateError && <p role="alert">{candidateError}</p>}
        {candidateResult && <p role="status">Generation completed: {candidateResult.candidates.length} line candidates.
          Review each line before using it as a parking space.</p>}
        {previewUrl && <div className="camera-reference-preview">
          <img src={previewUrl} alt="Selected camera reference frame" />
          {candidateResult && <svg viewBox="0 0 1000 1000" preserveAspectRatio="none"
            role="img" aria-label="Generated line candidates">
            {candidateResult.candidates.map((line, index) => <line key={index}
              x1={line.points[0].x * 1000} y1={line.points[0].y * 1000}
              x2={line.points[1].x * 1000} y2={line.points[1].y * 1000} />)}
          </svg>}
        </div>}
      </> : <p>No reference images saved yet.</p>}
    </section>}
  </main>;
}
