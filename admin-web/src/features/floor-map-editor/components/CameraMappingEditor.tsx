import { useEffect, useRef, useState, type PointerEvent } from 'react';
import axios from 'axios';
import { generateCandidates, getReferenceImageBlob, getReferenceImages,
  type CandidateResult, type ReferenceImage } from '../../camera-management/api/cameraApi';
import type { FloorCamera } from '../api/floorMapApi';
import type { ParkingSpace, Point } from '../types/FloorMap';
import { movePolygon } from '../geometry';

type Props = {
  space: ParkingSpace;
  cameras: FloorCamera[];
  disabled: boolean;
  onChange: (mappings: ParkingSpace['cameraMappings']) => void;
};

type Drag = { kind: 'draw' | 'move' | 'vertex'; start: Point; points: Point[]; index?: number };

function position(event: PointerEvent<SVGElement>): Point | null {
  const svg = event.currentTarget instanceof SVGSVGElement
    ? event.currentTarget : event.currentTarget.ownerSVGElement;
  const rect = svg?.getBoundingClientRect();
  if (!rect?.width || !rect.height) return null;
  return {
    x: Math.max(0, Math.min(1, (event.clientX - rect.left) / rect.width)),
    y: Math.max(0, Math.min(1, (event.clientY - rect.top) / rect.height)),
  };
}

function rectangle(start: Point, end: Point): Point[] | null {
  const left = Math.min(start.x, end.x);
  const right = Math.max(start.x, end.x);
  const top = Math.min(start.y, end.y);
  const bottom = Math.max(start.y, end.y);
  if (right - left < 0.01 || bottom - top < 0.01) return null;
  return [{ x: left, y: top }, { x: right, y: top }, { x: right, y: bottom }, { x: left, y: bottom }];
}

function hasArea(points: Point[]): boolean {
  const twiceArea = points.reduce((sum, point, index) => {
    const next = points[(index + 1) % points.length];
    return sum + point.x * next.y - next.x * point.y;
  }, 0);
  return Math.abs(twiceArea) > 0.0002;
}

export function CameraMappingEditor({ space, cameras, disabled, onChange }: Props) {
  const [cameraId, setCameraId] = useState(space.cameraMappings[0]?.cameraId ?? '');
  const [frame, setFrame] = useState<File | null>(null);
  const [frameUrl, setFrameUrl] = useState<string | null>(null);
  const [frameSize, setFrameSize] = useState<{ width: number; height: number } | null>(null);
  const [referenceImages, setReferenceImages] = useState<ReferenceImage[]>([]);
  const [referenceImageId, setReferenceImageId] = useState('');
  const [referenceError, setReferenceError] = useState('');
  const [candidateResult, setCandidateResult] = useState<CandidateResult | null>(null);
  const [candidateError, setCandidateError] = useState('');
  const [generating, setGenerating] = useState(false);
  const [draft, setDraft] = useState<Point[] | null>(null);
  const drag = useRef<Drag | null>(null);
  const mapping = space.cameraMappings.find((item) => item.cameraId === cameraId);

  useEffect(() => {
    if (!cameraId) return;
    let active = true;
    setReferenceImages([]);
    setReferenceImageId('');
    setReferenceError('');
    getReferenceImages(cameraId).then((images) => {
      if (!active) return;
      setReferenceImages(images);
      setReferenceImageId(images[0]?.id ?? '');
    }).catch(() => { if (active) setReferenceError('기준 영상을 불러오지 못했습니다.'); });
    return () => { active = false; };
  }, [cameraId]);

  useEffect(() => {
    let active = true;
    let url: string | null = null;
    setFrameUrl(null);
    setFrameSize(null);
    setCandidateResult(null);
    setCandidateError('');
    setReferenceError('');
    if (frame) {
      url = URL.createObjectURL(frame);
      setFrameUrl(url);
    } else if (cameraId && referenceImageId) {
      getReferenceImageBlob(cameraId, referenceImageId).then((blob) => {
        if (!active) return;
        url = URL.createObjectURL(blob);
        setFrameUrl(url);
      }).catch(() => { if (active) setReferenceError('기준 영상을 표시하지 못했습니다.'); });
    }
    return () => { active = false; if (url) URL.revokeObjectURL(url); };
  }, [cameraId, referenceImageId, frame]);

  function chooseCamera(id: string) {
    setCameraId(id);
    setFrame(null);
    setFrameUrl(null);
    setFrameSize(null);
    setReferenceImageId('');
    setDraft(null);
    drag.current = null;
    setCandidateResult(null);
    setCandidateError('');
  }

  function savePolygon(points: Point[]) {
    if (!cameraId || disabled) return;
    if (mapping) {
      onChange(space.cameraMappings.map((item) => item.cameraId === cameraId
        ? { ...item, imagePolygon: points } : item));
      return;
    }
    if (space.cameraMappings.length >= 8) return;
    const used = new Set(space.cameraMappings.map((item) => item.priority));
    let priority = 1;
    while (used.has(priority)) priority++;
    onChange([...space.cameraMappings, { cameraId, priority, imagePolygon: points }]);
  }

  function begin(event: PointerEvent<SVGSVGElement>) {
    if (disabled || !frameSize || !cameraId) return;
    const point = position(event);
    if (!point) return;
    drag.current = { kind: 'draw', start: point, points: [] };
    setDraft(null);
    event.currentTarget.setPointerCapture?.(event.pointerId);
  }

  function beginExisting(event: PointerEvent<SVGElement>, kind: 'move' | 'vertex', index?: number) {
    if (disabled || !mapping) return;
    const point = position(event);
    if (!point) return;
    event.stopPropagation();
    drag.current = { kind, start: point, points: mapping.imagePolygon, index };
    setDraft(null);
    event.currentTarget.ownerSVGElement?.setPointerCapture?.(event.pointerId);
  }

  function moved(active: Drag, end: Point): Point[] | null {
    if (active.kind === 'draw') return rectangle(active.start, end);
    if (active.kind === 'move') return movePolygon(active.points,
      end.x - active.start.x, end.y - active.start.y);
    return active.points.map((point, index) => index === active.index ? end : point);
  }

  function move(event: PointerEvent<SVGSVGElement>) {
    if (!drag.current) return;
    const point = position(event);
    if (point) setDraft(moved(drag.current, point));
  }

  function finish(event: PointerEvent<SVGSVGElement>) {
    const active = drag.current;
    if (!active) return;
    const point = position(event);
    const points = point && moved(active, point);
    drag.current = null;
    setDraft(null);
    if (points && hasArea(points)) savePolygon(points);
  }

  async function requestCandidates() {
    if (!cameraId || !referenceImageId || generating || disabled) return;
    setGenerating(true);
    setCandidateError('');
    setCandidateResult(null);
    try {
      setCandidateResult(await generateCandidates(cameraId, referenceImageId));
    } catch (error) {
      const code = axios.isAxiosError<{ code?: string }>(error) ? error.response?.data?.code : undefined;
      setCandidateError(code === 'VERSION_CONFLICT'
        ? '카메라 설정이 변경됐습니다. 기준 영상을 다시 저장하세요.'
        : '주차선 후보를 생성하지 못했습니다. AI 서버와 기준 영상을 확인하세요.');
    } finally { setGenerating(false); }
  }

  const polygon = draft ?? mapping?.imagePolygon;
  const selectedCamera = cameras.find((camera) => camera.id === cameraId);
  return <section className="map-camera-section" aria-label="카메라 영역 연결">
    <h3>카메라 영역 연결</h3>
    <p className="map-help">이 주차면 ID에 도면 위치와 카메라 화면 영역을 함께 저장합니다.</p>
    <label htmlFor="map-camera">카메라</label>
    <select id="map-camera" value={cameraId} disabled={disabled || generating || !cameras.length}
      onChange={(event) => chooseCamera(event.target.value)}>
      <option value="">카메라 선택</option>
      {cameraId && !selectedCamera && <option value={cameraId}>이 층에서 찾을 수 없는 기존 연결 카메라</option>}
      {cameras.map((camera) => <option key={camera.id} value={camera.id}
        disabled={space.cameraMappings.length >= 8 && !space.cameraMappings.some((item) => item.cameraId === camera.id)}>
        {camera.name}</option>)}
    </select>
    {!cameras.length && <p className="map-hint">이 층에 등록된 카메라가 없습니다.</p>}
    {mapping && !selectedCamera && <p role="alert" className="map-message map-error">
      기존 카메라가 이 층에 없습니다. 연결을 해제하거나 올바른 카메라로 다시 지정하세요.
    </p>}
    {selectedCamera && <>
      <p className="map-hint">{selectedCamera.name} · {selectedCamera.status} · {mapping ? '영역 연결됨' : '영역 미설정'}</p>
      <label htmlFor="map-reference-image">저장된 기준 영상</label>
      <select id="map-reference-image" value={frame ? '' : referenceImageId}
        disabled={disabled || generating || !referenceImages.length}
        onChange={(event) => { setFrame(null); setReferenceImageId(event.target.value); }}>
        <option value="">기준 영상 선택</option>
        {referenceImages.map((image) => <option key={image.id} value={image.id}>
          {new Date(image.capturedAt).toLocaleString()} · {image.width} × {image.height}
        </option>)}
      </select>
      {referenceError && <p role="alert" className="map-message map-error">{referenceError}</p>}
      {!referenceImages.length && !referenceError && <p className="map-hint">저장된 기준 영상이 없으면 아래에서 같은 카메라 화면을 선택하세요.</p>}
      <label htmlFor="map-camera-frame">카메라 정지 화면 (PNG 또는 JPEG)</label>
      <input id="map-camera-frame" type="file" accept="image/png,image/jpeg" disabled={disabled || generating}
        onChange={(event) => {
          const next = event.target.files?.[0] ?? null;
          setFrame(next && ['image/png', 'image/jpeg'].includes(next.type) ? next : null);
          if (next) setReferenceImageId('');
          setFrameSize(null);
        }} />
      <p className="map-hint">직접 선택한 화면은 브라우저에서만 표시됩니다. AI 후보는 저장된 기준 영상에서만 생성됩니다.</p>
      <button type="button" disabled={disabled || generating || !referenceImageId || !!frame || !frameSize}
        onClick={() => void requestCandidates()}>{generating ? '주차선 찾는 중…' : '주차선 후보 보기'}</button>
      {generating && <p role="status" className="map-hint">주차선 후보를 생성하고 있습니다…</p>}
      {candidateError && <p role="alert" className="map-message map-error">{candidateError}</p>}
      {candidateResult && <p role="status" className="map-hint">
        주차선 후보 {candidateResult.candidates.length}개. 선을 참고해 주차면 영역을 직접 검수하세요.
      </p>}
      {frameUrl && <div className="map-camera-canvas" style={frameSize ? { aspectRatio: `${frameSize.width} / ${frameSize.height}` } : undefined}>
        <img src={frameUrl} alt={selectedCamera.name + ' 정지 화면'} draggable={false}
          onLoad={(event) => setFrameSize({ width: event.currentTarget.naturalWidth,
            height: event.currentTarget.naturalHeight })} />
        {frameSize && <svg viewBox="0 0 1000 1000" preserveAspectRatio="none" aria-label="카메라 영역 지정"
          onPointerDown={begin} onPointerMove={move} onPointerUp={finish}
          onPointerCancel={() => { drag.current = null; setDraft(null); }}>
          {candidateResult?.candidates.map((line, index) => <line key={index} className="map-camera-candidate"
            x1={line.points[0].x * 1000} y1={line.points[0].y * 1000}
            x2={line.points[1].x * 1000} y2={line.points[1].y * 1000} />)}
          {polygon && <polygon className="map-camera-polygon"
            points={polygon.map((point) => `${point.x * 1000},${point.y * 1000}`).join(' ')}
            role="button" tabIndex={0} aria-label="카메라 주차면 영역 이동"
            onPointerDown={(event) => beginExisting(event, 'move')}
            onKeyDown={(event) => {
              if (!mapping || disabled || !event.key.startsWith('Arrow')) return;
              event.preventDefault();
              const dx = event.key === 'ArrowLeft' ? -0.01 : event.key === 'ArrowRight' ? 0.01 : 0;
              const dy = event.key === 'ArrowUp' ? -0.01 : event.key === 'ArrowDown' ? 0.01 : 0;
              savePolygon(movePolygon(mapping.imagePolygon, dx, dy));
            }} />}
          {mapping && polygon?.map((point, index) => <circle key={index} className="map-camera-vertex"
            cx={point.x * 1000} cy={point.y * 1000} r="30" role="button" tabIndex={0}
            aria-label={`카메라 영역 꼭짓점 ${index + 1} 수정`}
            onPointerDown={(event) => beginExisting(event, 'vertex', index)}
            onKeyDown={(event) => {
              if (disabled || !event.key.startsWith('Arrow')) return;
              event.preventDefault();
              const dx = event.key === 'ArrowLeft' ? -0.01 : event.key === 'ArrowRight' ? 0.01 : 0;
              const dy = event.key === 'ArrowUp' ? -0.01 : event.key === 'ArrowDown' ? 0.01 : 0;
              const changed = mapping.imagePolygon.map((current, position) => position === index
                ? { x: Math.max(0, Math.min(1, current.x + dx)),
                  y: Math.max(0, Math.min(1, current.y + dy)) } : current);
              if (hasArea(changed)) savePolygon(changed);
            }} />)}
        </svg>}
      </div>}
      {frameSize && <p className="map-hint">빈 곳을 드래그해 영역을 추가하거나 다시 그리세요. 영역을 끌어 이동하고 꼭짓점을 끌어 수정하세요.</p>}
    </>}
    {mapping && <button type="button" disabled={disabled} onClick={() =>
      onChange(space.cameraMappings.filter((item) => item.cameraId !== cameraId))}>이 카메라 연결 해제</button>}
    {space.cameraMappings.length > 0 && <p className="map-hint">연결된 카메라 {space.cameraMappings.length}개 · 저장 버튼으로 확정</p>}
  </section>;
}
