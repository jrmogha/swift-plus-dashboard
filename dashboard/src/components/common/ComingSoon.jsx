import React from "react";
import { AlertCircle } from "lucide-react";

export default function ComingSoon({ title, description }) {
  return (
    <>
      <div className="page-header" style={{ marginBottom: '32px' }}>
        <div>
          <h1 className="page-title">{title}</h1>
          <p className="page-subtitle">{description}</p>
        </div>
      </div>

      <div className="list-card" style={{ padding: '64px 24px', textAlign: 'center', border: '1px dashed var(--border-subtle)' }}>
        <AlertCircle size={48} style={{ color: 'var(--text-muted)', margin: '0 auto 16px' }} />
        <h2 style={{ margin: '0 0 8px', color: 'var(--text-secondary)' }}>البيانات غير متوفرة حالياً</h2>
        <p style={{ color: 'var(--text-muted)', maxWidth: '400px', margin: '0 auto' }}>
          هذه الصفحة مخصصة لعرض السجلات والبيانات التي لا توجد لها جداول حالية في قاعدة البيانات (Supabase). سيتم تفعيلها فور الانتهاء من تجهيز الـ Backend.
        </p>
      </div>
    </>
  );
}
