import React from "react";
import { Link, useLocation } from "react-router-dom";
import { 
  LayoutDashboard, Store, Users, UserCircle, Crown, Server, 
  Megaphone, Target, BarChart2, Activity, Settings, FileText
} from "lucide-react";
import { useAuth } from "../../contexts/AuthContext";

export default function Sidebar() {
  const { profile } = useAuth();
  const location = useLocation();

  const superAdminMenu = [
    { icon: <LayoutDashboard size={20} />, label: "لوحة التحكم", path: "/superadmin" },
    { icon: <Store size={20} />, label: "المتاجر", path: "/superadmin/stores" },
    { icon: <Users size={20} />, label: "أصحاب المتاجر", path: "/superadmin/owners" },
    { icon: <Crown size={20} />, label: "الاشتراكات", path: "/superadmin/subscriptions" },
    { icon: <Server size={20} />, label: "مراقبة الخوادم", path: "/superadmin/hosts" },
    { icon: <Megaphone size={20} />, label: "الإعلانات", path: "/superadmin/announcements" },
    { icon: <BarChart2 size={20} />, label: "التقارير والتحليلات", path: "/superadmin/reports" },
    { icon: <Activity size={20} />, label: "سجل النشاطات", path: "/superadmin/activity" },
    { icon: <Settings size={20} />, label: "إعدادات النظام", path: "/superadmin/settings" },
  ];

  const storeOwnerMenu = [
    { icon: <LayoutDashboard size={20} />, label: "لوحة متجري", path: "/storeowner" },
    { icon: <Target size={20} />, label: "الهوية", path: "/storeowner/branding" },
    { icon: <Server size={20} />, label: "الخوادم", path: "/storeowner/hosts" },
    { icon: <Megaphone size={20} />, label: "الإعلانات", path: "/storeowner/announcements" },
    { icon: <Crown size={20} />, label: "الاشتراك", path: "/storeowner/subscription" },
    { icon: <Settings size={20} />, label: "الإعدادات", path: "/storeowner/settings" },
  ];

  const menuItems = profile?.role === "super_admin" ? superAdminMenu : profile?.role === "store_owner" ? storeOwnerMenu : [];

  return (
    <aside className="sidebar">
      <div className="brand">
        <svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" width="32" height="32" fill="none" stroke="currentColor" strokeWidth="2" strokeLinejoin="round">
          <path d="M12 2L22 7L22 17L12 22L2 17L2 7L12 2Z"/>
          <path d="M8 10C8 8.89543 8.89543 8 10 8H14C15.1046 8 16 8.89543 16 10V10.5C16 11.3284 15.3284 12 14.5 12H9.5C8.67157 12 8 12.6716 8 13.5V14C8 15.1046 8.89543 16 10 16H14C15.1046 16 16 15.1046 16 14" strokeLinecap="round"/>
        </svg>
        Swift+
      </div>
      
      <div className="nav-menu">
        {menuItems.map((item, index) => {
          const isActive = location.pathname === item.path || (item.path !== "/superadmin" && item.path !== "/storeowner" && location.pathname.startsWith(item.path));
          return (
            <Link key={index} to={item.path} className={`nav-item ${isActive ? 'active' : ''}`}>
              {item.icon}
              {item.label}
            </Link>
          );
        })}
      </div>

      <div className="system-status">
        <div className="status-header">
          <div className="status-dot"></div>
          حالة النظام
        </div>
        <div className="status-text">متصل بخوادم Swift+ الأساسية</div>
      </div>
      
      <div style={{ marginTop: '24px', fontSize: '11px', color: 'var(--text-muted)' }}>
        © 2025 Swift+<br/>
        جميع الحقوق محفوظة
      </div>
    </aside>
  );
}
