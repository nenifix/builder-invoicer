export type Role = 'owner' | 'cashier'
export interface Profile { id: string; full_name: string; role: Role }
export interface Product { id: string; name: string; sale_price: number; stock_qty: number; low_stock_at: number; active: boolean; units: { code: string; label: string; is_fractional: boolean } | null }
export interface Customer { id: string; name: string; phone: string | null; credit_limit: number; balance?: number }
export interface Order { id: string; order_number: string; total: number; amount_paid: number; balance: number; status: 'open' | 'fully_paid' | 'cancelled'; created_at: string; customers: { name: string } | null }
