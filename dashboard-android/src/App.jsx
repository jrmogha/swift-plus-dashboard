import React, { useEffect, useMemo, useState } from "react";
import { createRoot } from "react-dom/client";
import { createClient } from "@supabase/supabase-js";
import "./styles.css";

const supabaseUrl = import.meta.env.VITE_ANDROID_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_ANDROID_SUPABASE_ANON_KEY;

function App() {
  const supabase = useMemo(() => {
    if (!supabaseUrl || !supabaseAnonKey) return null;
    return createClient(supabaseUrl, supabaseAnonKey);
  }, []);
  const [session, setSession] = useState(null);
  const [profile, setProfile] = useState(null);
  const [status, setStatus] = useState("Ready");

  useEffect(() => {
    if (!supabase) return;
    supabase.auth.getSession().then(({ data }) => setSession(data.session));
    const { data } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      setSession(nextSession);
    });
    return () => data.subscription.unsubscribe();
  }, [supabase]);

  useEffect(() => {
    if (!supabase || !session?.user) {
      setProfile(null);
      return;
    }
    supabase
      .from("profiles")
      .select("id, role, display_name")
      .eq("id", session.user.id)
      .single()
      .then(({ data, error }) => {
        setProfile(error ? null : data);
        setStatus(error ? "Signed in, but profile could not be loaded." : "Signed in and profile loaded.");
      });
  }, [supabase, session]);

  if (!supabase) {
    return <Shell status="Missing Supabase dashboard configuration"><Empty title="Dashboard not configured" body="Set VITE_ANDROID_SUPABASE_URL and VITE_ANDROID_SUPABASE_ANON_KEY in dashboard-android/.env." /></Shell>;
  }

  if (!session) {
    return <Shell status={status}><Login supabase={supabase} setStatus={setStatus} /></Shell>;
  }

  return (
    <Shell
      status={status}
      user={session.user.email}
      profile={profile}
      onSignOut={() => supabase.auth.signOut()}
    >
      {profile?.role === "super_admin" ? (
        <SuperAdmin session={session} setStatus={setStatus} />
      ) : profile?.role === "store_owner" ? (
        <StoreOwner supabase={supabase} session={session} setStatus={setStatus} />
      ) : (
        <Empty title="Profile pending" body="This account does not yet have a dashboard role." />
      )}
    </Shell>
  );
}

function Shell({ children, status, user, profile, onSignOut }) {
  return (
    <main>
      <aside>
        <div className="brand">Swift+ Android Administration</div>
        <div className="meta">
          <span>Supabase</span>
          <strong>{supabaseUrl ? "Connected" : "Mock mode"}</strong>
        </div>
        {user && (
          <div className="meta">
            <span>Signed in</span>
            <strong>{user}</strong>
          </div>
        )}
        {profile && (
          <div className="meta">
            <span>Role</span>
            <strong>{profile.role}</strong>
          </div>
        )}
        {onSignOut && <button onClick={onSignOut}>Sign out</button>}
      </aside>
      <section>
        <header>
          <h1>{profile?.role === "super_admin" ? "Super Admin" : profile?.role === "store_owner" ? "Store Owner" : "Dashboard"}</h1>
          <p>{status}</p>
        </header>
        {children}
      </section>
    </main>
  );
}

function Login({ supabase, setStatus }) {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(event) {
    event.preventDefault();
    setBusy(true);
    setStatus("Signing in...");
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    setBusy(false);
    setStatus(error ? "Sign in failed." : "Signed in.");
  }

  return (
    <form className="panel narrow" onSubmit={submit}>
      <h2>Super Admin Login</h2>
      <label>Email<input type="email" value={email} onChange={(event) => setEmail(event.target.value)} autoComplete="email" required /></label>
      <label>Password<input type="password" value={password} onChange={(event) => setPassword(event.target.value)} autoComplete="current-password" required /></label>
      <button disabled={busy}>{busy ? "Signing in..." : "Sign in"}</button>
    </form>
  );
}

function SuperAdmin({ session, setStatus }) {
  const [summary, setSummary] = useState(null);
  const [lastResult, setLastResult] = useState(null);

  async function callFunction(name, body) {
    setStatus(`Calling ${name}...`);
    setLastResult(null);
    const response = await fetch(`${supabaseUrl}/functions/v1/${name}`, {
      method: "POST",
      headers: {
        apikey: supabaseAnonKey,
        authorization: `Bearer ${session.access_token}`,
        "content-type": "application/json",
      },
      body: JSON.stringify(body),
    });
    const payload = await response.json().catch(() => ({}));
    setStatus(response.ok ? `${name} completed.` : `${name} failed.`);
    setLastResult({ status: response.status, payload });
    return { response, payload };
  }

  async function loadSummary(storeId = null) {
    const { payload } = await callFunction("get_store_dashboard_summary", { store_id: storeId });
    setSummary(payload);
  }

  return (
    <div className="stack">
      <div className="toolbar">
        <button onClick={() => loadSummary()}>Refresh summary</button>
      </div>
      <div className="grid">
        <CreateStoreForm callFunction={callFunction} />
        <CreateOwnerForm callFunction={callFunction} />
        <ResetStoreOwnerPasswordForm callFunction={callFunction} setStatus={setStatus} />
        <SubscriptionForm callFunction={callFunction} />
        <StatusForm callFunction={callFunction} />
      </div>
      {summary && <Result title="Dashboard summary" value={summary} />}
      {lastResult && <Result title={`Last response: ${lastResult.status}`} value={lastResult.payload} />}
    </div>
  );
}

function CreateStoreForm({ callFunction }) {
  const [form, setForm] = useState({
    name: "Swift+ Test Store",
    store_code: "SWIFTTEST",
    expires_at: nextMonth(),
    xtream_base_url: "",
    owner_user_id: "",
  });
  return (
    <AdminForm title="Create Store" onSubmit={() => callFunction("create_store", clean(form))}>
      <Field label="Name" value={form.name} onChange={(name) => setForm({ ...form, name })} />
      <Field label="Store code" value={form.store_code} onChange={(store_code) => setForm({ ...form, store_code })} />
      <Field label="Expires at" type="datetime-local" value={form.expires_at} onChange={(expires_at) => setForm({ ...form, expires_at })} />
      <Field label="Protected Streaming Service URL" value={form.xtream_base_url} onChange={(xtream_base_url) => setForm({ ...form, xtream_base_url })} />
      <Field label="Owner Auth user UUID" value={form.owner_user_id} onChange={(owner_user_id) => setForm({ ...form, owner_user_id })} />
    </AdminForm>
  );
}

function CreateOwnerForm({ callFunction }) {
  const [form, setForm] = useState({ user_id: "", display_name: "Store Owner", store_id: "" });
  return (
    <AdminForm title="Create Store Owner" onSubmit={() => callFunction("create_store_owner", clean(form))}>
      <Field label="Auth user UUID" value={form.user_id} onChange={(user_id) => setForm({ ...form, user_id })} />
      <Field label="Display name" value={form.display_name} onChange={(display_name) => setForm({ ...form, display_name })} />
      <Field label="Store UUID" value={form.store_id} onChange={(store_id) => setForm({ ...form, store_id })} />
    </AdminForm>
  );
}

function ResetStoreOwnerPasswordForm({ callFunction, setStatus }) {
  const [form, setForm] = useState({ user_id: "", password: "", confirm_password: "" });
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit() {
    const validation = validatePasswordReset(form);
    if (validation) {
      setMessage(validation);
      setStatus(validation);
      return;
    }

    setBusy(true);
    setMessage("");
    const { response, payload } = await callFunction("reset_store_owner_password", {
      user_id: form.user_id.trim(),
      password: form.password,
    });
    setBusy(false);

    if (response.ok) {
      setForm({ ...form, password: "", confirm_password: "" });
      setMessage("Password reset completed. / تم إعادة تعيين كلمة المرور.");
      setStatus("Password reset completed.");
    } else {
      const safeMessage = resetPasswordMessage(payload?.error);
      setMessage(safeMessage);
      setStatus(safeMessage);
    }
  }

  return (
    <AdminForm title="Reset Store Owner Password" onSubmit={submit} submitLabel={busy ? "Resetting..." : "Reset password"} disabled={busy}>
      <p className="fine">إعادة تعيين كلمة مرور صاحب المتجر</p>
      <Field label="Store Owner Auth User UUID" value={form.user_id} onChange={(user_id) => setForm({ ...form, user_id })} />
      <Field label="New password" type="password" value={form.password} onChange={(password) => setForm({ ...form, password })} />
      <Field label="Confirm new password" type="password" value={form.confirm_password} onChange={(confirm_password) => setForm({ ...form, confirm_password })} />
      {message && <p className="fine status-line">{message}</p>}
    </AdminForm>
  );
}

function SubscriptionForm({ callFunction }) {
  const [form, setForm] = useState({ store_id: "", status: "active", expires_at: nextMonth(), grace_period_enabled: true, grace_period_hours: 48 });
  return (
    <AdminForm title="Update Subscription" onSubmit={() => callFunction("update_store_subscription", clean(form))}>
      <Field label="Store UUID" value={form.store_id} onChange={(store_id) => setForm({ ...form, store_id })} />
      <Select label="Status" value={form.status} options={["active", "expired", "disabled"]} onChange={(status) => setForm({ ...form, status })} />
      <Field label="Expires at" type="datetime-local" value={form.expires_at} onChange={(expires_at) => setForm({ ...form, expires_at })} />
      <label><input type="checkbox" checked={form.grace_period_enabled} onChange={(event) => setForm({ ...form, grace_period_enabled: event.target.checked })} /> Grace enabled</label>
      <Field label="Grace hours" type="number" value={form.grace_period_hours} onChange={(grace_period_hours) => setForm({ ...form, grace_period_hours: Number(grace_period_hours) })} />
    </AdminForm>
  );
}

function StatusForm({ callFunction }) {
  const [form, setForm] = useState({ store_id: "", status: "active" });
  return (
    <AdminForm title="Status & Code" onSubmit={() => callFunction("set_store_status", clean(form))}>
      <Field label="Store UUID" value={form.store_id} onChange={(store_id) => setForm({ ...form, store_id })} />
      <Select label="Status" value={form.status} options={["active", "expired", "disabled"]} onChange={(status) => setForm({ ...form, status })} />
      <button type="button" onClick={() => callFunction("rotate_store_code", { store_id: form.store_id })}>Rotate store code</button>
      <button type="button" onClick={() => callFunction("set_store_grace_policy", { store_id: form.store_id, grace_period_enabled: false, grace_period_hours: 48 })}>Disable grace</button>
    </AdminForm>
  );
}

function StoreOwner({ supabase, session, setStatus }) {
  const [stores, setStores] = useState([]);
  const [serviceURL, setServiceURL] = useState("");
  const [serviceMessage, setServiceMessage] = useState("");
  const [selectedStoreID, setSelectedStoreID] = useState("");
  const [selectedDNSID, setSelectedDNSID] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    loadServiceHosts();
  }, [supabase]);

  async function loadServiceHosts() {
    setStatus("Loading assigned stores...");
    const { data, error } = await supabase.rpc("list_store_service_hosts", { input_store_id: null });
    const nextStores = error ? [] : data ?? [];
    setStores(nextStores);
    const first = nextStores[0];
    if (first && !selectedStoreID) {
      setSelectedStoreID(first.store_id);
      setSelectedDNSID(first.service_hosts?.[0]?.dns_id ?? null);
    }
    setStatus(error ? "Could not load assigned stores." : "Assigned stores loaded.");
  }

  async function saveServiceHost(event) {
    event.preventDefault();
    if (!selectedStoreID) {
      setStatus("Select an assigned store first.");
      return;
    }
    const parsed = parseServiceHostURL(serviceURL);
    if (!parsed.ok) {
      const message = serviceHostMessage(parsed.error);
      setServiceMessage(message);
      setStatus(message);
      return;
    }
    setBusy(true);
    setStatus("Updating Streaming Service URL...");
    const { data, error } = await supabase.rpc("upsert_store_service_host", {
      input_store_id: selectedStoreID,
      input_dns_id: selectedDNSID,
      input_base_url: parsed.value,
      input_internal_name: "Primary Service",
      input_is_active: true,
      input_priority: 100,
    });
    setBusy(false);
    setServiceURL("");
    setServiceMessage(error ? serviceHostMessage("invalid") : "Streaming Service URL updated.");
    setStatus(error ? "Could not update Streaming Service URL." : "Streaming Service URL updated.");
    if (!error && data?.dns_id) {
      setSelectedDNSID(data.dns_id);
      await loadServiceHosts();
    }
  }

  return (
    <div className="stack">
      <div className="grid">
        {stores.length ? stores.map((store) => (
          <StoreOwnerStoreCard
            key={store.store_id}
            store={store}
            selected={selectedStoreID === store.store_id}
            onSelect={() => {
              setSelectedStoreID(store.store_id);
              setSelectedDNSID(store.service_hosts?.[0]?.dns_id ?? null);
            }}
          />
        )) : <Empty title="No assigned stores" body="A Super Admin must assign this account to a store." />}
      </div>
      <form className="panel narrow" onSubmit={saveServiceHost}>
        <h2>Streaming Service URL</h2>
        <p className="fine">The stored URL is protected. This form updates it without displaying the current value.</p>
        <p className="fine warning">HTTP Service Hosts are unencrypted. Use HTTPS whenever your provider supports it.</p>
        <Select
          label="Assigned store"
          value={selectedStoreID}
          options={stores.map((store) => store.store_id)}
          labels={Object.fromEntries(stores.map((store) => [store.store_id, store.store_name]))}
          onChange={(storeID) => {
            const store = stores.find((item) => item.store_id === storeID);
            setSelectedStoreID(storeID);
            setSelectedDNSID(store?.service_hosts?.[0]?.dns_id ?? null);
          }}
        />
        <Field label="New Streaming Service URL" value={serviceURL} onChange={setServiceURL} />
        {serviceMessage && <p className="fine status-line">{serviceMessage}</p>}
        <button disabled={busy || !serviceURL}>{busy ? "Saving..." : "Save Service Host"}</button>
      </form>
      <p className="fine">Store Owner protected settings are enforced server-side for assigned stores only.</p>
    </div>
  );
}

function StoreOwnerStoreCard({ store, selected, onSelect }) {
  const primary = store.service_hosts?.[0];
  const configured = Boolean(primary?.is_configured);
  return (
    <article className={`panel ${selected ? "selected" : ""}`}>
      <h2>{store.store_name}</h2>
      <dl>
        <dt>Store code</dt>
        <dd>{store.store_code}</dd>
        <dt>Status</dt>
        <dd>{store.status}</dd>
        <dt>Service Host</dt>
        <dd>{configured ? "Configured" : "Not configured"}</dd>
        <dt>Health</dt>
        <dd>{primary?.health_status ?? "unknown"}</dd>
      </dl>
      <button type="button" onClick={onSelect}>Configure</button>
    </article>
  );
}

function AdminForm({ title, children, onSubmit, submitLabel = "Submit", disabled = false }) {
  async function submit(event) {
    event.preventDefault();
    await onSubmit();
  }
  return (
    <form className="panel" onSubmit={submit}>
      <h2>{title}</h2>
      {children}
      <button disabled={disabled}>{submitLabel}</button>
    </form>
  );
}

function Field({ label, type = "text", value, onChange }) {
  return <label>{label}<input type={type} value={value ?? ""} onChange={(event) => onChange(event.target.value)} /></label>;
}

function Select({ label, value, options, labels = {}, onChange }) {
  return <label>{label}<select value={value} onChange={(event) => onChange(event.target.value)}>{options.map((option) => <option key={option} value={option}>{labels[option] ?? option}</option>)}</select></label>;
}

function Result({ title, value }) {
  return <article className="panel"><h2>{title}</h2><pre>{JSON.stringify(value, null, 2)}</pre></article>;
}

function Empty({ title, body }) {
  return <article className="panel narrow"><h2>{title}</h2><p>{body}</p></article>;
}

function clean(value) {
  return Object.fromEntries(Object.entries(value).filter(([, item]) => item !== "" && item !== null && item !== undefined));
}

function validatePasswordReset(form) {
  if (!/^[0-9a-fA-F-]{36}$/.test(form.user_id.trim())) {
    return "Enter a valid Auth User UUID. / أدخل معرف مستخدم صحيح.";
  }
  if (form.password.length < 8) {
    return "Password must be at least 8 characters. / يجب أن تكون كلمة المرور 8 أحرف على الأقل.";
  }
  if (form.password !== form.confirm_password) {
    return "Passwords do not match. / كلمتا المرور غير متطابقتين.";
  }
  return "";
}

function resetPasswordMessage(error) {
  const messages = {
    unauthorized: "Sign in again, then retry. / سجّل الدخول مرة أخرى ثم حاول.",
    forbidden: "Only Super Admins can reset Store Owner passwords. / يمكن للمشرف العام فقط إعادة تعيين كلمات مرور أصحاب المتاجر.",
    user_id_invalid: "Enter a valid Auth User UUID. / أدخل معرف مستخدم صحيح.",
    user_id_required: "Enter a Store Owner Auth User UUID. / أدخل معرف مستخدم صاحب المتجر.",
    password_required: "Enter a new password. / أدخل كلمة مرور جديدة.",
    password_too_short: "Password must be at least 8 characters. / يجب أن تكون كلمة المرور 8 أحرف على الأقل.",
    reset_password_failed: "Password reset failed. / تعذرت إعادة تعيين كلمة المرور.",
    backend_not_configured: "Backend is not configured. / إعدادات الخادم غير مكتملة.",
  };
  return messages[error] ?? messages.reset_password_failed;
}

function parseServiceHostURL(value) {
  const text = value.trim();
  if (!/^https?:\/\//i.test(text)) return { ok: false, error: "scheme" };
  let url;
  try {
    url = new URL(text);
  } catch {
    return { ok: false, error: "invalid" };
  }
  if (!["http:", "https:"].includes(url.protocol)) return { ok: false, error: "scheme" };
  if (!url.hostname) return { ok: false, error: "invalid" };
  if (url.username || url.password || url.search || url.hash) return { ok: false, error: "credentials" };
  if (url.pathname.includes("@")) return { ok: false, error: "credentials" };
  const path = url.pathname === "/" ? "" : url.pathname.replace(/\/+$/, "");
  return { ok: true, value: `${url.origin}${path}` };
}

function serviceHostMessage(error) {
  const messages = {
    scheme: "Enter a full URL starting with http:// or https://.",
    invalid: "Enter a valid Service Host URL.",
    credentials: "Do not include usernames, passwords, query parameters, or fragments in the Service Host URL.",
  };
  return messages[error] ?? messages.invalid;
}

function nextMonth() {
  const date = new Date();
  date.setMonth(date.getMonth() + 1);
  return date.toISOString().slice(0, 16);
}

createRoot(document.getElementById("root")).render(<App />);
