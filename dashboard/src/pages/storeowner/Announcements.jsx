import React, { useState, useEffect } from "react";
import { Megaphone, MessageSquare, Save, Eye } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Announcements() {
  const { session } = useAuth();
  const [store, setStore] = useState(null);
  const [loading, setLoading] = useState(true);
  
  // States
  const [popup, setPopup] = useState({ id: null, is_active: false, title: "", body: "", image_url: "", destination_url: "", ticker_duration_seconds: 6 });
  const [ticker, setTicker] = useState({ id: null, is_active: false, body: "", destination_url: "", ticker_duration_seconds: 6 });
  
  const [savingPopup, setSavingPopup] = useState(false);
  const [savingTicker, setSavingTicker] = useState(false);
  const [msg, setMsg] = useState({ popup: "", ticker: "" });

  useEffect(() => {
    loadData();
  }, [session]);

  async function loadData() {
    if (!session) return;
    setLoading(true);
    
    // Get assigned store
    const { data: storeData } = await supabase.from('stores').select('id, name').limit(1).single();
    if (storeData) {
      setStore(storeData);
      
      // Get announcements
      const { data: announcements } = await supabase
        .from('announcements')
        .select('*')
        .eq('store_id', storeData.id);
        
      if (announcements) {
        const p = announcements.find(a => a.type === 'popup');
        const t = announcements.find(a => a.type === 'ticker');
        
        if (p) {
          setPopup({
            id: p.id,
            is_active: p.is_active,
            title: p.title,
            body: p.body,
            image_url: p.image_url || "",
            destination_url: p.destination_url || "",
            ticker_duration_seconds: p.ticker_duration_seconds
          });
        }
        
        if (t) {
          setTicker({
            id: t.id,
            is_active: t.is_active,
            body: t.body,
            destination_url: t.destination_url || "",
            ticker_duration_seconds: t.ticker_duration_seconds
          });
        }
      }
    }
    setLoading(false);
  }

  const validateUrl = (url) => {
    if (!url) return true; // optional
    return /^https?:\/\//.test(url);
  };

  async function handleSavePopup(e) {
    e.preventDefault();
    if (!store) return;
    
    if (!validateUrl(popup.destination_url) || !validateUrl(popup.image_url)) {
      setMsg({ ...msg, popup: "خطأ: الرابط يجب أن يبدأ بـ http:// أو https://" });
      return;
    }
    
    setSavingPopup(true);
    setMsg({ ...msg, popup: "" });
    
    try {
      const payload = {
        store_id: store.id,
        type: 'popup',
        title: popup.title || "إعلان",
        body: popup.body || " ",
        image_url: popup.image_url || null,
        destination_url: popup.destination_url || null,
        is_active: popup.is_active,
        ticker_duration_seconds: Math.max(1, Math.min(10, parseInt(popup.ticker_duration_seconds) || 6))
      };
      
      if (popup.id) {
        payload.id = popup.id;
      }
      
      const { data, error } = await supabase.from('announcements').upsert(payload).select().single();
      
      if (error) throw error;
      if (data) setPopup({ ...popup, id: data.id });
      setMsg({ ...msg, popup: "تم حفظ الإعلان المنبثق بنجاح." });
    } catch (err) {
      setMsg({ ...msg, popup: "فشل الحفظ: " + err.message });
    } finally {
      setSavingPopup(false);
    }
  }

  async function handleSaveTicker(e) {
    e.preventDefault();
    if (!store) return;
    
    if (!validateUrl(ticker.destination_url)) {
      setMsg({ ...msg, ticker: "خطأ: الرابط يجب أن يبدأ بـ http:// أو https://" });
      return;
    }
    
    setSavingTicker(true);
    setMsg({ ...msg, ticker: "" });
    
    try {
      const payload = {
        store_id: store.id,
        type: 'ticker',
        title: "الشريط الإخباري", // Title is required in DB
        body: ticker.body || " ",
        destination_url: ticker.destination_url || null,
        is_active: ticker.is_active,
        ticker_duration_seconds: Math.max(1, Math.min(10, parseInt(ticker.ticker_duration_seconds) || 6))
      };
      
      if (ticker.id) {
        payload.id = ticker.id;
      }
      
      const { data, error } = await supabase.from('announcements').upsert(payload).select().single();
      
      if (error) throw error;
      if (data) setTicker({ ...ticker, id: data.id });
      setMsg({ ...msg, ticker: "تم حفظ الشريط الإخباري بنجاح." });
    } catch (err) {
      setMsg({ ...msg, ticker: "فشل الحفظ: " + err.message });
    } finally {
      setSavingTicker(false);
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
          <h1 className="page-title"><Megaphone size={28} /> الإعلانات</h1>
          <p className="page-subtitle">إدارة الرسائل المنبثقة والشريط الإخباري لمتجرك</p>
        </div>
      </div>

      <div className="stack" style={{ maxWidth: '800px' }}>
        
        {/* POPUP */}
        <div className="list-card" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px' }}>
            <h2 style={{ display: 'flex', alignItems: 'center', gap: '8px' }}><MessageSquare size={20} /> رسالة منبثقة (Popup)</h2>
            <label style={{ display: 'flex', alignItems: 'center', gap: '8px', cursor: 'pointer' }}>
              <input type="checkbox" checked={popup.is_active} onChange={(e) => setPopup({...popup, is_active: e.target.checked})} />
              <span>مفعل</span>
            </label>
          </div>
          
          {msg.popup && <div style={{ padding: '12px', background: msg.popup.includes('خطأ') || msg.popup.includes('فشل') ? 'rgba(239,68,68,0.1)' : 'rgba(34,197,94,0.1)', color: msg.popup.includes('خطأ') || msg.popup.includes('فشل') ? '#f87171' : '#4ade80', borderRadius: '8px', marginBottom: '24px' }}>{msg.popup}</div>}
          
          <form onSubmit={handleSavePopup} className="stack">
            <div>
              <label>العنوان</label>
              <input type="text" className="form-input" value={popup.title} onChange={(e) => setPopup({...popup, title: e.target.value})} placeholder="مثال: عرض خاص!" style={{ marginTop: '8px' }} required />
            </div>
            <div>
              <label>النص (Body)</label>
              <textarea className="form-input" value={popup.body} onChange={(e) => setPopup({...popup, body: e.target.value})} placeholder="محتوى الإعلان..." style={{ marginTop: '8px', minHeight: '80px' }} required />
            </div>
            <div>
              <label>رابط الصورة (اختياري)</label>
              <input type="url" className="form-input" value={popup.image_url} onChange={(e) => setPopup({...popup, image_url: e.target.value})} placeholder="https://..." style={{ marginTop: '8px' }} />
            </div>
            <div>
              <label>رابط الوجهة عند النقر (اختياري)</label>
              <input type="url" className="form-input" value={popup.destination_url} onChange={(e) => setPopup({...popup, destination_url: e.target.value})} placeholder="https://..." style={{ marginTop: '8px' }} />
            </div>
            <div>
              <label>مدة العرض (ثواني)</label>
              <input type="number" min="1" max="10" className="form-input" value={popup.ticker_duration_seconds} onChange={(e) => setPopup({...popup, ticker_duration_seconds: e.target.value})} style={{ marginTop: '8px', width: '120px' }} required />
            </div>
            
            <button type="submit" disabled={savingPopup} className="btn btn-primary" style={{ alignSelf: 'flex-start' }}>
              {savingPopup ? "جاري الحفظ..." : "حفظ الإعلان المنبثق"}
            </button>
          </form>
        </div>

        {/* TICKER */}
        <div className="list-card" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px' }}>
            <h2 style={{ display: 'flex', alignItems: 'center', gap: '8px' }}><Megaphone size={20} /> شريط إخباري (Ticker)</h2>
            <label style={{ display: 'flex', alignItems: 'center', gap: '8px', cursor: 'pointer' }}>
              <input type="checkbox" checked={ticker.is_active} onChange={(e) => setTicker({...ticker, is_active: e.target.checked})} />
              <span>مفعل</span>
            </label>
          </div>
          
          {msg.ticker && <div style={{ padding: '12px', background: msg.ticker.includes('خطأ') || msg.ticker.includes('فشل') ? 'rgba(239,68,68,0.1)' : 'rgba(34,197,94,0.1)', color: msg.ticker.includes('خطأ') || msg.ticker.includes('فشل') ? '#f87171' : '#4ade80', borderRadius: '8px', marginBottom: '24px' }}>{msg.ticker}</div>}
          
          <form onSubmit={handleSaveTicker} className="stack">
            <div>
              <label>النص</label>
              <input type="text" className="form-input" value={ticker.body} onChange={(e) => setTicker({...ticker, body: e.target.value})} placeholder="خبر عاجل..." style={{ marginTop: '8px' }} required />
            </div>
            <div>
              <label>رابط الوجهة عند النقر (اختياري)</label>
              <input type="url" className="form-input" value={ticker.destination_url} onChange={(e) => setTicker({...ticker, destination_url: e.target.value})} placeholder="https://..." style={{ marginTop: '8px' }} />
            </div>
            <div>
              <label>مدة العرض (ثواني)</label>
              <input type="number" min="1" max="10" className="form-input" value={ticker.ticker_duration_seconds} onChange={(e) => setTicker({...ticker, ticker_duration_seconds: e.target.value})} style={{ marginTop: '8px', width: '120px' }} required />
            </div>
            
            <button type="submit" disabled={savingTicker} className="btn btn-primary" style={{ alignSelf: 'flex-start' }}>
              {savingTicker ? "جاري الحفظ..." : "حفظ الشريط الإخباري"}
            </button>
          </form>
        </div>

      </div>
    </>
  );
}
