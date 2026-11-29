import { beforeEach, describe, expect, it } from 'vitest';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { vi } from 'vitest';
import { InstallationJobStatus } from '../../../src/features/installation-job-monitoring/components/InstallationJobStatus';
import { InstallationReadinessPage } from '../../../src/features/installation-job-monitoring/pages/InstallationReadinessPage';
import { activateParkingLot, getInstallationReadiness } from '../../../src/features/installation-job-monitoring/api/installationJobApi';

vi.mock('../../../src/features/installation-job-monitoring/api/installationJobApi', () => ({
  getInstallationReadiness: vi.fn(),
  activateParkingLot: vi.fn(),
}));

function page() {
  const router = createMemoryRouter([
    { path: '/parking-lots/:lotId/installation-check', element: <InstallationReadinessPage /> },
    { path: '/parking-lots/:lotId/floors', element: <div>Floors</div> },
  ], { initialEntries: ['/parking-lots/lot-1/installation-check'] });
  render(<RouterProvider router={router} />);
}

describe('installation job monitoring skeleton', () => {
  it('exports the installation job status component', () => {
    expect(InstallationJobStatus).toBeDefined();
  });
});

describe('installation readiness page', () => {
  beforeEach(() => vi.clearAllMocks());

  it('shows missing items and refreshes to a ready result', async () => {
    vi.mocked(getInstallationReadiness).mockResolvedValueOnce({
      parkingLotId: 'lot-1', lotVersion: 0, active: false, ready: false,
      issues: [{ code: 'DRAWING_MISSING', floorId: 'floor-1', spaceId: null }],
    }).mockResolvedValueOnce({ parkingLotId: 'lot-1', lotVersion: 0, active: false, ready: true, issues: [] });
    page();
    expect(await screen.findByText('확인할 항목 1개')).toBeInTheDocument();
    expect(screen.getByText('층 도면을 등록하세요.')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: '주차장 운영 활성화' })).toBeDisabled();
    expect(screen.getByRole('link', { name: '층 도면 열기' })).toHaveAttribute('href', '/floors/floor-1/map');
    fireEvent.click(screen.getByRole('button', { name: '다시 검사' }));
    expect(await screen.findByText('설치 설정 검증 통과')).toBeInTheDocument();
    expect(getInstallationReadiness).toHaveBeenCalledTimes(2);
    expect(getInstallationReadiness).toHaveBeenCalledWith('lot-1');
  });

  it('reports a failed request and allows retry', async () => {
    vi.mocked(getInstallationReadiness).mockRejectedValueOnce(new Error('Network'))
      .mockResolvedValueOnce({ parkingLotId: 'lot-1', lotVersion: 0, active: false, ready: true, issues: [] });
    page();
    expect(await screen.findByRole('alert')).toHaveTextContent('설치 상태를 확인하지 못했습니다');
    fireEvent.click(screen.getByRole('button', { name: '다시 검사' }));
    await waitFor(() => expect(screen.getByText('설치 설정 검증 통과')).toBeInTheDocument());
  });

  it('confirms activation and shows the published state only after the server succeeds', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(true);
    vi.mocked(getInstallationReadiness).mockResolvedValueOnce({
      parkingLotId: 'lot-1', lotVersion: 4, active: false, ready: true, issues: [],
    }).mockResolvedValueOnce({
      parkingLotId: 'lot-1', lotVersion: 5, active: true, ready: true, issues: [],
    });
    vi.mocked(activateParkingLot).mockResolvedValue();
    page();
    fireEvent.click(await screen.findByRole('button', { name: '주차장 운영 활성화' }));
    await waitFor(() => expect(activateParkingLot).toHaveBeenCalledWith('lot-1', 4));
    expect(await screen.findByText('운영 중')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: '주차장 운영 활성화' })).not.toBeInTheDocument();
    confirm.mockRestore();
  });

  it('refreshes missing items when activation is rejected', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(true);
    vi.mocked(getInstallationReadiness).mockResolvedValueOnce({
      parkingLotId: 'lot-1', lotVersion: 4, active: false, ready: true, issues: [],
    }).mockResolvedValueOnce({ parkingLotId: 'lot-1', lotVersion: 5, active: false, ready: false,
      issues: [{ code: 'CAMERA_NOT_REPORTING', floorId: 'floor-1', spaceId: 'space-1' }],
    });
    vi.mocked(activateParkingLot).mockRejectedValueOnce({ isAxiosError: true, response: { status: 409 } });
    page();
    fireEvent.click(await screen.findByRole('button', { name: '주차장 운영 활성화' }));
    expect(await screen.findByText('확인할 항목 1개')).toBeInTheDocument();
    expect(screen.getByText('카메라 연결과 정상 프레임 수신을 확인하세요.')).toBeInTheDocument();
    expect(screen.getByText('설정이나 버전이 변경되었습니다. 검증 결과를 확인하고 다시 시도하세요.')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: '주차장 운영 활성화' })).toBeDisabled();
    confirm.mockRestore();
  });
});
