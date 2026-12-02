import { beforeEach, describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { CameraConnectionStatus } from '../../../src/features/camera-management/components/CameraConnectionStatus';
import { CameraManagementPage } from '../../../src/features/camera-management/pages/CameraManagementPage';
import { getCameras, testCameraConnection } from '../../../src/features/camera-management/api/cameraApi';

vi.mock('../../../src/features/camera-management/api/cameraApi', () => ({
  getCameras: vi.fn(), testCameraConnection: vi.fn(),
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
  beforeEach(() => vi.clearAllMocks());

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
});
