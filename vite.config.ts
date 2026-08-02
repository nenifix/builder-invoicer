import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import { VitePWA } from 'vite-plugin-pwa'

export default defineConfig({
  plugins: [react(), VitePWA({
    registerType: 'autoUpdate',
    includeAssets: ['depot.svg'],
    manifest: {
      name: 'DEPOT Yard POS', short_name: 'DEPOT', description: 'Sand-yard point of sale and credit ledger',
      theme_color: '#1a1d21', background_color: '#f5f6f4', display: 'standalone', start_url: '/pos',
      icons: [{ src: '/depot.svg', sizes: 'any', type: 'image/svg+xml', purpose: 'any maskable' }]
    },
    workbox: { navigateFallback: '/index.html' }
  })]
})
