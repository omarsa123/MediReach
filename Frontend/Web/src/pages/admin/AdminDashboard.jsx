import { useEffect, useState } from 'react';
import { LayoutDashboard, ShieldCheck, Users, Building2, Stethoscope, UserPlus, LogOut } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../../hooks/useAuth';
import { getAdminStats } from '../../services/adminService';
import Overview from '../../features/admin/Overview';
import UsersPage from '../../features/admin/Users';
import Organizations from '../../features/admin/Organizations';
import Verifications from '../../features/admin/Verifications';
import Providers from '../../features/admin/Providers';
import RegisterAccount from '../../features/admin/RegisterAccount';
import '../../features/admin/AdminDashboard.css';

const tabs = [
  ['overview', 'Overview', LayoutDashboard],
  ['verifications', 'Organization requests', ShieldCheck],
  ['providers', 'Provider requests', Stethoscope],
  ['organizations', 'Organizations', Building2],
  ['users', 'Users', Users],
  ['register', 'Register account', UserPlus],
];
export default function AdminDashboard({ initialTab = 'overview' }) {
  const [tab, setTab] = useState(initialTab);
  const [stats, setStats] = useState({});
  const [error, setError] = useState('');
  const [orgFilter, setOrgFilter] = useState({ type: '', status: '', key: 0 });
  const [usersFilter, setUsersFilter] = useState({ role: '', key: 0 });
  const navigate = useNavigate();
  const { logout: clearAuth } = useAuth();
  const refresh = async () => { try { setStats(await getAdminStats()); setError(''); } catch (e) { setError(e.message); } };
  useEffect(() => {
    let active = true;
    getAdminStats()
      .then((data) => { if (active) { setStats(data); setError(''); } })
      .catch((e) => { if (active) setError(e.message); });
    return () => { active = false; };
  }, []);
  const handleOverviewSelect = (target) => {
    if (!target) return;
    if (target.tab === 'organizations') {
      setOrgFilter((prev) => ({ type: target.type || '', status: target.status || '', key: prev.key + 1 }));
      setTab('organizations');
      return;
    }
    if (target.tab === 'users') {
      setUsersFilter((prev) => ({ role: target.role || '', key: prev.key + 1 }));
      setTab('users');
    }
  };
  const handleTabClick = (key) => {
    if (key === 'organizations') {
      setOrgFilter((prev) => ({ type: '', status: '', key: prev.key + 1 }));
    } else if (key === 'users') {
      setUsersFilter((prev) => ({ role: '', key: prev.key + 1 }));
    }
    setTab(key);
  };
  const logout = () => { clearAuth(); navigate('/login', { replace: true }); };
  return <div className="admin-layout">
    <aside className="admin-sidebar">
      <div className="sidebar-brand"><div className="brand-logo-mini"><ShieldCheck color="white" /></div><div><h2>MedReach</h2><p>ADMIN PORTAL</p></div></div>
      <nav className="sidebar-nav">{tabs.map(([key, label, Icon]) => <button key={key} className={`nav-item ${tab === key ? 'active' : ''}`} onClick={() => handleTabClick(key)}><Icon size={19}/><span>{label}</span></button>)}</nav>
      <div className="sidebar-footer"><button className="logout-btn" onClick={logout}><LogOut size={18}/> Log out</button></div>
    </aside>
    <main className="admin-main">
      <header className="top-navbar"><span className="portal-title">{tabs.find(x => x[0] === tab)?.[1]}</span><span className="user-role">Administrator</span></header>
      <div className="dashboard-content">
        {error && <div className="alert error">{error}</div>}
        {tab === 'overview' && <Overview stats={stats} onSelectCard={handleOverviewSelect} />}
        {tab === 'users' && <UsersPage key={usersFilter.key} initialRole={usersFilter.role} />}
        {tab === 'organizations' && <Organizations key={orgFilter.key} initialType={orgFilter.type} initialStatus={orgFilter.status} />}
        {tab === 'verifications' && <Verifications onChanged={refresh} />}
        {tab === 'providers' && <Providers onChanged={refresh} />}
        {tab === 'register' && <RegisterAccount onChanged={refresh} />}
      </div>
    </main>
  </div>;
}
