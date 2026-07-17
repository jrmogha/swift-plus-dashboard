import React, { useState, useEffect } from "react";
import { Palette, UploadCloud, Save, CheckCircle, Image as ImageIcon } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";
import { extractColorsFromImage } from "../../utils/colorExtractor";

export default function Branding() {
  const { session } = useAuth();
  const [store, setStore] = useState(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [msg, setMsg] = useState("");
  const [errorMsg, setErrorMsg] = useState("");
  
  const [suggestedPalette, setSuggestedPalette] = useState(null);
  const [isAnalyzingColors, setIsAnalyzingColors] = useState(false);

  const [form, setForm] = useState({
    primary_color: "#F0BE47",
    secondary_color: "#9E7A28",
    background_color: "#070708",
    support_url: "",
    support_whatsapp: "",
    support_message: ""
  });

  // Local previews for images
  const [images, setImages] = useState({
    logo_url: "",
    splash_url: "",
    hero_banner_url: ""
  });
  
  const [uploading, setUploading] = useState({
    logo_url: false,
    splash_url: false,
    hero_banner_url: false
  });

  useEffect(() => {
    loadStore();
  }, [session]);

  async function loadStore() {
    if (!session) return;
    setLoading(true);
    const { data, error } = await supabase.from('stores').select('*').limit(1).single();
    if (data) {
      setStore(data);
      setForm({
        primary_color: data.primary_color || "#F0BE47",
        secondary_color: data.secondary_color || "#9E7A28",
        background_color: data.background_color || "#070708",
        support_url: data.support_url || "",
        support_whatsapp: data.support_whatsapp || "",
        support_message: data.support_message || ""
      });
      setImages({
        logo_url: data.logo_url || "",
        splash_url: data.splash_url || "",
        hero_banner_url: data.hero_banner_url || ""
      });
    }
    setLoading(false);
  }

  async function handleFileUpload(e, fieldName) {
    const file = e.target.files?.[0];
    if (!file || !store) return;
    
    if (file.size > 5 * 1024 * 1024) {
      setErrorMsg("حجم الصورة يجب أن لا يتجاوز 5 ميغابايت");
      return;
    }

    setUploading(prev => ({ ...prev, [fieldName]: true }));
    setErrorMsg("");
    setMsg("");
    
    try {
      const ext = file.name.split('.').pop();
      const path = `${store.id}/${fieldName}_${Date.now()}.${ext}`;
      
      const { data, error } = await supabase.storage
        .from('store-assets')
        .upload(path, file, { upsert: true });
        
      if (error) throw error;
      
      const { data: publicData } = supabase.storage.from('store-assets').getPublicUrl(path);
      const url = publicData.publicUrl;
      
      setImages(prev => ({ ...prev, [fieldName]: url }));

      if (fieldName === 'logo_url') {
        setIsAnalyzingColors(true);
        setSuggestedPalette(null);
        const blobUrl = URL.createObjectURL(file);
        extractColorsFromImage(blobUrl)
          .then(palette => {
            setSuggestedPalette(palette);
          })
          .catch(err => {
            console.error("Color extraction failed:", err);
          })
          .finally(() => {
            setIsAnalyzingColors(false);
            URL.revokeObjectURL(blobUrl);
          });
      }

      // Immediately save URL to DB
      const { error: updateError } = await supabase.from('stores').update({
        [fieldName]: url
      }).eq('id', store.id);

      if (updateError) throw updateError;
      
      setMsg("تم رفع وحفظ الصورة بنجاح.");
    } catch (err) {
      setErrorMsg("خطأ أثناء رفع الصورة: " + err.message);
    } finally {
      setUploading(prev => ({ ...prev, [fieldName]: false }));
    }
  }

  async function handleSave(e) {
    e.preventDefault();
    if (!store) return;
    
    if (form.support_url && !form.support_url.startsWith('https://')) {
      setErrorMsg('رابط الدعم يجب أن يبدأ بـ https://');
      return;
    }
    
    setSaving(true);
    setMsg("");
    setErrorMsg("");

    try {
      const { error } = await supabase.from('stores').update({
        primary_color: form.primary_color,
        secondary_color: form.secondary_color,
        background_color: form.background_color,
        support_url: form.support_url || null,
        support_whatsapp: form.support_whatsapp || null,
        support_message: form.support_message || 'Contact store support.'
      }).eq('id', store.id);

      if (error) throw error;
      
      setMsg("تم حفظ الهوية البصرية والدعم بنجاح.");
      loadStore(); // reload fresh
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
          <h1 className="page-title"><Palette size={28} /> الهوية البصرية</h1>
          <p className="page-subtitle">إدارة ألوان وشعارات متجرك ({store.name})</p>
        </div>
      </div>

      <div style={{ maxWidth: '800px' }}>
        {msg && <div style={{ padding: '12px', background: 'rgba(34,197,94,0.1)', color: '#4ade80', borderRadius: '8px', marginBottom: '24px' }}>{msg}</div>}
        {errorMsg && <div style={{ padding: '12px', background: 'rgba(239,68,68,0.1)', color: '#f87171', borderRadius: '8px', marginBottom: '24px' }}>{errorMsg}</div>}

        {isAnalyzingColors && (
          <div style={{ padding: '16px', background: 'var(--surface-color)', borderRadius: '8px', marginBottom: '24px', display: 'flex', alignItems: 'center', gap: '12px' }}>
            <div className="spinner" style={{ width: '20px', height: '20px', border: '2px solid var(--primary-color)', borderTopColor: 'transparent', borderRadius: '50%', animation: 'spin 1s linear infinite' }} />
            <span>جاري تحليل ألوان الشعار...</span>
          </div>
        )}

        {suggestedPalette && !isAnalyzingColors && (
          <div className="list-card" style={{ padding: '24px', marginBottom: '24px', border: '1px solid var(--primary-color)' }}>
            <h2 style={{ marginBottom: '16px', display: 'flex', alignItems: 'center', gap: '8px' }}>
              <Palette size={20} color="var(--primary-color)" /> الألوان المقترحة من الشعار
            </h2>
            
            {suggestedPalette.confidence === 'low' && (
              <p style={{ color: 'var(--text-secondary)', marginBottom: '16px', fontSize: '14px' }}>
                تعذر استخراج ألوان واضحة من الشعار. يمكنك اختيار الألوان يدويًا.
              </p>
            )}

            <div style={{ display: 'flex', gap: '24px', flexWrap: 'wrap' }}>
              {/* Swatches */}
              <div style={{ display: 'flex', gap: '16px', flex: 1, minWidth: '250px' }}>
                <div style={{ flex: 1 }}>
                  <div style={{ height: '40px', background: suggestedPalette.primary, borderRadius: '6px', border: '1px solid rgba(255,255,255,0.1)' }} />
                  <div style={{ marginTop: '8px', fontSize: '13px', color: 'var(--text-secondary)' }}>أساسي<br/>{suggestedPalette.primary}</div>
                </div>
                <div style={{ flex: 1 }}>
                  <div style={{ height: '40px', background: suggestedPalette.secondary, borderRadius: '6px', border: '1px solid rgba(255,255,255,0.1)' }} />
                  <div style={{ marginTop: '8px', fontSize: '13px', color: 'var(--text-secondary)' }}>ثانوي<br/>{suggestedPalette.secondary}</div>
                </div>
                <div style={{ flex: 1 }}>
                  <div style={{ height: '40px', background: suggestedPalette.background, borderRadius: '6px', border: '1px solid rgba(255,255,255,0.1)' }} />
                  <div style={{ marginTop: '8px', fontSize: '13px', color: 'var(--text-secondary)' }}>خلفية<br/>{suggestedPalette.background}</div>
                </div>
              </div>

              {/* Preview mock */}
              <div style={{ flex: 1, minWidth: '250px', background: suggestedPalette.background, padding: '16px', borderRadius: '8px', border: '1px solid rgba(255,255,255,0.1)' }}>
                <h3 style={{ color: suggestedPalette.foreground, margin: '0 0 12px', fontSize: '16px' }}>معاينة الألوان</h3>
                <button style={{ background: suggestedPalette.primary, color: '#fff', border: 'none', padding: '8px 16px', borderRadius: '6px', fontWeight: 'bold', fontSize: '14px' }}>زر تجريبي</button>
                <div style={{ marginTop: '12px', height: '4px', width: '40px', background: suggestedPalette.secondary, borderRadius: '2px' }} />
              </div>
            </div>

            <div style={{ marginTop: '24px', display: 'flex', justifyContent: 'flex-end' }}>
              <button 
                type="button" 
                className="btn btn-primary"
                onClick={() => {
                  setForm(prev => ({
                    ...prev,
                    primary_color: suggestedPalette.primary,
                    secondary_color: suggestedPalette.secondary,
                    background_color: suggestedPalette.background
                  }));
                  setSuggestedPalette(null); // Hide after applying
                  setMsg("تم تطبيق الألوان المقترحة، يرجى حفظ التغييرات.");
                }}
              >
                تطبيق الألوان المقترحة
              </button>
            </div>
          </div>
        )}

        <form onSubmit={handleSave} className="stack">
          {/* Colors */}
          <div className="list-card" style={{ padding: '24px' }}>
            <h2 style={{ marginBottom: '24px' }}>الألوان الأساسية</h2>
            <div className="stats-grid" style={{ gridTemplateColumns: 'repeat(3, 1fr)' }}>
              <div>
                <label>اللون الأساسي (Primary)</label>
                <div style={{ display: 'flex', gap: '8px', marginTop: '8px' }}>
                  <input type="color" value={form.primary_color} onChange={(e) => setForm({...form, primary_color: e.target.value})} style={{ height: '40px', width: '40px', padding: '0', border: 'none' }} />
                  <input type="text" className="form-input" value={form.primary_color} onChange={(e) => setForm({...form, primary_color: e.target.value})} placeholder="#000000" />
                </div>
              </div>
              <div>
                <label>اللون الثانوي (Secondary)</label>
                <div style={{ display: 'flex', gap: '8px', marginTop: '8px' }}>
                  <input type="color" value={form.secondary_color} onChange={(e) => setForm({...form, secondary_color: e.target.value})} style={{ height: '40px', width: '40px', padding: '0', border: 'none' }} />
                  <input type="text" className="form-input" value={form.secondary_color} onChange={(e) => setForm({...form, secondary_color: e.target.value})} placeholder="#000000" />
                </div>
              </div>
              <div>
                <label>لون الخلفية (Background)</label>
                <div style={{ display: 'flex', gap: '8px', marginTop: '8px' }}>
                  <input type="color" value={form.background_color} onChange={(e) => setForm({...form, background_color: e.target.value})} style={{ height: '40px', width: '40px', padding: '0', border: 'none' }} />
                  <input type="text" className="form-input" value={form.background_color} onChange={(e) => setForm({...form, background_color: e.target.value})} placeholder="#000000" />
                </div>
              </div>
            </div>
          </div>

          {/* Images */}
          <div className="list-card" style={{ padding: '24px' }}>
            <h2 style={{ marginBottom: '24px' }}>الشعارات والصور</h2>
            <div className="stack">
              <ImageUploadField label="شعار التطبيق (Logo)" field="logo_url" url={images.logo_url} uploading={uploading.logo_url} onUpload={handleFileUpload} />
              <ImageUploadField label="شاشة البداية (Splash)" field="splash_url" url={images.splash_url} uploading={uploading.splash_url} onUpload={handleFileUpload} />
              <ImageUploadField label="البانر الرئيسي (Hero Banner)" field="hero_banner_url" url={images.hero_banner_url} uploading={uploading.hero_banner_url} onUpload={handleFileUpload} />
            </div>
          </div>

          {/* Support */}
          <div className="list-card" style={{ padding: '24px' }}>
            <h2 style={{ marginBottom: '24px' }}>معلومات الدعم الفني</h2>
            <div className="stack">
              <div>
                <label>رابط الدعم (Support URL)</label>
                <input type="url" className="form-input" value={form.support_url} onChange={(e) => setForm({...form, support_url: e.target.value})} placeholder="https://..." style={{ marginTop: '8px' }} />
              </div>
              <div>
                <label>رقم واتساب (WhatsApp)</label>
                <input type="text" className="form-input" value={form.support_whatsapp} onChange={(e) => setForm({...form, support_whatsapp: e.target.value})} placeholder="+1234567890" style={{ marginTop: '8px' }} />
              </div>
              <div>
                <label>رسالة الدعم</label>
                <textarea className="form-input" value={form.support_message} onChange={(e) => setForm({...form, support_message: e.target.value})} placeholder="تواصل معنا للمساعدة..." style={{ marginTop: '8px', minHeight: '80px' }} />
              </div>
            </div>
          </div>

          <button type="submit" disabled={saving} className="btn btn-primary" style={{ alignSelf: 'flex-start', padding: '12px 24px' }}>
            {saving ? "جاري الحفظ..." : <><Save size={18} /> حفظ التغييرات</>}
          </button>
        </form>
      </div>
    </>
  );
}

function ImageUploadField({ label, field, url, uploading, onUpload }) {
  return (
    <div style={{ display: 'flex', alignItems: 'flex-start', gap: '24px', padding: '16px', background: 'var(--surface-color)', borderRadius: '8px' }}>
      <div style={{ width: '120px', height: '120px', borderRadius: '8px', background: 'var(--bg-color)', display: 'flex', alignItems: 'center', justifyContent: 'center', overflow: 'hidden', flexShrink: 0, border: '1px solid var(--border-color)' }}>
        {url ? (
          <img src={url} alt={label} style={{ width: '100%', height: '100%', objectFit: 'contain' }} />
        ) : (
          <ImageIcon size={32} color="var(--text-secondary)" />
        )}
      </div>
      <div style={{ flex: 1 }}>
        <h3 style={{ margin: '0 0 8px', fontSize: '16px' }}>{label}</h3>
        <p style={{ margin: '0 0 16px', color: 'var(--text-secondary)', fontSize: '13px' }}>يفضل استخدام صور شفافة (PNG). الحد الأقصى 5 ميغابايت.</p>
        
        <div style={{ display: 'flex', gap: '12px', alignItems: 'center' }}>
          <label className="btn" style={{ cursor: uploading ? 'wait' : 'pointer', background: 'var(--border-color)' }}>
            <UploadCloud size={16} />
            {uploading ? "جاري الرفع..." : "اختر صورة"}
            <input 
              type="file" 
              accept="image/*" 
              onChange={(e) => onUpload(e, field)} 
              disabled={uploading}
              style={{ display: 'none' }} 
            />
          </label>
        </div>
      </div>
    </div>
  );
}
