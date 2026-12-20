import { beforeEach, describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { CameraConnectionStatus } from '../../../src/features/camera-management/components/CameraConnectionStatus';
import { CameraManagementPage } from '../../../src/features/camera-management/pages/CameraManagementPage';
import { captureReferenceImage, generateCandidates, getCameras, getReferenceImageBlob, getReferenceImages,
  testCameraConnection } from '../../../src/features/camera-management/api/cameraApi';

vi.mock('../../../src/features/camera-management/api/cameraApi', () => ({
  getCameras: vi.fn(), testCameraConnection: vi.fn(), getReferenceImages: vi.fn(),
  captureReferenceImage: vi.fn(), getReferenceImageBlob: vi.fn(), generateCandidates: vi.fn(),
}));

function page() {
  const router = createMemoryRouter([{ path: '/cameras', element: <CameraManagementPage /> }],
    { initialEntries: ['/cameras'] });
  render(<RouterProvider router={router} />);
}

describe('camera management skeleton', () => {
  it('exports the camera connection status component', () => {
    expect(CameraConnectionStatus).toBeDefined();
  });
});

describe('CCTV connection test', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(getReferenceImages).mockResolvedValue([]);
  });

  it('shows measured connection details after a successful test', async () => {
    vi.mocked(getCameras).mockResolvedValue([{ id: 'cam-1', name: 'Entrance', floorId: 'f1',
      zoneId: 'z1', status: 'OFFLINE', lastFrameAt: null }]);
    vi.mocked(testCameraConnection).mockResolvedValue({ cameraId: 'cam-1', connected: true,
      width: 1920, height: 1080, lastFrameAt: '2026-12-01T00:00:00Z' });
    page();
    fireEvent.click(await screen.findByRole('button', { name: 'Test connection' }));
    await waitFor(() => expect(testCameraConnection).toHaveBeenCalledWith('cam-1'));
    expect(await screen.findByText('Connection successful')).toBeInTheDocument();
    expect(screen.getByText('Resolution: 1920 × 1080')).toBeInTheDocument();
  });

  it('distinguishes an offline camera from an unavailable test service', async () => {
    vi.mocked(getCameras).mockResolvedValue([{ id: 'cam-1', name: 'Entrance', floorId: 'f1',
      zoneId: 'z1', status: 'OFFLINE', lastFrameAt: null }]);
    vi.mocked(testCameraConnection).mockResolvedValueOnce({ cameraId: 'cam-1', connected: false,
      width: null, height: null, lastFrameAt: null }).mockRejectedValueOnce(new Error('Unavailable'));
    page();
    fireEvent.click(await screen.findByRole('button', { name: 'Test connection' }));
    expect(await screen.findByText('Connection failed')).toBeInTheDocument();
    fireEvent.click(screen.getByRole('button', { name: 'Test connection' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('could not run');
  });

  it('captures and previews a saved reference image', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(true);
    Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: vi.fn(() => 'blob:reference') });
    Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: vi.fn() });
    const image = { id: 'image-1', cameraId: 'cam-1', configVersion: 0, width: 32,
      height: 16, capturedAt: '2026-12-06T00:00:00Z' };
    vi.mocked(getCameras).mockResolvedValue([{ id: 'cam-1', name: 'Entrance', floorId: 'f1',
      zoneId: 'z1', status: 'ONLINE', lastFrameAt: null }]);
    vi.mocked(getReferenceImages).mockResolvedValue([]);
    vi.mocked(captureReferenceImage).mockResolvedValue(image);
    vi.mocked(getReferenceImageBlob).mockResolvedValue(new Blob(['jpeg'], { type: 'image/jpeg' }));
    page();
    fireEvent.click(await screen.findByRole('button', { name: 'Capture reference image' }));
    await waitFor(() => expect(captureReferenceImage).toHaveBeenCalledWith('cam-1'));
    expect(await screen.findByRole('img', { name: 'Selected camera reference frame' }))
      .toHaveAttribute('src', 'blob:reference');
    expect(getReferenceImageBlob).toHaveBeenCalledWith('cam-1', 'image-1');
    confirm.mockRestore();
  });

  it('keeps the saved list unchanged when capture fails', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(true);
    vi.mocked(getCameras).mockResolvedValue([{ id: 'cam-1', name: 'Entrance', floorId: 'f1',
      zoneId: 'z1', status: 'OFFLINE', lastFrameAt: null }]);
    vi.mocked(captureReferenceImage).mockRejectedValue(new Error('Camera offline'));
    page();
    fireEvent.click(await screen.findByRole('button', { name: 'Capture reference image' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('Could not capture');
    expect(screen.getByText('No reference images saved yet.')).toBeInTheDocument();
    confirm.mockRestore();
  });

  it('generates and displays line candidates for the selected image', async () => {
    const image = { id: 'image-1', cameraId: 'cam-1', configVersion: 0, width: 32,
      height: 16, capturedAt: '2026-12-06T00:00:00Z' };
    vi.mocked(getCameras).mockResolvedValue([{ id: 'cam-1', name: 'Entrance', floorId: 'f1',
      zoneId: 'z1', status: 'ONLINE', lastFrameAt: null }]);
    vi.mocked(getReferenceImages).mockResolvedValue([image]);
    vi.mocked(getReferenceImageBlob).mockResolvedValue(new Blob(['jpeg'], { type: 'image/jpeg' }));
    vi.mocked(generateCandidates).mockResolvedValue({ cameraId: 'cam-1', referenceImageId: 'image-1',
      width: 32, height: 16, candidates: [{ kind: 'LINE', points: [{ x: 0.1, y: 0.2 },
        { x: 0.8, y: 0.9 }] }] });
    Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: vi.fn(() => 'blob:reference') });
    Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: vi.fn() });
    page();
    fireEvent.click(await screen.findByRole('button', { name: 'Generate line candidates' }));
    await waitFor(() => expect(generateCandidates).toHaveBeenCalledWith('cam-1', 'image-1'));
    expect(await screen.findByText(/Generation completed: 1 line candidates/)).toBeInTheDocument();
    expect(await screen.findByRole('img', { name: 'Generated line candidates' })).toBeInTheDocument();
  });

  it('shows a failure when candidate generation cannot run', async () => {
    const image = { id: 'image-1', cameraId: 'cam-1', configVersion: 0, width: 32,
      height: 16, capturedAt: '2026-12-06T00:00:00Z' };
    vi.mocked(getCameras).mockResolvedValue([{ id: 'cam-1', name: 'Entrance', floorId: 'f1',
      zoneId: 'z1', status: 'ONLINE', lastFrameAt: null }]);
    vi.mocked(getReferenceImages).mockResolvedValue([image]);
    vi.mocked(generateCandidates).mockRejectedValue(new Error('Unavailable'));
    page();
    fireEvent.click(await screen.findByRole('button', { name: 'Generate line candidates' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('Candidate generation failed');
  });
});
