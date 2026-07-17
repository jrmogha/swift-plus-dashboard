import React, { useState, useEffect } from "react";
import { Settings as SettingsIcon, Save, Info } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Settings() {
  const { session } = useAuth();
  const [store, setStore] = useState(null);
  const [features, setFeatures] = useState(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [msg, setMsg] = useState("");
  const [errorMsg, setErrorMsg] = useState("");

  const [form, setForm] = useState({
    name: ""
  });

  useEffect(() => {
    loadData();
  }, [session]);

  async function loadData() {
    if (!session) return;
    setLoading(true);
    
    // Fetch store
    const { data: storeData } = await supabase.from('stores').select('*').limit(1).single();
    if (storeData) {
      setStore(storeData);
      setForm({ name: storeData.name });
      
      // Fetch features (read-only)
      const { data: featuresData } = await supabase.from('store_features').select('*').eq('store_id', storeData.id).single();
      if (featuresData) {
        setFeatures(featuresData);
      }
    }
    setLoading(false);
  }

  async function handleSave(e) {
    e.preventDefault();
    if (!store) return;
    
    setSaving(true);
    setMsg("");
    setErrorMsg("");

    try {
      const { error } = await supabase.from('stores').update({
        name: form.name
      }).eq('id', store.id);

      if (error) throw error;
      
      setMsg("تم حفظ الإعدادات بنجاح.");
    } catch (err) {
      setErrorMsg("فشل الحفظ: " + err.message);
    } finally {
      setSaving(false);
    }
  }

  if (loading) {
    return <div style={{ padding: '40px' }}>جاري تحميل البيانات...</div>;
  }

  if (!store) {
    return (
      <div className="list-card" style={{ padding: '40px', textAlign: 'center' }}>
        <h2>البيانات غير متوفرة حاليًا</h2>
      </div>
    );
  }

  return (
    <>
      <div className="page-header" style={{ marginBottom: '32px' }}>
        <div>
          <h1 className="page-title"><SettingsIcon size={28} /> الإعدادات</h1>
          <p className="page-subtitle">إعدادات المتجر العامة</p>
        </div>
      </div>

      <div className="stack" style={{ maxWidth: '800px' }}>
        {msg && <div style={{ padding: '12px', background: 'rgba(34,197,94,0.1)', color: '#4ade80', borderRadius: '8px', marginBottom: '24px' }}>{msg}</div>}
        {errorMsg && <div style={{ padding: '12px', background: 'rgba(239,68,68,0.1)', color: '#f87171', borderRadius: '8px', marginBottom: '24px' }}>{errorMsg}</div>}

        {/* Edit Store Info */}
        <div className="list-card" style={{ padding: '24px' }}>
          <h2 style={{ marginBottom: '24px' }}>المعلومات الأساسية</h2>
          <form onSubmit={handleSave} className="stack">
            <div>
              <label>اسم المتجر</label>
              <input 
                type="text" 
                className="form-input" 
                value={form.name} 
                onChange={(e) => setForm({...form, name: e.target.value})} 
                placeholder="اسم المتجر..." 
                style={{ marginTop: '8px' }} 
                required 
              />
            </div>
            
            <div>
              <label>كود المتجر (للقراءة فقط)</label>
              <input 
                type="text" 
                className="form-input" 
                value={store.store_code} 
                disabled 
                style={{ marginTop: '8px', background: 'rgba(255,255,255,0.05)', color: 'var(--text-secondary)' }} 
              />
            </div>

            <button type="submit" disabled={saving} className="btn btn-primary" style={{ alignSelf: 'flex-start', marginTop: '16px' }}>
              {saving ? "جاري الحفظ..." : <><Save size={18} /> حفظ التغييرات</>}
            </button>
          </form>
        </div>

        {/* Read-only Features */}
        {features && (
          <div className="list-card" style={{ padding: '24px' }}>
            <h2 style={{ marginBottom: '24px', display: 'flex', alignItems: 'center', gap: '8px' }}>
              ميزات المتجر <Info size={18} color="var(--text-secondary)" />
            </h2>
            <div style={{ color: 'var(--text-secondary)', marginBottom: '24px', fontSize: '14px' }}>
              هذه الميزات يتحكم بها المشرف العام لتطبيقك.
            </div>
            
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
              <FeatureItem label="البث المباشر (Live)" enabled={features.live_enabled} />
              <FeatureItem label="الأفلام (Movies)" enabled={features.movies_enabled} />
              <FeatureItem label="المسلسلات (Series)" enabled={features.series_enabled} />
              <FeatureItem label="المفضلة" enabled={features.favorites_enabled} />
              <FeatureItem label="متابعة المشاهدة" enabled={features.continue_watching_enabled} />
              <FeatureItem label="الرقابة الأبوية" enabled={features.parental_controls_enabled} />
              <FeatureItem label="AirPlay" enabled={features.airplay_enabled} />
              <FeatureItem label="صورة في صورة (PiP)" enabled={features.picture_in_picture_enabled} />
            </div>
          </div>
        )}

      </div>
    </>
  );
}

function FeatureItem({ label, enabled }) {
  return (
    <div style={{ display: 'flex', justifyContent: 'space-between', padding: '12px 16px', background: 'var(--bg-color)', borderRadius: '8px', border: '1px solid var(--border-color)' }}>
      <span>{label}</span>
      <span style={{ color: enabled ? '#4ade80' : 'var(--text-secondary)' }}>
        {enabled ? 'مفعل' : 'غير مفعل'}
      </span>
    </div>
  );
}
