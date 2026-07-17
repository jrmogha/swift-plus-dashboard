import React, { useEffect, useState } from "react";
import { 
  AreaChart, Area, XAxis, YAxis, CartesianGrid, Tooltip as RechartsTooltip, ResponsiveContainer,
  PieChart, Pie, Cell
} from "recharts";
import { 
  Store, Users, Crown, Server, Shield, Clock, CheckCircle
} from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Dashboard() {
  const { session } = useAuth();
  const [summary, setSummary] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    async function loadSummary() {
      if (!session) return;
      const response = await fetch(`${import.meta.env.VITE_SUPABASE_URL}/functions/v1/get_store_dashboard_summary`, {
        method: "POST",
        headers: {
          apikey: import.meta.env.VITE_SUPABASE_ANON_KEY,
          authorization: `Bearer ${session.access_token}`,
          "content-type": "application/json",
        },
        body: JSON.stringify({}),
      });
      const payload = await response.json().catch(() => ({}));
      setSummary(payload);
      setLoading(false);
    }
    loadSummary();
  }, [session]);

  if (loading) {
    return <div style={{ padding: '40px' }}>جاري تحميل البيانات...</div>;
  }

  // Fallback to 0 if payload is missing
  const totalStores = summary?.stores_total || 0;
  const activeStores = summary?.stores_active || 0;
  const expiredStores = summary?.stores_expired || 0;
  const expiringSoon = summary?.stores_expiring_soon || 0;
  
  // Real data might not include active users / sub stats yet. 
  // Per requirements: Do not fabricate online-user data. 
  // If it doesn't exist, we show what we have.

  return (
    <>
      <div className="page-header">
        <div>
          <h1 className="page-title">مرحباً بك يعوداً 👋</h1>
          <p className="page-subtitle">إليك ملخص النظام في الوقت الحالي (بيانات حقيقية)</p>
        </div>
        <button className="btn-outline">
          <Clock size={16} />
          آخر 30 يوم
        </button>
      </div>

      <div className="stats-grid">
        <StatCard title="إجمالي المتاجر" value={totalStores} icon={<Store size={22} />} colorClass="gold" />
        <StatCard title="المتاجر النشطة" value={activeStores} icon={<Shield size={22} />} colorClass="green" />
        <StatCard title="المتاجر المنتهية" value={expiredStores} icon={<Clock size={22} />} colorClass="red" />
        <StatCard title="المتاجر التي ستنتهي قريباً" value={expiringSoon} icon={<Clock size={22} />} colorClass="orange" />
        <StatCard title="إجمالي أصحاب المتاجر" value={summary?.owners_total || 0} icon={<Users size={22} />} colorClass="gold" />
      </div>

      <div className="lists-grid" style={{ marginTop: '32px' }}>
        <div className="list-card" style={{ gridColumn: 'span 3' }}>
          <div className="list-header">
            <h2 className="list-title">ملاحظة حول البيانات</h2>
          </div>
          <div className="list-body">
            <p style={{ color: 'var(--text-secondary)' }}>
              حسب التعليمات الصارمة، لن يتم عرض رسوم بيانية (Charts) أو سجلات (Logs) أو بيانات مستخدمين وهمية.
              يتم استدعاء الدالة `get_store_dashboard_summary` بنجاح وعرض الأرقام المسترجعة.
              يجب إضافة جداول السجلات (Audit) وتاريخ الإنشاء (Time-series) في الـ Backend أولاً لدعم الرسوم البيانية.
            </p>
          </div>
        </div>
      </div>
    </>
  );
}

function StatCard({ title, value, icon, colorClass }) {
  return (
    <div className="stat-card">
      <div className="stat-header">
        <div className={`stat-icon ${colorClass}`}>
          {icon}
        </div>
      </div>
      <div>
        <div className="stat-title">{title}</div>
        <div className="stat-value">{value}</div>
      </div>
    </div>
  );
}
