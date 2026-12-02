import React from 'react'
import ReactDOM from 'react-dom/client'
import App from './App'
import PublicSite from './PublicSite'
import './index.css'

const isAdmin = window.location.pathname === '/admin' || window.location.pathname.startsWith('/admin/')
ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>{isAdmin ? <App /> : <PublicSite />}</React.StrictMode>
)
