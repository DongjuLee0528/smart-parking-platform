import { apiClient } from '../../../shared/api/client';

export type Camera = { id: string; name: string; floorId: string; zoneId: string; status: string;
  lastFrameAt: string | null };
export type CameraHealth = { cameraId: string; connected: boolean; width: number | null;
  height: number | null; lastFrameAt: string | null };

export async function getCameras(): Promise<Camera[]> {
  const cameras: Camera[] = [];
  for (let page = 0; ; page += 1) {
    const response = await apiClient.get<{ data: { items: Camera[]; totalElements: number } }>(
      '/admin/cameras', { params: { page, size: 100, sort: 'name,asc' } },
    );
    cameras.push(...response.data.data.items);
    if (cameras.length >= response.data.data.totalElements || response.data.data.items.length === 0) return cameras;
  }
}

export async function testCameraConnection(cameraId: string): Promise<CameraHealth> {
  const response = await apiClient.post<{ data: CameraHealth }>(
    `/admin/cameras/${encodeURIComponent(cameraId)}/connection-test`,
  );
  return response.data.data;
}
