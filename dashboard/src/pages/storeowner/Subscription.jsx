import React, { useState, useEffect } from "react";
import { CreditCard, Calendar, Clock, ShieldAlert } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Subscription() {
  const { session } = useAuth();
  const [store, setStore] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    loadStore();
  }, [session]);

  async function loadStore() {
    if (!session) return;
    setLoading(true);
    const { data } = await supabase.from('stores').select('*').limit(1).single();
    if (data) {
      setStore(data);
    }
    setLoading(false);
  }

  const formatDate = (isoString) => {
    if (!isoString) return "غير محدد";
    try {
      const d = new Date(isoString);
      if (isNaN(d.getTime())) return "غير محدد";
      return d.toLocaleDateString('ar-EG', { year: 'numeric', month: 'long', day: 'numeric' });
    } catch {
      return "غير محدد";
    }
  };

  const calculateDaysRemaining = (isoString) => {
    if (!isoString) return null;
    const d = new Date(isoString);
    if (isNaN(d.getTime())) return null;
    const diff = d.getTime() - new Date().getTime();
    return Math.ceil(diff / (1000 * 3600 * 24));
  };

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

  const daysRemaining = calculateDaysRemaining(store.expires_at);
  const isExpired = daysRemaining !== null && daysRemaining <= 0;
  
  let accessState = "نشط (Active)";
  let colorClass = "green";
  
  if (store.status === 'disabled') {
    accessState = "موقوف (Disabled)";
    colorClass = "red";
  } else if (isExpired) {
    if (store.grace_period_enabled) {
      accessState = "فترة السماح (Grace Period)";
      colorClass = "orange";
    } else {
      accessState = "منتهي (Expired)";
      colorClass = "red";
    }
  } else if (daysRemaining !== null && daysRemaining <= 7) {
    accessState = "ينتهي قريباً (Expiring Soon)";
    colorClass = "orange";
  }

  return (
    <>
      <div className="page-header" style={{ marginBottom: '32px' }}>
        <div>
          <h1 className="page-title"><CreditCard size={28} /> الاشتراك</h1>
          <p className="page-subtitle">معلومات حالة الاشتراك وصلاحية متجرك</p>
        </div>
      </div>

      <div className="stack" style={{ maxWidth: '800px' }}>
        
        <div className="list-card" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px' }}>
            <h2 style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              تفاصيل الاشتراك
            </h2>
            <div style={{ padding: '6px 12px', background: `var(--accent-${colorClass === 'red' ? 'red' : colorClass === 'orange' ? 'gold' : 'green'} , rgba(255,255,255,0.1))`, borderRadius: '100px', fontSize: '14px', fontWeight: 'bold' }}>
              {accessState}
            </div>
          </div>
          
          <div className="stats-grid" style={{ gridTemplateColumns: 'repeat(2, 1fr)', gap: '24px' }}>
            <div style={{ display: 'flex', gap: '16px', alignItems: 'center', padding: '16px', background: 'var(--bg-color)', borderRadius: '8px', border: '1px solid var(--border-color)' }}>
              <Calendar size={32} color="var(--text-secondary)" />
              <div>
                <div style={{ fontSize: '13px', color: 'var(--text-secondary)', marginBottom: '4px' }}>تاريخ البدء</div>
                <div style={{ fontSize: '16px', fontWeight: 'bold' }}>{formatDate(store.starts_at)}</div>
              </div>
            </div>

            <div style={{ display: 'flex', gap: '16px', alignItems: 'center', padding: '16px', background: 'var(--bg-color)', borderRadius: '8px', border: '1px solid var(--border-color)' }}>
              <Clock size={32} color={isExpired ? "var(--accent-red, #f87171)" : "var(--text-secondary)"} />
              <div>
                <div style={{ fontSize: '13px', color: 'var(--text-secondary)', marginBottom: '4px' }}>تاريخ الانتهاء</div>
                <div style={{ fontSize: '16px', fontWeight: 'bold' }}>{formatDate(store.expires_at)}</div>
              </div>
            </div>

            <div style={{ display: 'flex', gap: '16px', alignItems: 'center', padding: '16px', background: 'var(--bg-color)', borderRadius: '8px', border: '1px solid var(--border-color)' }}>
              <ShieldAlert size={32} color="var(--text-secondary)" />
              <div>
                <div style={{ fontSize: '13px', color: 'var(--text-secondary)', marginBottom: '4px' }}>الأيام المتبقية</div>
                <div style={{ fontSize: '20px', fontWeight: 'bold', color: daysRemaining <= 7 ? "var(--accent-gold, #fbbf24)" : "inherit" }} dir="ltr">
                  {daysRemaining !== null ? `${daysRemaining} days` : "N/A"}
                </div>
              </div>
            </div>

            <div style={{ display: 'flex', gap: '16px', alignItems: 'center', padding: '16px', background: 'var(--bg-color)', borderRadius: '8px', border: '1px solid var(--border-color)' }}>
              <CreditCard size={32} color="var(--text-secondary)" />
              <div>
                <div style={{ fontSize: '13px', color: 'var(--text-secondary)', marginBottom: '4px' }}>فترة السماح (Grace Period)</div>
                <div style={{ fontSize: '16px', fontWeight: 'bold' }}>
                  {store.grace_period_enabled ? `مفعلة (${store.grace_period_hours} ساعة)` : "غير مفعلة"}
                </div>
              </div>
            </div>
          </div>

          <div style={{ marginTop: '24px', padding: '16px', background: 'rgba(255,255,255,0.02)', borderRadius: '8px', fontSize: '14px', color: 'var(--text-secondary)', borderLeft: '3px solid var(--accent-gold)' }}>
            <strong>ملاحظة:</strong> لتجديد الاشتراك أو تعديل فترة السماح، يرجى التواصل مع المشرف العام (Super Admin). هذه الصفحة مخصصة للقراءة فقط.
          </div>
        </div>

      </div>
    </>
  );
}
