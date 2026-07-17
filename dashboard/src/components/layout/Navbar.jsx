import React, { useState } from "react";
import { Search, Bell, Moon, Globe, ChevronDown, UserCircle } from "lucide-react";
import { useAuth } from "../../contexts/AuthContext";

export default function Navbar() {
  const { profile, signOut } = useAuth();
  const [menuOpen, setMenuOpen] = useState(false);

  return (
    <nav className="navbar">
      <div className="search-container">
        <Search className="search-icon" size={18} />
        <input type="text" className="search-input" placeholder="البحث في لوحة التحكم..." />
      </div>
      
      <div className="nav-actions">
        <button className="icon-btn">
          <Bell size={20} />
        </button>
        <button className="icon-btn">
          <Moon size={20} />
        </button>
        <button className="icon-btn">
          <Globe size={20} />
        </button>
        
        <div className="user-profile" onClick={() => setMenuOpen(!menuOpen)} style={{ position: 'relative' }}>
          <div className="avatar">
            <UserCircle size={24} />
          </div>
          <div className="user-info">
            <span className="user-name">{profile?.display_name || "المستخدم"}</span>
            <span className="user-email">{profile?.role === "super_admin" ? "Super Admin" : "Store Owner"}</span>
          </div>
          <ChevronDown size={16} style={{ color: 'var(--text-secondary)' }} />
          
          {menuOpen && (
            <div style={{
              position: 'absolute',
              top: '100%',
              left: 0,
              background: 'var(--bg-card)',
              border: '1px solid var(--border-subtle)',
              borderRadius: 'var(--radius-sm)',
              marginTop: '8px',
              padding: '8px',
              width: '100%',
              zIndex: 50
            }}>
              <button 
                onClick={signOut}
                style={{
                  width: '100%',
                  background: 'transparent',
                  border: 'none',
                  color: 'var(--status-red)',
                  cursor: 'pointer',
                  padding: '8px',
                  textAlign: 'right',
                  fontSize: '14px'
                }}
              >
                تسجيل الخروج
              </button>
            </div>
          )}
        </div>
      </div>
    </nav>
  );
}
