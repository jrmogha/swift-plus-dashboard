import React, { useState } from "react";
import { useAuth } from "../contexts/AuthContext";
import { supabase } from "../lib/supabase";
import { Navigate } from "react-router-dom";

export default function Login() {
  const { session, profile, loading } = useAuth();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [errorMsg, setErrorMsg] = useState("");

  if (loading) {
    return (
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', minHeight: '100vh', background: 'var(--bg-app)' }}>
        <p>جاري التحميل...</p>
      </div>
    );
  }

  if (session && profile) {
    if (profile.role === "super_admin") {
      return <Navigate to="/superadmin" replace />;
    } else if (profile.role === "store_owner") {
      return <Navigate to="/storeowner" replace />;
    }
  }

  async function submit(event) {
    event.preventDefault();
    setBusy(true);
    setErrorMsg("");
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    setBusy(false);
    if (error) {
      setErrorMsg("فشل تسجيل الدخول. يرجى التحقق من البريد وكلمة المرور.");
    }
  }

  return (
    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', minHeight: '100vh', background: 'var(--bg-app)' }}>
      <form onSubmit={submit} style={{
        background: 'var(--bg-card)',
        padding: '32px',
        borderRadius: 'var(--radius-lg)',
        border: '1px solid var(--border-subtle)',
        width: '100%',
        maxWidth: '400px',
        display: 'flex',
        flexDirection: 'column',
        gap: '24px'
      }}>
        <div style={{ textAlign: 'center' }}>
          <h2 style={{ color: 'var(--accent-gold)', margin: 0, fontSize: '24px' }}>تسجيل الدخول</h2>
          <p style={{ color: 'var(--text-secondary)', margin: '8px 0 0', fontSize: '14px' }}>أدخل بيانات الحساب للمتابعة</p>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
          <label style={{ fontSize: '14px', color: 'var(--text-secondary)' }}>البريد الإلكتروني</label>
          <input 
            type="email" 
            value={email} 
            onChange={(e) => setEmail(e.target.value)} 
            required
            style={{
              background: 'var(--bg-panel)',
              border: '1px solid var(--border-subtle)',
              padding: '12px',
              borderRadius: 'var(--radius-sm)',
              color: 'var(--text-primary)',
              width: '100%'
            }}
          />
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
          <label style={{ fontSize: '14px', color: 'var(--text-secondary)' }}>كلمة المرور</label>
          <input 
            type="password" 
            value={password} 
            onChange={(e) => setPassword(e.target.value)} 
            required
            style={{
              background: 'var(--bg-panel)',
              border: '1px solid var(--border-subtle)',
              padding: '12px',
              borderRadius: 'var(--radius-sm)',
              color: 'var(--text-primary)',
              width: '100%'
            }}
          />
        </div>

        {errorMsg && (
          <div style={{ color: 'var(--status-red)', fontSize: '14px', textAlign: 'center' }}>
            {errorMsg}
          </div>
        )}

        <button 
          disabled={busy}
          style={{
            background: 'var(--accent-gold)',
            color: '#000',
            border: 'none',
            padding: '14px',
            borderRadius: 'var(--radius-sm)',
            fontWeight: '600',
            fontSize: '16px',
            cursor: busy ? 'not-allowed' : 'pointer',
            opacity: busy ? 0.7 : 1
          }}
        >
          {busy ? "جاري الدخول..." : "تسجيل الدخول"}
        </button>
      </form>
    </div>
  );
}
