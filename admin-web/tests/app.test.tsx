import { render, screen } from '@testing-library/react';
import { describe, expect, it } from 'vitest';
import { App } from '../src/app/App';

describe('App', () => {
  it('requires Firebase configuration before sign-in', async () => {
    render(<App />);

    expect(await screen.findByRole('heading', { name: '관리자 로그인' })).toBeInTheDocument();
    expect(screen.getByText('Firebase 웹 설정이 없습니다.')).toBeInTheDocument();
  });
});
