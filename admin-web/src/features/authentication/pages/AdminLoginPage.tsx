import { Navigate } from 'react-router';
import { AdminLoginForm } from '../components/AdminLoginForm';
import { useAuthSession } from '../hooks/useAuthSession';
import './admin-login.css';

export function AdminLoginPage() {
  const { user, loading } = useAuthSession();
  if (loading) return <main className="admin-login-loading"><p role="status">Checking session…</p></main>;
  if (user) return <Navigate to="/" replace />;
  return <main className="admin-login">
    <section className="admin-login-intro" aria-label="Smart Parking 소개">
      <div className="admin-login-brand"><span className="admin-login-mark">P</span>Smart Parking</div>
      <div className="admin-login-intro-content">
        <h1>주차면을 확인하고,<br />현장을 운영하세요.</h1>
        <p>도면과 카메라, 주차면 상태를 한곳에서</p>
        <div className="admin-login-illustration" aria-hidden="true">
          <span>P</span><span>P</span><span>P</span>
        </div>
        <span className="admin-login-live">실시간 운영 현황</span>
      </div>
      <small>© 2026 Smart Parking</small>
    </section>
    <section className="admin-login-panel">
      <div className="admin-login-form-wrap">
        <h2>관리자 로그인</h2>
        <p className="admin-login-subtitle">등록된 관리자 계정으로 접속해 주세요.</p>
        <AdminLoginForm />
        <aside className="admin-login-help"><strong>관리자 계정 안내</strong><p>계정 발급과 권한 변경은 운영 책임자에게 문의하세요.</p></aside>
        <p className="admin-login-security">안전한 접속을 위해 사용 후 로그아웃해 주세요.</p>
      </div>
      <footer>관리자 웹 v0.1 · Smart Parking</footer>
    </section>
  </main>;
}
