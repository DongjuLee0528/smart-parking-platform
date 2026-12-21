import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { createMemoryRouter, RouterProvider } from 'react-router';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { FloorMapEditor } from '../../../src/features/floor-map-editor/components/FloorMapEditor';
import { FloorMapEditorPage } from '../../../src/features/floor-map-editor/pages/FloorMapEditorPage';
import { generateCandidates, getReferenceImageBlob, getReferenceImages }
  from '../../../src/features/camera-management/api/cameraApi';
import { getFloorCameras, getFloorDrawing, getFloorMap, getParkingSpaces, saveFloorDrawing, saveParkingSpaces }
  from '../../../src/features/floor-map-editor/api/floorMapApi';
import type { FloorMap, ParkingSpace } from '../../../src/features/floor-map-editor/types/FloorMap';

vi.mock('../../../src/features/floor-map-editor/api/floorMapApi', () => ({
  getFloorMap: vi.fn(),
  saveFloorDrawing: vi.fn(),
  getFloorDrawing: vi.fn(),
  getParkingSpaces: vi.fn(),
  saveParkingSpaces: vi.fn(),
  getFloorCameras: vi.fn(),
}));
vi.mock('../../../src/features/camera-management/api/cameraApi', () => ({
  generateCandidates: vi.fn(), getReferenceImageBlob: vi.fn(), getReferenceImages: vi.fn(),
}));

const map: FloorMap = {
  floorId: 'floor-id', floorName: 'B2', mapVersion: 2,
  drawing: { version: 2, url: '/api/v1/floors/floor-id/map/drawing', mediaType: 'image/png',
    width: 1000, height: 500 },
  zones: [{ id: 'zone-1', name: 'B' }],
};
const existing: ParkingSpace = {
  id: 'space-1', zoneId: 'zone-1', spaceNumber: 'B-12', type: 'GENERAL', active: true,
  mapPolygon: [{ x: 0.2, y: 0.2 }, { x: 0.28, y: 0.2 }, { x: 0.28, y: 0.32 }, { x: 0.2, y: 0.32 }],
  cameraMappings: [{ cameraId: 'camera-1', priority: 1, imagePolygon: [
    { x: 0.1, y: 0.1 }, { x: 0.2, y: 0.1 }, { x: 0.2, y: 0.2 },
  ] }],
};

describe('floor map editor', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    Object.defineProperty(URL, 'createObjectURL', { configurable: true, value: vi.fn(() => 'blob:floor') });
    Object.defineProperty(URL, 'revokeObjectURL', { configurable: true, value: vi.fn() });
    vi.mocked(getFloorMap).mockResolvedValue(map);
    vi.mocked(getFloorDrawing).mockResolvedValue(new Blob(['image'], { type: 'image/png' }));
    vi.mocked(getParkingSpaces).mockResolvedValue({ floorId: 'floor-id', version: 2, spaces: [existing] });
    vi.mocked(getFloorCameras).mockResolvedValue([
      { id: 'camera-1', floorId: 'floor-id', name: 'Entry camera', status: 'ONLINE' },
      { id: 'camera-2', floorId: 'floor-id', name: 'Aisle camera', status: 'ONLINE' },
    ]);
    vi.mocked(getReferenceImages).mockResolvedValue([]);
  });

  it('uploads a drawing with the current version', async () => {
    vi.mocked(getFloorMap).mockResolvedValueOnce({ ...map, drawing: null }).mockResolvedValue({
      ...map, mapVersion: 3, drawing: { ...map.drawing!, version: 3 },
    });
    vi.mocked(getParkingSpaces).mockResolvedValueOnce({ floorId: 'floor-id', version: 2, spaces: [] })
      .mockResolvedValue({ floorId: 'floor-id', version: 3, spaces: [] });
    vi.mocked(saveFloorDrawing).mockResolvedValue({ ...map.drawing!, version: 3 });
    render(<FloorMapEditor floorId="floor-id" />);
    expect(await screen.findByText('등록된 도면 없음')).toBeInTheDocument();
    const file = new File(['image'], 'map.png', { type: 'image/png' });
    fireEvent.change(screen.getByLabelText('도면 교체'), { target: { files: [file] } });
    fireEvent.click(screen.getByRole('button', { name: '도면 등록·교체' }));
    await waitFor(() => expect(saveFloorDrawing).toHaveBeenCalledWith('floor-id', 2, file));
    expect(await screen.findByText('도면 버전 3')).toBeInTheDocument();
    expect(screen.getByRole('status')).toHaveTextContent('도면이 저장되었습니다.');
  });

  it('places a space and preserves existing camera mappings when saving', async () => {
    vi.mocked(saveParkingSpaces).mockResolvedValue({ floorId: 'floor-id', version: 3, spaces: [existing] });
    render(<FloorMapEditor floorId="floor-id" />);
    const canvas = await screen.findByLabelText('주차면 도면');
    Object.defineProperty(canvas, 'getBoundingClientRect', { value: () => ({
      left: 0, top: 0, width: 1000, height: 500,
    }) });
    fireEvent.click(screen.getByRole('button', { name: '주차면 추가' }));
    fireEvent.pointerDown(canvas.querySelector('rect')!, { clientX: 600, clientY: 250, pointerId: 1 });
    fireEvent.change(screen.getByLabelText('주차면 번호'), { target: { value: 'B-13' } });
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    await waitFor(() => expect(saveParkingSpaces).toHaveBeenCalledWith('floor-id', 2, [
      existing,
      expect.objectContaining({ id: null, zoneId: 'zone-1', spaceNumber: 'B-13',
        cameraMappings: [], mapPolygon: expect.arrayContaining([expect.objectContaining({ x: 0.56 })]) }),
    ]));
  });

  it('requires a unique number in the zone and saves the selected space type', async () => {
    vi.mocked(saveParkingSpaces).mockResolvedValue({ floorId: 'floor-id', version: 3, spaces: [existing] });
    render(<FloorMapEditor floorId="floor-id" />);
    await screen.findByRole('button', { name: '주차면 B-12' });
    fireEvent.click(screen.getByRole('button', { name: '주차면 추가' }));
    fireEvent.click(screen.getByRole('button', { name: '가운데 배치' }));
    fireEvent.change(screen.getByLabelText('주차면 번호'), { target: { value: ' b-12 ' } });
    expect(screen.getByRole('alert')).toHaveTextContent('중복된 주차면 번호');
    expect(screen.getByRole('button', { name: '변경 사항 저장' })).toBeDisabled();
    fireEvent.change(screen.getByLabelText('주차면 번호'), { target: { value: 'B-13' } });
    fireEvent.click(screen.getByRole('button', { name: '전기차' }));
    expect(screen.getByRole('button', { name: '전기차' })).toHaveAttribute('aria-pressed', 'true');
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    await waitFor(() => expect(saveParkingSpaces).toHaveBeenCalled());
    expect(vi.mocked(saveParkingSpaces).mock.calls[0][2][1]).toEqual(expect.objectContaining({
      zoneId: 'zone-1', spaceNumber: 'B-13', type: 'ELECTRIC',
    }));
  });

  it('moves and rotates a selected space without removing its camera mapping', async () => {
    vi.mocked(saveParkingSpaces).mockResolvedValue({ floorId: 'floor-id', version: 3, spaces: [existing] });
    render(<FloorMapEditor floorId="floor-id" />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    fireEvent.change(screen.getByLabelText('X 좌표'), { target: { value: '300' } });
    fireEvent.click(screen.getByRole('button', { name: '오른쪽으로 90° 회전' }));
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    await waitFor(() => expect(saveParkingSpaces).toHaveBeenCalled());
    const saved = vi.mocked(saveParkingSpaces).mock.calls[0][2][0];
    expect(saved.cameraMappings).toEqual(existing.cameraMappings);
    expect(saved.mapPolygon).not.toEqual(existing.mapPolygon);
    expect(saved.mapPolygon.every((point) => point.x >= 0 && point.x <= 1 && point.y >= 0 && point.y <= 1))
      .toBe(true);
    const width = Math.max(...saved.mapPolygon.map((point) => point.x))
      - Math.min(...saved.mapPolygon.map((point) => point.x));
    expect(width).toBeCloseTo(0.06);
  });

  it('saves a camera image area under the selected parking space without changing its map area', async () => {
    vi.mocked(saveParkingSpaces).mockResolvedValue({ floorId: 'floor-id', version: 3, spaces: [existing] });
    render(<FloorMapEditor floorId="floor-id" />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    fireEvent.change(screen.getByLabelText('카메라'), { target: { value: 'camera-2' } });
    fireEvent.change(screen.getByLabelText('카메라 정지 화면 (PNG 또는 JPEG)'),
      { target: { files: [new File(['image'], 'frame.png', { type: 'image/png' })] } });
    const image = await screen.findByAltText('Aisle camera 정지 화면');
    Object.defineProperty(image, 'naturalWidth', { value: 800 });
    Object.defineProperty(image, 'naturalHeight', { value: 400 });
    fireEvent.load(image);
    const canvas = screen.getByLabelText('카메라 영역 지정');
    Object.defineProperty(canvas, 'getBoundingClientRect', { value: () => ({
      left: 0, top: 0, width: 200, height: 100,
    }) });
    fireEvent.pointerDown(canvas, { clientX: 20, clientY: 10, pointerId: 1 });
    fireEvent.pointerUp(canvas, { clientX: 100, clientY: 60, pointerId: 1 });
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    await waitFor(() => expect(saveParkingSpaces).toHaveBeenCalled());
    const saved = vi.mocked(saveParkingSpaces).mock.calls[0][2][0];
    expect(saved.id).toBe('space-1');
    expect(saved.mapPolygon).toEqual(existing.mapPolygon);
    expect(saved.cameraMappings).toEqual([existing.cameraMappings[0], {
      cameraId: 'camera-2', priority: 2, imagePolygon: [
        { x: 0.1, y: 0.1 }, { x: 0.5, y: 0.1 }, { x: 0.5, y: 0.6 }, { x: 0.1, y: 0.6 },
      ],
    }]);
  });

  it('reviews generated lines and saves an adjusted camera polygon', async () => {
    const reference = { id: 'reference-1', cameraId: 'camera-1', configVersion: 0,
      width: 800, height: 400, capturedAt: '2026-12-09T00:00:00Z' };
    vi.mocked(getReferenceImages).mockResolvedValue([reference]);
    vi.mocked(getReferenceImageBlob).mockResolvedValue(new Blob(['jpeg'], { type: 'image/jpeg' }));
    vi.mocked(generateCandidates).mockResolvedValue({ cameraId: 'camera-1',
      referenceImageId: 'reference-1', width: 800, height: 400,
      candidates: [{ kind: 'LINE', points: [{ x: 0.1, y: 0.1 }, { x: 0.2, y: 0.2 }] }] });
    vi.mocked(saveParkingSpaces).mockResolvedValue({ floorId: 'floor-id', version: 3, spaces: [existing] });
    render(<FloorMapEditor floorId="floor-id" />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    await waitFor(() => expect(getReferenceImageBlob).toHaveBeenCalledWith('camera-1', 'reference-1'));
    const image = await screen.findByAltText('Entry camera 정지 화면');
    Object.defineProperty(image, 'naturalWidth', { value: 800 });
    Object.defineProperty(image, 'naturalHeight', { value: 400 });
    fireEvent.load(image);
    fireEvent.click(screen.getByRole('button', { name: '주차선 후보 보기' }));
    await waitFor(() => expect(generateCandidates).toHaveBeenCalledWith('camera-1', 'reference-1'));
    expect(await screen.findByText(/주차선 후보 1개/)).toBeInTheDocument();
    expect(screen.getByLabelText('카메라 영역 지정').querySelector('.map-camera-candidate')).toBeInTheDocument();
    fireEvent.keyDown(screen.getByRole('button', { name: '카메라 영역 꼭짓점 1 수정' }),
      { key: 'ArrowRight' });
    const cameraCanvas = screen.getByLabelText('카메라 영역 지정');
    Object.defineProperty(cameraCanvas, 'getBoundingClientRect', { value: () => ({
      left: 0, top: 0, width: 200, height: 100,
    }) });
    fireEvent.pointerDown(screen.getByRole('button', { name: '카메라 영역 꼭짓점 1 수정' }),
      { clientX: 22, clientY: 10, pointerId: 2 });
    fireEvent.pointerUp(cameraCanvas, { clientX: 30, clientY: 10, pointerId: 2 });
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    await waitFor(() => expect(saveParkingSpaces).toHaveBeenCalled());
    expect(vi.mocked(saveParkingSpaces).mock.calls[0][2][0].cameraMappings[0].imagePolygon[0].x)
      .toBeCloseTo(0.15);
  });

  it('shows and allows removal of a camera mapping no longer on the floor', async () => {
    vi.mocked(getFloorCameras).mockResolvedValue([]);
    render(<FloorMapEditor floorId="floor-id" />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    expect(screen.getByRole('option', { name: '이 층에서 찾을 수 없는 기존 연결 카메라' })).toBeInTheDocument();
    expect(screen.getByRole('alert')).toHaveTextContent('기존 카메라가 이 층에 없습니다');
    fireEvent.click(screen.getByRole('button', { name: '이 카메라 연결 해제' }));
    expect(screen.getByRole('button', { name: '변경 사항 저장' })).toBeEnabled();
  });

  it('deactivates a reviewed parking space when its deletion is saved', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(true);
    vi.mocked(saveParkingSpaces).mockResolvedValue({ floorId: 'floor-id', version: 3,
      spaces: [{ ...existing, active: false }] });
    render(<FloorMapEditor floorId="floor-id" />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    fireEvent.click(screen.getByRole('button', { name: '주차면 삭제' }));
    expect(screen.queryByRole('button', { name: '주차면 B-12' })).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    await waitFor(() => expect(saveParkingSpaces).toHaveBeenCalledWith('floor-id', 2,
      [{ ...existing, active: false }]));
    confirm.mockRestore();
  });

  it('keeps unsaved edits when the server rejects a stale version', async () => {
    vi.mocked(saveParkingSpaces).mockRejectedValue({
      isAxiosError: true, response: { status: 409, data: { code: 'VERSION_CONFLICT' } },
    });
    render(<FloorMapEditor floorId="floor-id" />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    fireEvent.change(screen.getByLabelText('주차면 번호'), { target: { value: 'B-14' } });
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('버전이 달라졌습니다');
    expect(screen.getByLabelText('주차면 번호')).toHaveValue('B-14');
    expect(getFloorMap).toHaveBeenCalledTimes(1);
  });

  it('does not describe an integrity conflict as a stale version', async () => {
    vi.mocked(saveParkingSpaces).mockRejectedValue({
      isAxiosError: true, response: { status: 409, data: { code: 'PARKING_SPACE_CONFLICT' } },
    });
    render(<FloorMapEditor floorId="floor-id" />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    fireEvent.change(screen.getByLabelText('주차면 번호'), { target: { value: 'B-14' } });
    fireEvent.click(screen.getByRole('button', { name: '변경 사항 저장' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('입력값과 연결 상태');
  });

  it('warns before leaving the editor with unsaved changes', async () => {
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(false);
    const router = createMemoryRouter([
      { path: '/', element: <div>Dashboard</div> },
      { path: '/floors/:floorId/map', element: <FloorMapEditorPage /> },
    ], { initialEntries: ['/floors/floor-id/map'] });
    render(<RouterProvider router={router} />);
    fireEvent.pointerDown(await screen.findByRole('button', { name: '주차면 B-12' }),
      { clientX: 200, clientY: 100, pointerId: 1 });
    fireEvent.change(screen.getByLabelText('주차면 번호'), { target: { value: 'B-14' } });
    fireEvent.click(screen.getByRole('link', { name: '대시보드' }));
    await waitFor(() => expect(confirm).toHaveBeenCalled());
    expect(screen.getByLabelText('주차면 번호')).toHaveValue('B-14');
    confirm.mockRestore();
  });
});
