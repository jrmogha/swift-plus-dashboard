import React, { useState, useEffect } from "react";
import { Users, UserPlus, KeyRound, Search, Shield } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function StoreOwners() {
  const { session } = useAuth();
  const [owners, setOwners] = useState([]);
  const [loading, setLoading] = useState(true);
  const [showCreate, setShowCreate] = useState(false);
  const [showReset, setShowReset] = useState(false);
  
  // Create Owner Form
  const [createForm, setCreateForm] = useState({
    email: "",
    password: "",
    confirm_password: "",
    display_name: "",
  });
  const [createMsg, setCreateMsg] = useState("");
  const [busy, setBusy] = useState(false);

  // Reset Password Form
  const [resetForm, setResetForm] = useState({
    user_id: "",
    new_password: "",
  });
  const [resetMsg, setResetMsg] = useState("");

  useEffect(() => {
    loadOwners();
  }, [session]);

  async function loadOwners() {
    if (!session) return;
    setLoading(true);
    const { data, error } = await supabase.from('profiles').select('*').eq('role', 'store_owner');
    if (!error && data) {
      setOwners(data);
    }
    setLoading(false);
  }

  async function handleCreate(e) {
    e.preventDefault();
    if (createForm.password !== createForm.confirm_password) {
      setCreateMsg("كلمات المرور غير متطابقة.");
      return;
    }

    setBusy(true);
    setCreateMsg("جاري الإنشاء...");
    
    const response = await fetch(`${import.meta.env.VITE_SUPABASE_URL}/functions/v1/create_store_owner_secure`, {
      method: "POST",
      headers: {
        apikey: import.meta.env.VITE_SUPABASE_ANON_KEY,
        authorization: `Bearer ${session.access_token}`,
        "content-type": "application/json",
      },
      body: JSON.stringify({
        email: createForm.email,
        password: createForm.password,
        display_name: createForm.display_name,
      }),
    });
    
    const result = await response.json().catch(() => null);

    if (response.ok && result?.success) {
      setCreateMsg("تم إنشاء الحساب بنجاح.");
      setCreateForm({ email: "", password: "", confirm_password: "", display_name: "" });
      setShowCreate(false);
      loadOwners();
    } else {
      const errMsg = result?.error === 'email_already_exists' ? "البريد الإلكتروني مستخدم بالفعل." : "حدث خطأ أثناء الإنشاء.";
      setCreateMsg(errMsg);
    }
    setBusy(false);
  }

  async function handleReset(e) {
    e.preventDefault();
    setBusy(true);
    setResetMsg("جاري تغيير كلمة المرور...");
    
    const response = await fetch(`${import.meta.env.VITE_SUPABASE_URL}/functions/v1/reset_store_owner_password`, {
      method: "POST",
      headers: {
        apikey: import.meta.env.VITE_SUPABASE_ANON_KEY,
        authorization: `Bearer ${session.access_token}`,
        "content-type": "application/json",
      },
      body: JSON.stringify(resetForm),
    });
    
    if (response.ok) {
      setResetMsg("تم تغيير كلمة المرور بنجاح.");
      setShowReset(false);
    } else {
      setResetMsg("حدث خطأ أثناء إعادة التعيين.");
    }
    setBusy(false);
  }

  return (
    <>
      <div className="page-header" style={{ marginBottom: '32px' }}>
        <div>
          <h1 className="page-title"><Users size={28} /> أصحاب المتاجر</h1>
          <p className="page-subtitle">إدارة حسابات أصحاب المتاجر وصلاحياتهم</p>
        </div>
        <div style={{ display: 'flex', gap: '12px' }}>
          <button className="btn-outline" onClick={() => setShowReset(!showReset)}>
            <KeyRound size={16} /> تعيين كلمة مرور
          </button>
          <button className="btn-outline" onClick={() => setShowCreate(!showCreate)} style={{ background: 'var(--accent-gold)', color: '#000', border: 'none' }}>
            <UserPlus size={16} /> مالك جديد
          </button>
        </div>
      </div>

      {showCreate && (
        <div className="list-card" style={{ padding: '24px', marginBottom: '32px', border: '1px solid var(--accent-gold)' }}>
          <h2 style={{ margin: '0 0 16px', fontSize: '18px', color: 'var(--accent-gold)' }}>إنشاء حساب مالك متجر</h2>
          <form onSubmit={handleCreate}>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
              <Field label="الاسم (Display Name)" value={createForm.display_name} onChange={(v) => setCreateForm({...createForm, display_name: v})} />
              <Field label="البريد الإلكتروني" type="email" value={createForm.email} onChange={(v) => setCreateForm({...createForm, email: v})} />
              <Field label="كلمة المرور" type="password" value={createForm.password} onChange={(v) => setCreateForm({...createForm, password: v})} />
              <Field label="تأكيد كلمة المرور" type="password" value={createForm.confirm_password} onChange={(v) => setCreateForm({...createForm, confirm_password: v})} />
            </div>
            
            <div style={{ gridColumn: 'span 2', display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '16px' }}>
              <span style={{ color: createMsg.includes('نجاح') ? 'var(--status-green)' : 'var(--status-red)', fontSize: '14px' }}>{createMsg}</span>
              <div style={{ display: 'flex', gap: '12px' }}>
                <button type="button" onClick={() => setShowCreate(false)} style={{ background: 'transparent', border: '1px solid var(--border-subtle)', color: 'var(--text-primary)', padding: '10px 20px', borderRadius: 'var(--radius-sm)', cursor: 'pointer' }}>إلغاء</button>
                <button disabled={busy} style={{ background: 'var(--accent-gold)', color: '#000', border: 'none', padding: '10px 20px', borderRadius: 'var(--radius-sm)', fontWeight: 'bold', cursor: busy ? 'not-allowed' : 'pointer' }}>
                  {busy ? "جاري الإنشاء..." : "إنشاء الحساب"}
                </button>
              </div>
            </div>
          </form>
        </div>
      )}

      {showReset && (
        <div className="list-card" style={{ padding: '24px', marginBottom: '32px', border: '1px solid var(--status-orange)' }}>
          <h2 style={{ margin: '0 0 16px', fontSize: '18px', color: 'var(--status-orange)' }}>إعادة تعيين كلمة المرور</h2>
          <form onSubmit={handleReset} style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
            <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
              <label style={{ fontSize: '13px', color: 'var(--text-secondary)' }}>اختر المالك (Owner)</label>
              <select
                value={resetForm.user_id}
                onChange={(e) => setResetForm({...resetForm, user_id: e.target.value})}
                required
                style={{
                  background: 'var(--bg-panel)',
                  border: '1px solid var(--border-subtle)',
                  padding: '10px 12px',
                  borderRadius: 'var(--radius-sm)',
                  color: 'var(--text-primary)',
                  width: '100%',
                  outline: 'none'
                }}
              >
                <option value="">-- اختر مالك المتجر --</option>
                {owners.map(owner => (
                  <option key={owner.id} value={owner.id}>
                    {owner.display_name} ({owner.email || owner.id.substring(0, 8) + '...'})
                  </option>
                ))}
              </select>
            </div>
            <Field label="كلمة المرور الجديدة" type="password" value={resetForm.new_password} onChange={(v) => setResetForm({...resetForm, new_password: v})} />
            
            <div style={{ gridColumn: 'span 2', display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '16px' }}>
              <span style={{ color: resetMsg.includes('نجاح') ? 'var(--status-green)' : 'var(--status-red)', fontSize: '14px' }}>{resetMsg}</span>
              <div style={{ display: 'flex', gap: '12px' }}>
                <button type="button" onClick={() => setShowReset(false)} style={{ background: 'transparent', border: '1px solid var(--border-subtle)', color: 'var(--text-primary)', padding: '10px 20px', borderRadius: 'var(--radius-sm)', cursor: 'pointer' }}>إلغاء</button>
                <button disabled={busy} style={{ background: 'var(--status-orange)', color: '#fff', border: 'none', padding: '10px 20px', borderRadius: 'var(--radius-sm)', fontWeight: 'bold', cursor: busy ? 'not-allowed' : 'pointer' }}>
                  {busy ? "جاري التغيير..." : "تغيير كلمة المرور"}
                </button>
              </div>
            </div>
          </form>
        </div>
      )}

      <div className="list-card">
        <div className="list-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <div className="search-container" style={{ width: '300px' }}>
            <Search className="search-icon" size={16} />
            <input type="text" className="search-input" placeholder="بحث بأصحاب المتاجر..." />
          </div>
        </div>
        
        <div style={{ overflowX: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', textAlign: 'right' }}>
            <thead>
              <tr style={{ borderBottom: '1px solid var(--border-subtle)', background: 'var(--bg-hover)' }}>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>الاسم</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>معرف المستخدم (User ID)</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>الصلاحية</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan="3" style={{ padding: '24px', textAlign: 'center' }}>جاري التحميل...</td></tr>
              ) : owners.length === 0 ? (
                <tr><td colSpan="3" style={{ padding: '24px', textAlign: 'center', color: 'var(--text-muted)' }}>لا يوجد أصحاب متاجر</td></tr>
              ) : (
                owners.map(owner => (
                  <tr key={owner.id} style={{ borderBottom: '1px solid var(--border-subtle)', transition: 'background 0.2s' }}>
                    <td style={{ padding: '16px 24px', fontWeight: 'bold' }}>{owner.display_name || "بدون اسم"}</td>
                    <td style={{ padding: '16px 24px', color: 'var(--text-secondary)', fontFamily: 'monospace', fontSize: '12px' }}>{owner.id}</td>
                    <td style={{ padding: '16px 24px' }}>
                      <span style={{ 
                        display: 'inline-flex', alignItems: 'center', gap: '6px',
                        padding: '4px 12px', borderRadius: '100px', fontSize: '12px',
                        background: 'rgba(59, 130, 246, 0.1)', color: '#3b82f6'
                      }}>
                        <Shield size={12} />
                        {owner.role}
                      </span>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </>
  );
}

function Field({ label, type = "text", value, onChange }) {
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
      <label style={{ fontSize: '13px', color: 'var(--text-secondary)' }}>{label}</label>
      <input 
        type={type} 
        value={value ?? ""} 
        onChange={(event) => onChange(event.target.value)}
        required
        style={{
          background: 'var(--bg-panel)',
          border: '1px solid var(--border-subtle)',
          padding: '10px 12px',
          borderRadius: 'var(--radius-sm)',
          color: 'var(--text-primary)',
          width: '100%',
          outline: 'none'
        }}
      />
    </div>
  );
}
