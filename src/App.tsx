import { useEffect, useState } from 'react'
import { Navigate, NavLink, Route, Routes, useNavigate } from 'react-router-dom'
import type { Session } from '@supabase/supabase-js'
import { Boxes, ChartNoAxesCombined, LogOut, Package, Settings, ShoppingCart, Users } from 'lucide-react'
import { supabase } from './lib/supabase'
import type { Profile } from './types'
import { Login } from './pages/Login'
import { Pos } from './pages/Pos'
import { Products } from './pages/Products'
import { Customers } from './pages/Customers'
import { Orders } from './pages/Orders'
import { Reports } from './pages/Reports'
import { SettingsPage } from './pages/Settings'

const nav = [
  ['/pos', ShoppingCart, 'POS'], ['/orders', Package, 'Orders'], ['/products', Boxes, 'Stock'],
  ['/customers', Users, 'Customers'], ['/reports', ChartNoAxesCombined, 'Reports'], ['/settings', Settings, 'Settings'],
] as const

export default function App() {
  const [session, setSession] = useState<Session | null>(null)
  const [profile, setProfile] = useState<Profile | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => { setSession(data.session); setLoading(false) })
    const { data } = supabase.auth.onAuthStateChange((_event, next) => setSession(next))
    return () => data.subscription.unsubscribe()
  }, [])

  useEffect(() => {
    if (!session) { setProfile(null); return }
    supabase.from('profiles').select('id,full_name,role').eq('id', session.user.id).single().then(({ data }) => setProfile(data as Profile | null))
  }, [session])

  if (loading) return <div className="center-screen">Loading DEPOT…</div>
  if (!session) return <Routes><Route path="*" element={<Login />} /></Routes>
  return <Shell profile={profile} />
}

function Shell({ profile }: { profile: Profile | null }) {
  const navigate = useNavigate()
  const visibleNav = nav.filter(([path]) => path !== '/settings' || profile?.role === 'owner')
  const signOut = async () => { await supabase.auth.signOut(); navigate('/login') }
  return <div className="app-shell">
    <aside className="sidebar">
      <div className="brand"><span className="brand-mark">D</span><div><strong>DEPOT</strong><small>Yard operations</small></div></div>
      <nav>{visibleNav.map(([path, Icon, label]) => <NavLink key={path} to={path}><Icon size={20}/><span>{label}</span></NavLink>)}</nav>
      <div className="user-card"><span>{profile?.full_name ?? 'Team member'}</span><small>{profile?.role ?? 'loading'}</small><button onClick={signOut}><LogOut size={17}/> Sign out</button></div>
    </aside>
    <main><OfflineBanner/><Routes>
      <Route path="/pos" element={<Pos profile={profile}/>} />
      <Route path="/orders" element={<Orders/>} /><Route path="/orders/:id" element={<Orders/>} />
      <Route path="/products" element={<Products profile={profile}/>} />
      <Route path="/customers" element={<Customers/>} /><Route path="/customers/:id" element={<Customers/>} />
      <Route path="/reports" element={<Reports/>} />
      <Route path="/settings" element={profile?.role === 'owner' ? <SettingsPage/> : <Navigate to="/pos" replace/>} />
      <Route path="*" element={<Navigate to="/pos" replace/>} />
    </Routes></main>
    <nav className="bottom-nav">{visibleNav.slice(0,5).map(([path, Icon, label]) => <NavLink key={path} to={path}><Icon size={20}/><span>{label}</span></NavLink>)}</nav>
  </div>
}

function OfflineBanner() {
  const [online, setOnline] = useState(navigator.onLine)
  useEffect(() => { const update=()=>setOnline(navigator.onLine); addEventListener('online',update); addEventListener('offline',update); return()=>{removeEventListener('online',update);removeEventListener('offline',update)} },[])
  return online ? null : <div className="offline">You’re offline — sales resume when you reconnect.</div>
}
