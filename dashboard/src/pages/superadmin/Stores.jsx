import React, { useEffect, useState } from "react";
import { Store, Plus, Search, Filter } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Stores() {
  const { session } = useAuth();
  const [stores, setStores] = useState([]);
  const [loading, setLoading] = useState(true);
  const [showCreate, setShowCreate] = useState(false);
  const [search, setSearch] = useState("");

  // Create Form State
  const [form, setForm] = useState({
    store_name: "Swift+ Test Store",
    store_code: "SWIFTTEST",
    expires_at: nextMonth(),
    owner_name: "",
    owner_email: "",
    owner_password: "",
    owner_confirm_password: "",
  });
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState("");
  const [successData, setSuccessData] = useState(null);

  useEffect(() => {
    loadStores();
  }, [session]);

  async function loadStores() {
    if (!session) return;
    setLoading(true);
    // Since Super Admin should have access, try querying directly:
    const { data, error } = await supabase.from('stores').select('*').order('created_at', { ascending: false });
    if (!error && data) {
      setStores(data);
    }
    setLoading(false);
  }

  async function handleCreate(e) {
    e.preventDefault();
    if (form.owner_password !== form.owner_confirm_password) {
      setMsg("كلمات المرور غير متطابقة.");
      return;
    }

    setBusy(true);
    setMsg("جاري الإنشاء...");
    setSuccessData(null);
    
    try {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 35000); // 35 second timeout

      const response = await fetch(`${import.meta.env.VITE_SUPABASE_URL}/functions/v1/create_store_with_owner`, {
        method: "POST",
        headers: {
          apikey: import.meta.env.VITE_SUPABASE_ANON_KEY,
          authorization: `Bearer ${session.access_token}`,
          "content-type": "application/json",
        },
        body: JSON.stringify(clean(form)),
        signal: controller.signal
      });
      
      clearTimeout(timeout);

      const result = await response.json().catch(() => null);

      if (response.ok && result?.success) {
        setMsg("تم إنشاء المتجر وحساب المالك بنجاح.");
        setSuccessData(result);
        setForm(prev => ({...prev, owner_password: "", owner_confirm_password: ""}));
        loadStores();
      } else {
        const errMsg = result?.error === 'email_already_exists' ? "البريد الإلكتروني مستخدم بالفعل." :
                       result?.error === 'store_code_already_exists' ? "كود المتجر مستخدم بالفعل." :
                       result?.error || "حدث خطأ أثناء الإنشاء.";
        setMsg(`خطأ: ${errMsg}`);
      }
    } catch (err) {
      if (err.name === 'AbortError') {
        setMsg("خطأ: استغرق الطلب وقتاً طويلاً (Timeout). يرجى المحاولة مرة أخرى.");
      } else {
        setMsg("خطأ: تعذر الاتصال بالخادم. يرجى المحاولة مرة أخرى.");
      }
      console.error("Create store failed:", err);
    } finally {
      setBusy(false);
    }
  }

  const filteredStores = stores.filter(s => s.name?.toLowerCase().includes(search.toLowerCase()) || s.store_code?.toLowerCase().includes(search.toLowerCase()));

  return (
    <>
      <div className="page-header" style={{ marginBottom: '32px' }}>
        <div>
          <h1 className="page-title"><Store size={28} /> إدارة المتاجر</h1>
          <p className="page-subtitle">عرض المتاجر وإنشاء متاجر جديدة</p>
        </div>
        <button className="btn-outline" onClick={() => setShowCreate(!showCreate)} style={{ background: 'var(--accent-gold)', color: '#000', border: 'none' }}>
          <Plus size={16} />
          متجر جديد
        </button>
      </div>

      {showCreate && (
        <div className="list-card" style={{ padding: '24px', marginBottom: '32px', border: '1px solid var(--accent-gold)' }}>
          <h2 style={{ margin: '0 0 16px', fontSize: '18px', color: 'var(--accent-gold)' }}>إنشاء متجر جديد مع حساب المالك</h2>
          
          {successData && (
            <div style={{ marginBottom: '24px', padding: '16px', background: 'rgba(34, 197, 94, 0.1)', border: '1px solid var(--status-green)', borderRadius: 'var(--radius-sm)' }}>
              <h3 style={{ color: 'var(--status-green)', margin: '0 0 12px', fontSize: '16px' }}>تفاصيل الإنشاء</h3>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px', fontSize: '14px' }}>
                <div><span style={{ color: 'var(--text-muted)' }}>اسم المتجر:</span> {form.store_name}</div>
                <div><span style={{ color: 'var(--text-muted)' }}>الكود:</span> {successData.store_code}</div>
                <div><span style={{ color: 'var(--text-muted)' }}>اسم المالك:</span> {form.owner_name}</div>
                <div><span style={{ color: 'var(--text-muted)' }}>بريد المالك:</span> {form.owner_email}</div>
                <div style={{ gridColumn: 'span 2', marginTop: '8px' }}>
                  <details style={{ cursor: 'pointer' }}>
                    <summary style={{ color: 'var(--text-muted)' }}>التفاصيل التقنية (UUIDs)</summary>
                    <div style={{ marginTop: '8px', fontFamily: 'monospace', fontSize: '12px' }}>
                      <div>Store ID: {successData.store_id}</div>
                      <div>Owner User ID: {successData.user_id}</div>
                    </div>
                  </details>
                </div>
              </div>
            </div>
          )}

          <form onSubmit={handleCreate}>
            <h3 style={{ margin: '0 0 16px', fontSize: '16px', color: 'var(--text-primary)' }}>1. معلومات المتجر</h3>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px', marginBottom: '24px' }}>
              <Field label="اسم المتجر (Name)" value={form.store_name} onChange={(v) => setForm({...form, store_name: v})} />
              <Field label="كود المتجر (Store Code)" value={form.store_code} onChange={(v) => setForm({...form, store_code: v})} />
              <div style={{ gridColumn: 'span 2' }}>
                <Field label="تاريخ الانتهاء" type="datetime-local" value={form.expires_at} onChange={(v) => setForm({...form, expires_at: v})} />
              </div>
            </div>

            <h3 style={{ margin: '0 0 16px', fontSize: '16px', color: 'var(--text-primary)' }}>2. معلومات حساب المالك</h3>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
              <Field label="الاسم (Display Name)" value={form.owner_name} onChange={(v) => setForm({...form, owner_name: v})} />
              <Field label="البريد الإلكتروني (Email)" type="email" value={form.owner_email} onChange={(v) => setForm({...form, owner_email: v})} />
              <Field label="كلمة المرور" type="password" value={form.owner_password} onChange={(v) => setForm({...form, owner_password: v})} />
              <Field label="تأكيد كلمة المرور" type="password" value={form.owner_confirm_password} onChange={(v) => setForm({...form, owner_confirm_password: v})} />
            </div>
            
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '32px' }}>
              <span style={{ color: msg.includes('نجاح') ? 'var(--status-green)' : 'var(--status-red)', fontSize: '14px' }}>{msg}</span>
              <div style={{ display: 'flex', gap: '12px' }}>
                <button type="button" onClick={() => { setShowCreate(false); setSuccessData(null); setMsg(""); }} style={{ background: 'transparent', border: '1px solid var(--border-subtle)', color: 'var(--text-primary)', padding: '10px 20px', borderRadius: 'var(--radius-sm)', cursor: 'pointer' }}>إغلاق</button>
                <button disabled={busy} style={{ background: 'var(--accent-gold)', color: '#000', border: 'none', padding: '10px 20px', borderRadius: 'var(--radius-sm)', fontWeight: 'bold', cursor: busy ? 'not-allowed' : 'pointer' }}>
                  {busy ? "جاري الإنشاء..." : "إنشاء المتجر والمالك"}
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
            <input type="text" className="search-input" placeholder="بحث بالاسم أو الكود..." value={search} onChange={(e) => setSearch(e.target.value)} />
          </div>
          <button className="icon-btn" style={{ border: '1px solid var(--border-subtle)', borderRadius: 'var(--radius-sm)' }}><Filter size={16} /></button>
        </div>
        
        <div style={{ overflowX: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', textAlign: 'right' }}>
            <thead>
              <tr style={{ borderBottom: '1px solid var(--border-subtle)', background: 'var(--bg-hover)' }}>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>اسم المتجر</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>الكود</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>الحالة</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>تاريخ الانتهاء</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>المالك (Owner ID)</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan="5" style={{ padding: '24px', textAlign: 'center' }}>جاري التحميل...</td></tr>
              ) : filteredStores.length === 0 ? (
                <tr><td colSpan="5" style={{ padding: '24px', textAlign: 'center', color: 'var(--text-muted)' }}>لا توجد متاجر</td></tr>
              ) : (
                filteredStores.map(store => (
                  <tr key={store.id} style={{ borderBottom: '1px solid var(--border-subtle)', transition: 'background 0.2s' }}>
                    <td style={{ padding: '16px 24px', fontWeight: 'bold' }}>{store.name}</td>
                    <td style={{ padding: '16px 24px', color: 'var(--text-secondary)' }}>{store.store_code}</td>
                    <td style={{ padding: '16px 24px' }}>
                      <span style={{ 
                        padding: '4px 12px', 
                        borderRadius: '100px', 
                        fontSize: '12px',
                        background: store.status === 'active' ? 'rgba(34, 197, 94, 0.1)' : 'rgba(239, 68, 68, 0.1)',
                        color: store.status === 'active' ? 'var(--status-green)' : 'var(--status-red)'
                      }}>
                        {store.status === 'active' ? 'نشط' : store.status}
                      </span>
                    </td>
                    <td style={{ padding: '16px 24px', color: 'var(--text-secondary)' }}>
                      {store.expires_at ? new Date(store.expires_at).toLocaleDateString() : '—'}
                    </td>
                    <td style={{ padding: '16px 24px', fontSize: '12px', color: 'var(--text-muted)' }}>
                      {store.owner_user_id || '—'}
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
        required={type !== "password" || value !== null}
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

function clean(value) {
  return Object.fromEntries(Object.entries(value).filter(([, item]) => item !== "" && item !== null && item !== undefined));
}

function nextMonth() {
  const date = new Date();
  date.setMonth(date.getMonth() + 1);
  return date.toISOString().slice(0, 16);
}
