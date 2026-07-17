import React, { useState, useEffect } from "react";
import { Server, Search, CheckCircle, XCircle } from "lucide-react";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../contexts/AuthContext";

export default function Infrastructure() {
  const { session } = useAuth();
  const [hosts, setHosts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");

  useEffect(() => {
    loadHosts();
  }, [session]);

  async function loadHosts() {
    if (!session) return;
    setLoading(true);
    
    // For SuperAdmin, we can query all hosts
    const { data, error } = await supabase.from('store_service_hosts').select('*, stores(name, store_code)');
    
    if (!error && data) {
      setHosts(data);
    }
    setLoading(false);
  }

  const filteredHosts = hosts.filter(h => 
    h.host_url?.toLowerCase().includes(search.toLowerCase()) || 
    h.stores?.name?.toLowerCase().includes(search.toLowerCase()) ||
    h.stores?.store_code?.toLowerCase().includes(search.toLowerCase())
  );

  return (
    <>
      <div className="page-header" style={{ marginBottom: '32px' }}>
        <div>
          <h1 className="page-title"><Server size={28} /> البنية التحتية</h1>
          <p className="page-subtitle">مراقبة خوادم خدمة المتاجر (Service Hosts)</p>
        </div>
      </div>

      <div className="list-card">
        <div className="list-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <div className="search-container" style={{ width: '300px' }}>
            <Search className="search-icon" size={16} />
            <input type="text" className="search-input" placeholder="بحث بالرابط أو المتجر..." value={search} onChange={(e) => setSearch(e.target.value)} />
          </div>
        </div>
        
        <div style={{ overflowX: 'auto' }}>
          <table style={{ width: '100%', borderCollapse: 'collapse', textAlign: 'right' }}>
            <thead>
              <tr style={{ borderBottom: '1px solid var(--border-subtle)', background: 'var(--bg-hover)' }}>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>المتجر</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>رابط الخادم (Host URL)</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>نوع الخدمة</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>الحالة</th>
                <th style={{ padding: '16px 24px', fontWeight: '500', color: 'var(--text-secondary)' }}>تاريخ الإعداد</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan="5" style={{ padding: '24px', textAlign: 'center' }}>جاري التحميل...</td></tr>
              ) : filteredHosts.length === 0 ? (
                <tr><td colSpan="5" style={{ padding: '24px', textAlign: 'center', color: 'var(--text-muted)' }}>لا توجد خوادم مضافة</td></tr>
              ) : (
                filteredHosts.map(host => (
                  <tr key={host.id} style={{ borderBottom: '1px solid var(--border-subtle)', transition: 'background 0.2s' }}>
                    <td style={{ padding: '16px 24px', fontWeight: 'bold' }}>
                      {host.stores?.name} <br/>
                      <span style={{ fontSize: '12px', color: 'var(--text-secondary)', fontWeight: 'normal' }}>{host.stores?.store_code}</span>
                    </td>
                    <td style={{ padding: '16px 24px', fontFamily: 'monospace', color: 'var(--accent-gold)' }} dir="ltr">{host.host_url}</td>
                    <td style={{ padding: '16px 24px' }}>
                      <span style={{ padding: '4px 8px', background: 'rgba(255,255,255,0.05)', borderRadius: '4px', fontSize: '12px' }}>{host.service_type}</span>
                    </td>
                    <td style={{ padding: '16px 24px' }}>
                      {host.is_configured ? 
                        <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', color: 'var(--status-green)', fontSize: '12px' }}><CheckCircle size={14}/> مجهز</span> : 
                        <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', color: 'var(--status-orange)', fontSize: '12px' }}><XCircle size={14}/> غير مجهز</span>
                      }
                    </td>
                    <td style={{ padding: '16px 24px', color: 'var(--text-secondary)', fontSize: '12px' }}>
                      {new Date(host.created_at).toLocaleString()}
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
