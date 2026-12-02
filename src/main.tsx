import React from 'react'
import ReactDOM from 'react-dom/client'
import App from './App'
import PublicSite from './PublicSite'
import './index.css'

const adminPath = `${import.meta.env.BASE_URL}admin`
const isAdmin = window.location.pathname === adminPath || window.location.pathname.startsWith(`${adminPath}/`)
ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>{isAdmin ? <App /> : <PublicSite />}</React.StrictMode>
)
