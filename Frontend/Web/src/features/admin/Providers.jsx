import { useEffect, useState } from 'react';
import { CheckCircle, XCircle } from 'lucide-react';
import { getPendingProviders, verifyProviderStatus } from '../../services/adminService';

export default function Providers({ onChanged }) {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState(null);
  const [feedback, setFeedback] = useState({ type: '', message: '' });

  useEffect(() => {
    let active = true;
    getPendingProviders()
      .then((data) => {
        if (active) {
          setItems(data || []);
          setFeedback({ type: '', message: '' });
        }
      })
      .catch((e) => {
        if (active) setFeedback({ type: 'error', message: e.message || 'Failed to load pending providers.' });
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => { active = false; };
  }, []);

  const decide = async (provider, status) => {
    setBusyId(provider.userId);
    setFeedback({ type: '', message: '' });
    try {
      await verifyProviderStatus(provider.userId, status);
      const data = await getPendingProviders();
      setItems(data || []);
      onChanged?.();
      setFeedback({
        type: 'success',
        message: `${provider.name || 'Provider'} has been ${status.toLowerCase()}.`,
      });
    } catch (e) {
      setFeedback({ type: 'error', message: e.message || 'Failed to update provider status.' });
    } finally {
      setBusyId(null);
    }
  };

  return (
    <>
      <div className="page-header">
        <div className="header-titles">
          <h1>Provider verification</h1>
          <p>Review healthcare professionals awaiting approval.</p>
        </div>
      </div>

      {feedback.message && (
        <div className={`admin-alert ${feedback.type}`}>{feedback.message}</div>
      )}

      <div className="chart-card">
        <table className="data-table">
          <thead>
            <tr>
              <th>Name</th>
              <th>Type</th>
              <th>Specialization</th>
              <th>License</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan="5">Loading…</td></tr>
            ) : items.length ? (
              items.map((p) => (
                <tr key={p.userId}>
                  <td>{p.name}<br /><small>{p.email}</small></td>
                  <td>{p.providerType}</td>
                  <td>{p.specialization}</td>
                  <td>{p.licenseNumber}</td>
                  <td className="action-buttons">
                    <button
                      type="button"
                      disabled={busyId === p.userId}
                      className="action-btn btn-accept"
                      onClick={() => decide(p, 'Approved')}
                    >
                      <CheckCircle size={14} /> Approve
                    </button>
                    <button
                      type="button"
                      disabled={busyId === p.userId}
                      className="action-btn btn-reject"
                      onClick={() => decide(p, 'Rejected')}
                    >
                      <XCircle size={14} /> Reject
                    </button>
                  </td>
                </tr>
              ))
            ) : (
              <tr><td colSpan="5" className="empty-state">No pending providers.</td></tr>
            )}
          </tbody>
        </table>
      </div>
    </>
  );
}
