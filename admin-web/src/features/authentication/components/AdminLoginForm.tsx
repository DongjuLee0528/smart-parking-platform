import { useState, type FormEvent } from 'react';
import { useAuthSession } from '../hooks/useAuthSession';

export function AdminLoginForm() {
  const { login, error, configured } = useAuthSession();
  const [busy, setBusy] = useState(false);
  const [formError, setFormError] = useState('');

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = event.currentTarget;
    const data = new FormData(form);
    setBusy(true);
    setFormError('');
    try {
      await login(String(data.get('email')).trim(), String(data.get('password')),
        data.get('remember') === 'on');
      form.reset();
    } catch {
      setFormError('로그인하지 못했습니다. 이메일과 비밀번호를 확인해 주세요.');
    } finally {
      setBusy(false);
    }
  }

  return <form className="admin-login-form" onSubmit={submit}>
    <label htmlFor="admin-email">이메일</label>
    <input id="admin-email" name="email" type="email" autoComplete="username" placeholder="관리자 이메일 입력" required />
    <label htmlFor="admin-password">비밀번호</label>
    <input id="admin-password" name="password" type="password" autoComplete="current-password" placeholder="비밀번호 입력" required />
    <label className="admin-login-remember" htmlFor="admin-remember">
      <input id="admin-remember" name="remember" type="checkbox" /> 로그인 상태 유지
    </label>
    <button type="submit" disabled={!configured || busy}>{busy ? '로그인 중…' : '관리자 로그인'}</button>
    {!configured && <p role="alert">Firebase 웹 설정이 없습니다.</p>}
    {(formError || error) && <p role="alert">{formError || error}</p>}
  </form>;
}
