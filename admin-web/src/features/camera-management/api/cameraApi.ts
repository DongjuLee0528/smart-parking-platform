import { apiClient } from '../../../shared/api/client';

export type Camera = { id: string; name: string; floorId: string; zoneId: string; status: string;
  lastFrameAt: string | null };
export type CameraHealth = { cameraId: string; connected: boolean; width: number | null;
  height: number | null; lastFrameAt: string | null };
export type ReferenceImage = { id: string; cameraId: string; configVersion: number;
  width: number; height: number; capturedAt: string };
export type LineCandidate = { kind: 'LINE'; points: [{ x: number; y: number }, { x: number; y: number }] };
export type CandidateResult = { cameraId: string; referenceImageId: string;
  width: number; height: number; candidates: LineCandidate[] };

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

export async function getReferenceImages(cameraId: string): Promise<ReferenceImage[]> {
  const response = await apiClient.get<{ data: { items: ReferenceImage[] } }>(
    `/admin/cameras/${encodeURIComponent(cameraId)}/reference-images`,
  );
  return response.data.data.items;
}

export async function captureReferenceImage(cameraId: string): Promise<ReferenceImage> {
  const response = await apiClient.post<{ data: ReferenceImage }>(
    `/admin/cameras/${encodeURIComponent(cameraId)}/reference-images`,
  );
  return response.data.data;
}

export async function getReferenceImageBlob(cameraId: string, imageId: string): Promise<Blob> {
  const response = await apiClient.get<Blob>(
    `/admin/cameras/${encodeURIComponent(cameraId)}/reference-images/${encodeURIComponent(imageId)}/image`,
    { responseType: 'blob' },
  );
  return response.data;
}

export async function generateCandidates(cameraId: string, imageId: string): Promise<CandidateResult> {
  const response = await apiClient.post<{ data: CandidateResult }>(
    `/admin/cameras/${encodeURIComponent(cameraId)}/reference-images/${encodeURIComponent(imageId)}/candidates`,
  );
  return response.data.data;
}
