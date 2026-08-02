import { FormEvent, useState } from 'react'
import { supabase, isSupabaseConfigured } from '../lib/supabase'

export function Login() {
  const [email, setEmail] = useState('')
  const [message, setMessage] = useState('')
  const [busy, setBusy] = useState(false)
  async function submit(e: FormEvent) {
    e.preventDefault(); setBusy(true); setMessage('')
    const { error } = await supabase.auth.signInWithOtp({ email, options: { emailRedirectTo: `${location.origin}/pos` } })
    setMessage(error?.message ?? 'Check your email for the secure sign-in link.'); setBusy(false)
  }
  return <main className="login-page"><section className="login-card"><div className="brand-mark large">D</div><p className="eyebrow">YARD OPERATIONS</p><h1>Welcome to DEPOT</h1><p>Sales, stock and customer credit in one practical workspace.</p>
    {!isSupabaseConfigured && <div className="notice error">Add your Supabase URL and publishable key to <code>.env.local</code>.</div>}
    <form onSubmit={submit}><label>Email address<input type="email" required value={email} onChange={e=>setEmail(e.target.value)} placeholder="you@business.com"/></label><button className="primary" disabled={busy || !isSupabaseConfigured}>{busy ? 'Sending…' : 'Email me a sign-in link'}</button></form>{message && <div className="notice">{message}</div>}
  </section></main>
}
