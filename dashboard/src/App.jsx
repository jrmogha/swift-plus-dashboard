import React from "react";
import { createRoot } from "react-dom/client";
import { BrowserRouter, Routes, Route, Navigate } from "react-router-dom";
import { AuthProvider, useAuth } from "./contexts/AuthContext";
import Shell from "./components/layout/Shell";
import Login from "./pages/Login";
import SuperAdminDashboard from "./pages/superadmin/Dashboard";
import SuperAdminStores from "./pages/superadmin/Stores";
import SuperAdminOwners from "./pages/superadmin/StoreOwners";
import SuperAdminHosts from "./pages/superadmin/Infrastructure";
import StoreOwnerOverview from "./pages/storeowner/Overview";
import StoreOwnerHosts from "./pages/storeowner/Hosts";
import StoreOwnerBranding from "./pages/storeowner/Branding";
import StoreOwnerAnnouncements from "./pages/storeowner/Announcements";
import StoreOwnerSubscription from "./pages/storeowner/Subscription";
import StoreOwnerSettings from "./pages/storeowner/Settings";
import ComingSoon from "./components/common/ComingSoon";
import "./styles.css";

function ProtectedRoute({ children, requiredRole }) {
  const { session, profile, loading } = useAuth();

  if (loading) return <div style={{ padding: '40px' }}>جاري التحقق من الصلاحيات...</div>;
  if (!session) return <Navigate to="/login" replace />;
  if (profile?.role !== requiredRole) return <Navigate to="/login" replace />;

  return <Shell>{children}</Shell>;
}

function AppRouter() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/login" element={<Login />} />
        
        {/* Super Admin Routes */}
        <Route path="/superadmin" element={<ProtectedRoute requiredRole="super_admin"><SuperAdminDashboard /></ProtectedRoute>} />
        <Route path="/superadmin/stores" element={<ProtectedRoute requiredRole="super_admin"><SuperAdminStores /></ProtectedRoute>} />
        <Route path="/superadmin/owners" element={<ProtectedRoute requiredRole="super_admin"><SuperAdminOwners /></ProtectedRoute>} />
        <Route path="/superadmin/hosts" element={<ProtectedRoute requiredRole="super_admin"><SuperAdminHosts /></ProtectedRoute>} />
        <Route path="/superadmin/subscriptions" element={<ProtectedRoute requiredRole="super_admin"><ComingSoon title="الاشتراكات" description="إدارة اشتراكات المتاجر وفترات السماح" /></ProtectedRoute>} />
        <Route path="/superadmin/announcements" element={<ProtectedRoute requiredRole="super_admin"><ComingSoon title="الإعلانات" description="مراقبة إعلانات المتاجر" /></ProtectedRoute>} />
        <Route path="/superadmin/reports" element={<ProtectedRoute requiredRole="super_admin"><ComingSoon title="التقارير والتحليلات" description="تقارير الأداء والمقاييس" /></ProtectedRoute>} />
        <Route path="/superadmin/activity" element={<ProtectedRoute requiredRole="super_admin"><ComingSoon title="سجل النشاطات" description="سجل حركات النظام وتعديلات المشرفين" /></ProtectedRoute>} />
        <Route path="/superadmin/settings" element={<ProtectedRoute requiredRole="super_admin"><ComingSoon title="إعدادات النظام" description="تكوينات المنصة الأساسية" /></ProtectedRoute>} />
        
        {/* Store Owner Routes */}
        <Route path="/storeowner" element={<ProtectedRoute requiredRole="store_owner"><StoreOwnerOverview /></ProtectedRoute>} />
        <Route path="/storeowner/hosts" element={<ProtectedRoute requiredRole="store_owner"><StoreOwnerHosts /></ProtectedRoute>} />
        <Route path="/storeowner/branding" element={<ProtectedRoute requiredRole="store_owner"><StoreOwnerBranding /></ProtectedRoute>} />
        <Route path="/storeowner/announcements" element={<ProtectedRoute requiredRole="store_owner"><StoreOwnerAnnouncements /></ProtectedRoute>} />
        <Route path="/storeowner/subscription" element={<ProtectedRoute requiredRole="store_owner"><StoreOwnerSubscription /></ProtectedRoute>} />
        <Route path="/storeowner/settings" element={<ProtectedRoute requiredRole="store_owner"><StoreOwnerSettings /></ProtectedRoute>} />

        
        {/* Default Redirect */}
        <Route path="*" element={<Navigate to="/login" replace />} />
      </Routes>
    </BrowserRouter>
  );
}

function App() {
  return (
    <AuthProvider>
      <AppRouter />
    </AuthProvider>
  );
}

createRoot(document.getElementById("root")).render(<App />);
