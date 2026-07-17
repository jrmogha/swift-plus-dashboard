import React, { useState, useEffect } from "react";
import { Server, Edit, CheckCircle, XCircle, Plus, Trash2, ArrowUp, ArrowDown, Activity } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Hosts() {
  const { session } = useAuth();
  const [stores, setStores] = useState([]);
  const [loading, setLoading] = useState(true);

  // Edit State
  const [editingHost, setEditingHost] = useState(null); // { store_id, dns_id, ... }
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState("");

  useEffect(() => {
    loadAssignedStores();
  }, [session]);

  async function loadAssignedStores() {
    if (!session) return;
    setLoading(true);
    const { data, error } = await supabase.rpc("list_store_service_hosts", { input_store_id: null });
    if (!error && data) {
      setStores(data);
    }
    setLoading(false);
  }

  async function handleSaveHost() {
    if (!editingHost || !editingHost.host_url) return;
    
    // Validate HTTP/HTTPS (Step 8)
    const normalizedUrl = editingHost.host_url.trim().replace(/\/+$/, '');
    if (!/^https?:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?(\/[^?#@\s]*)?$/.test(normalizedUrl)) {
      setMsg("خطأ: رابط الخادم غير صالح. يجب أن يبدأ بـ http:// أو https:// ولا يحتوي على مسافات.");
      return;
    }
    
    // Priority (Step 9)
    let safePriority = parseInt(editingHost.priority);
    if (isNaN(safePriority) || safePriority < 1) safePriority = 100;

    setBusy(true);
    setMsg("جاري الحفظ...");
    
    try {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 15000); // 15 seconds timeout
      
      const { data, error } = await supabase.rpc("upsert_store_service_host", {
        input_store_id: editingHost.store_id,
        input_dns_id: editingHost.dns_id,
        input_internal_name: editingHost.internal_name,
        input_base_url: normalizedUrl,
        input_is_active: editingHost.is_active,
        input_priority: safePriority
      }).abortSignal(controller.signal);
      
      clearTimeout(timeout);

      if (error) {
        throw error;
      }

      setMsg("تم الحفظ بنجاح.");
      setEditingHost(null);
      loadAssignedStores();
    } catch (err) {
      if (err.name === 'AbortError') {
        setMsg("خطأ: استغرق الطلب وقتاً طويلاً (Timeout).");
      } else {
        const errorMsg = err.message || "";
        if (errorMsg.includes("duplicate") || errorMsg.includes("unique")) {
           setMsg("خطأ: هذا الرابط مضاف مسبقاً في هذا المتجر.");
        } else if (errorMsg.includes("invalid_service_host")) {
           setMsg("خطأ: الرابط غير صالح أو غير مسموح به.");
        } else if (errorMsg.includes("forbidden")) {
           setMsg("خطأ: تعذر تحديد المتجر المرتبط بهذا الحساب، أو ليس لديك صلاحية.");
        } else {
           setMsg(`فشل الحفظ: ${errorMsg}`);
        }
      }
    } finally {
      setBusy(false);
    }
  }

  async function handleDeleteHost(storeId, dnsId) {
    if (!confirm("هل أنت متأكد من حذف هذا الخادم؟")) return;
    setBusy(true);
    const { error } = await supabase.rpc("delete_store_dns", { input_store_id: storeId, input_dns_id: dnsId });
    if (!error) {
      loadAssignedStores();
    } else {
      alert("فشل الحذف");
    }
    setBusy(false);
  }

  async function handleTestHost(dnsId) {
    setBusy(true);
    const response = await fetch(`${import.meta.env.VITE_SUPABASE_URL}/functions/v1/test_store_dns`, {
      method: "POST",
      headers: {
        apikey: import.meta.env.VITE_SUPABASE_ANON_KEY,
        authorization: `Bearer ${session.access_token}`,
        "content-type": "application/json",
      },
      body: JSON.stringify({ dns_id: dnsId }),
    });
    if (response.ok) {
      loadAssignedStores();
    } else {
      alert("فشل الاختبار.");
    }
    setBusy(false);
  }

  if (loading) {
    return <div style={{ padding: '40px' }}>جاري تحميل البيانات...</div>;
  }

  return (
    <>
      <div className="page-header" style={{ marginBottom: '32px' }}>
        <div>
          <h1 className="page-title"><Server size={28} /> خوادم الخدمة</h1>
          <p className="page-subtitle">إدارة وتحديث روابط الـ API والخوادم المتعددة الخاصة بمتاجرك</p>
        </div>
      </div>

      <div className="stack">
        {stores.length === 0 ? (
          <div className="list-card" style={{ padding: '40px', textAlign: 'center', color: 'var(--text-secondary)' }}>
            لا يوجد متاجر مخصصة لإدارة خوادمها.
          </div>
        ) : (
          stores.map(store => (
            <div key={store.store_id} className="list-card" style={{ padding: '24px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '24px' }}>
                <div>
                  <h2 style={{ margin: '0 0 4px', color: 'var(--accent-gold)' }}>{store.store_name}</h2>
                  <p style={{ margin: '0', color: 'var(--text-secondary)', fontSize: '14px' }}>كود المتجر: {store.store_code}</p>
                </div>
                <button 
                  onClick={() => {
                    setEditingHost({
                      store_id: store.store_id,
                      dns_id: null,
                      internal_name: `Host ${store.service_hosts?.length + 1 || 1}`,
                      host_url: "",
                      is_active: true,
                      priority: (store.service_hosts?.length || 0) * 10 + 100
                    });
                    setMsg("");
                  }}
                  style={{
                    background: 'var(--accent-gold)',
                    border: 'none',
                    color: '#000',
                    padding: '8px 16px',
                    borderRadius: 'var(--radius-sm)',
                    display: 'flex',
                    alignItems: 'center',
                    gap: '8px',
                    cursor: 'pointer',
                    fontWeight: 'bold'
                  }}
                >
                  <Plus size={16} /> إضافة خادم جديد
                </button>
              </div>

              {/* Host List */}
              {store.service_hosts?.length > 0 ? (
                <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
                  {store.service_hosts.map((host, index) => {
                    const isEditing = editingHost?.dns_id === host.dns_id && editingHost?.store_id === store.store_id;

                    if (isEditing) {
                      return (
                        <div key={host.dns_id} style={{ background: 'var(--bg-panel)', padding: '20px', borderRadius: 'var(--radius-sm)', border: '1px solid var(--accent-gold)' }}>
                          <HostEditForm host={editingHost} setHost={setEditingHost} onSave={handleSaveHost} onCancel={() => setEditingHost(null)} busy={busy} msg={msg} />
                        </div>
                      );
                    }

                    return (
                      <div key={host.dns_id} style={{ background: 'var(--bg-panel)', padding: '16px', borderRadius: 'var(--radius-sm)', border: '1px solid var(--border-subtle)', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                        <div>
                          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '8px' }}>
                            <strong style={{ color: 'var(--text-primary)' }}>{host.internal_name}</strong>
                            {host.is_active ? 
                              <span style={{ fontSize: '12px', background: 'rgba(74,222,128,0.1)', color: 'var(--status-green)', padding: '2px 6px', borderRadius: '4px' }}>نشط</span> : 
                              <span style={{ fontSize: '12px', background: 'rgba(248,113,113,0.1)', color: 'var(--status-red)', padding: '2px 6px', borderRadius: '4px' }}>معطل</span>
                            }
                            {host.health_status === 'online' && <span style={{ fontSize: '12px', color: 'var(--status-green)', display: 'flex', alignItems: 'center', gap: '4px' }}><CheckCircle size={12}/> متصل</span>}
                            {host.health_status === 'offline' && <span style={{ fontSize: '12px', color: 'var(--status-red)', display: 'flex', alignItems: 'center', gap: '4px' }}><XCircle size={12}/> غير متصل</span>}
                          </div>
                          <div style={{ fontFamily: 'monospace', color: 'var(--text-secondary)', fontSize: '13px' }} dir="ltr">{host.host_url || '—'}</div>
                        </div>
                        <div style={{ display: 'flex', gap: '8px' }}>
                          <button onClick={() => handleTestHost(host.dns_id)} disabled={busy} title="فحص الاتصال" style={{ background: 'transparent', border: '1px solid var(--border-subtle)', color: 'var(--text-primary)', padding: '6px', borderRadius: 'var(--radius-sm)', cursor: 'pointer' }}>
                            <Activity size={16} />
                          </button>
                          <button onClick={() => { setEditingHost({ ...host, store_id: store.store_id }); setMsg(""); }} disabled={busy} title="تعديل" style={{ background: 'transparent', border: '1px solid var(--border-subtle)', color: 'var(--text-primary)', padding: '6px', borderRadius: 'var(--radius-sm)', cursor: 'pointer' }}>
                            <Edit size={16} />
                          </button>
                          <button onClick={() => handleDeleteHost(store.store_id, host.dns_id)} disabled={busy} title="حذف" style={{ background: 'transparent', border: '1px solid var(--status-red)', color: 'var(--status-red)', padding: '6px', borderRadius: 'var(--radius-sm)', cursor: 'pointer' }}>
                            <Trash2 size={16} />
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              ) : (
                <div style={{ color: 'var(--text-secondary)', fontSize: '14px' }}>لا توجد خوادم مضافة. يرجى إضافة خادم لاستمرار الخدمة.</div>
              )}

              {/* Add New Host Form inline */}
              {editingHost && editingHost.dns_id === null && editingHost.store_id === store.store_id && (
                <div style={{ background: 'var(--bg-panel)', padding: '20px', borderRadius: 'var(--radius-sm)', border: '1px solid var(--accent-gold)', marginTop: '16px' }}>
                  <h3 style={{ margin: '0 0 16px', fontSize: '16px' }}>إضافة خادم جديد</h3>
                  <HostEditForm host={editingHost} setHost={setEditingHost} onSave={handleSaveHost} onCancel={() => setEditingHost(null)} busy={busy} msg={msg} />
                </div>
              )}

            </div>
          ))
        )}
      </div>
    </>
  );
}

function HostEditForm({ host, setHost, onSave, onCancel, busy, msg }) {
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
        <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
          <label style={{ fontSize: '13px', color: 'var(--text-secondary)' }}>اسم الخادم الداخلي</label>
          <input type="text" value={host.internal_name} onChange={e => setHost({...host, internal_name: e.target.value})} style={{ background: 'var(--bg-app)', border: '1px solid var(--border-subtle)', padding: '10px 12px', borderRadius: 'var(--radius-sm)', color: 'var(--text-primary)' }} />
        </div>
        <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
          <label style={{ fontSize: '13px', color: 'var(--text-secondary)' }}>رابط الخادم (Host URL)</label>
          <input type="url" value={host.host_url} onChange={e => setHost({...host, host_url: e.target.value})} placeholder="http://example.com:8080" style={{ background: 'var(--bg-app)', border: '1px solid var(--border-subtle)', padding: '10px 12px', borderRadius: 'var(--radius-sm)', color: 'var(--text-primary)', fontFamily: 'monospace' }} dir="ltr" />
        </div>
      </div>
      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
        <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
          <label style={{ fontSize: '13px', color: 'var(--text-secondary)' }}>الأولوية (الأقل أولاً)</label>
          <input type="number" value={host.priority} onChange={e => setHost({...host, priority: parseInt(e.target.value)})} style={{ background: 'var(--bg-app)', border: '1px solid var(--border-subtle)', padding: '10px 12px', borderRadius: 'var(--radius-sm)', color: 'var(--text-primary)' }} />
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', paddingTop: '28px' }}>
          <input type="checkbox" id="isActive" checked={host.is_active} onChange={e => setHost({...host, is_active: e.target.checked})} />
          <label htmlFor="isActive" style={{ color: 'var(--text-primary)', cursor: 'pointer' }}>تفعيل الخادم</label>
        </div>
      </div>
      
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '8px' }}>
        <span style={{ color: msg.includes('نجاح') ? 'var(--status-green)' : 'var(--status-red)', fontSize: '14px' }}>{msg}</span>
        <div style={{ display: 'flex', gap: '12px' }}>
          <button onClick={onCancel} style={{ background: 'transparent', border: '1px solid var(--border-subtle)', color: 'var(--text-primary)', padding: '10px 20px', borderRadius: 'var(--radius-sm)', cursor: 'pointer' }}>إلغاء</button>
          <button onClick={onSave} disabled={busy || !host.host_url} style={{ background: 'var(--accent-gold)', color: '#000', border: 'none', padding: '10px 20px', borderRadius: 'var(--radius-sm)', fontWeight: 'bold', cursor: busy || !host.host_url ? 'not-allowed' : 'pointer' }}>
            {busy ? "جاري الحفظ..." : "حفظ التغييرات"}
          </button>
        </div>
      </div>
    </div>
  );
}
