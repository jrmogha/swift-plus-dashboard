import React, { useEffect, useState } from "react";
import { Store, Server, Shield, Clock } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Overview() {
  const { session } = useAuth();
  const [stores, setStores] = useState([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    async function loadAssignedStores() {
      if (!session) return;
      
      // Fetch core store info
      const { data: storesData, error: storesError } = await supabase
        .from('stores')
        .select('*');
        
      if (storesError || !storesData) {
        setLoading(false);
        return;
      }

      // Fetch host info
      const { data: hostsData, error: hostsError } = await supabase.rpc("list_store_service_hosts", { input_store_id: null });
      const hostMap = {};
      if (!hostsError && hostsData) {
        for (const hd of hostsData) {
          hostMap[hd.store_id] = hd.service_hosts || [];
        }
      }

      // Combine
      const combined = storesData.map(s => {
        const hosts = hostMap[s.id] || [];
        const configuredCount = hosts.filter(h => h.is_configured).length;
        const enabledCount = hosts.filter(h => h.is_active).length;
        const disabledCount = hosts.length - enabledCount;
        
        let healthSummary = 'لم يتم الفحص';
        if (hosts.length > 0) {
          const primary = hosts[0];
          healthSummary = primary.health_status === 'unknown' ? 'لم يتم الفحص' : primary.health_status;
        }

        return {
          ...s,
          host_count: hosts.length,
          configured_count: configuredCount,
          enabled_count: enabledCount,
          disabled_count: disabledCount,
          health_summary: healthSummary,
        };
      });

      setStores(combined);
      setLoading(false);
    }
    loadAssignedStores();
  }, [session]);

  const formatDate = (isoString) => {
    if (!isoString) return "غير محدد";
    try {
      const d = new Date(isoString);
      if (isNaN(d.getTime())) return "غير محدد";
      return d.toLocaleDateString('ar-EG');
    } catch {
      return "غير محدد";
    }
  };

  if (loading) {
    return <div style={{ padding: '40px' }}>جاري تحميل المتاجر...</div>;
  }

  if (stores.length === 0) {
    return (
      <div className="lists-grid">
        <div className="list-card" style={{ gridColumn: 'span 3', padding: '40px', textAlign: 'center' }}>
          <h2>لا يوجد متاجر مخصصة</h2>
          <p style={{ color: 'var(--text-secondary)' }}>يجب على المشرف العام (Super Admin) تعيين متجر لحسابك أولاً.</p>
        </div>
      </div>
    );
  }

  return (
    <>
      <div className="page-header">
        <div>
          <h1 className="page-title">لوحة متجري</h1>
          <p className="page-subtitle">نظرة عامة على المتاجر المخصصة لك</p>
        </div>
      </div>

      <div className="stack" style={{ marginTop: '32px' }}>
        {stores.map((store) => {
          return (
            <div key={store.id} className="list-card" style={{ padding: '24px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '24px' }}>
                <div>
                  <h2 style={{ margin: '0 0 8px', color: 'var(--accent-gold)' }}>{store.name}</h2>
                  <span style={{ color: 'var(--text-secondary)' }}>كود المتجر: {store.store_code}</span>
                </div>
                <div style={{ padding: '6px 12px', background: 'rgba(255,255,255,0.05)', borderRadius: '100px', fontSize: '13px' }}>
                  {store.status === 'active' ? 'نشط' : store.status}
                </div>
              </div>

              <div className="stats-grid" style={{ gridTemplateColumns: 'repeat(4, 1fr)' }}>
                <StatCard title="حالة المتجر" value={store.status === 'active' ? 'نشط' : store.status} icon={<Shield size={20} />} colorClass="gold" />
                <StatCard title="إجمالي الخوادم" value={store.host_count.toString()} icon={<Server size={20} />} colorClass="blue" />
                <StatCard title="صحة الخادم الرئيسي" value={store.health_summary} icon={<CheckCircle size={20} />} colorClass="gold" />
                <StatCard title="تاريخ الانتهاء" value={formatDate(store.expires_at)} icon={<Clock size={20} />} colorClass="gold" />
              </div>
            </div>
          );
        })}
      </div>
    </>
  );
}

function StatCard({ title, value, icon, colorClass }) {
  return (
    <div className="stat-card" style={{ padding: '16px' }}>
      <div className="stat-header">
        <div className={`stat-icon ${colorClass}`} style={{ width: '36px', height: '36px' }}>
          {icon}
        </div>
      </div>
      <div>
        <div className="stat-title" style={{ fontSize: '12px' }}>{title}</div>
        <div className="stat-value" style={{ fontSize: '20px' }}>{value}</div>
      </div>
    </div>
  );
}

// Temporary CheckCircle icon for this file since I forgot to import it at the top
function CheckCircle(props) {
  return (
    <svg
      {...props}
      xmlns="http://www.w3.org/2000/svg"
      width="24"
      height="24"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="2"
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      <path d="M22 11.08V12a10 10 0 1 1-5.93-9.14" />
      <polyline points="22 4 12 14.01 9 11.01" />
    </svg>
  );
}
