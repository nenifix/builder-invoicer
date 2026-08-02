import { FormEvent, useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Plus, Search } from 'lucide-react'
import { supabase } from '../lib/supabase'
import type { Product, Profile } from '../types'

export function Products({ profile }: { profile: Profile | null }) {
  const qc=useQueryClient(), [search,setSearch]=useState(''), [show,setShow]=useState(false)
  const {data=[],isLoading,error}=useQuery({queryKey:['products'],queryFn:async()=>{const {data,error}=await supabase.from('products').select('id,name,sale_price,stock_qty,low_stock_at,active,units(code,label,is_fractional)').order('name');if(error)throw error;return data as unknown as Product[]}})
  const add=useMutation({mutationFn:async(form:FormData)=>{const {data:unit}=await supabase.from('units').select('id').eq('code','PCS').single();const {error}=await supabase.from('products').insert({name:String(form.get('name')),sale_price:Number(form.get('price')),purchase_price:0,low_stock_at:Number(form.get('low')),unit_id:unit?.id});if(error)throw error},onSuccess:()=>{qc.invalidateQueries({queryKey:['products']});setShow(false)}})
  const receive=useMutation({mutationFn:async({id,qty}:{id:string;qty:number})=>{const {error}=await supabase.from('stock_movements').insert({product_id:id,qty,movement_type:'purchase',note:'Stock received',created_by:profile?.id});if(error)throw error},onSuccess:()=>qc.invalidateQueries({queryKey:['products']})})
  const filtered=data.filter(p=>p.name.toLowerCase().includes(search.toLowerCase()))
  return <Page title="Products & stock" action={profile?.role==='owner'?<button className="primary" onClick={()=>setShow(true)}><Plus/> Add product</button>:undefined}>
    <div className="toolbar"><label className="search"><Search/><input value={search} onChange={e=>setSearch(e.target.value)} placeholder="Search products"/></label></div>
    {isLoading?<State text="Loading stock…"/>:error?<State text="Could not load products."/>:filtered.length===0?<State text="No products yet. Add your first product."/>:<div className="product-grid">{filtered.map(p=><article className="product-card" key={p.id}><div><span className="unit">{p.units?.label??'Unit'}</span><h3>{p.name}</h3></div><strong className="price">GHS {Number(p.sale_price).toFixed(2)}</strong><div className={`stock ${p.stock_qty<=0?'red':p.stock_qty<=p.low_stock_at?'amber':'green'}`}>{Number(p.stock_qty).toFixed(p.units?.is_fractional?3:0)} in stock</div><button onClick={()=>{const raw=prompt('Quantity received');const qty=Number(raw);if(qty>0)receive.mutate({id:p.id,qty})}}>Receive stock</button></article>)}</div>}
    {show&&<Modal title="Add product" close={()=>setShow(false)}><form onSubmit={(e:FormEvent<HTMLFormElement>)=>{e.preventDefault();add.mutate(new FormData(e.currentTarget))}}><label>Name<input name="name" required/></label><label>Sale price<input name="price" type="number" min="0" step="0.01" required/></label><label>Low-stock alert<input name="low" type="number" min="0" step="0.001" defaultValue="0" required/></label><button className="primary" disabled={add.isPending}>Save product</button></form></Modal>}
  </Page>
}
export function Page({title,action,children}:{title:string;action?:React.ReactNode;children:React.ReactNode}){return <div className="page"><header className="page-header"><div><p className="eyebrow">DEPOT</p><h1>{title}</h1></div>{action}</header>{children}</div>}
export function State({text}:{text:string}){return <div className="empty">{text}</div>}
export function Modal({title,close,children}:{title:string;close:()=>void;children:React.ReactNode}){return <div className="modal-backdrop" onMouseDown={close}><section className="modal" onMouseDown={e=>e.stopPropagation()}><header><h2>{title}</h2><button onClick={close}>×</button></header>{children}</section></div>}
