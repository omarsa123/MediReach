import { useState, useEffect } from 'react';
import { CheckCircle, XCircle } from 'lucide-react';
import { getPendingOrganizations, verifyOrganizationStatus } from '../../services/adminService';

export default function Verifications({ onChanged }) {
  const [pendingOrgs, setPendingOrgs] = useState([]);
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState(null);
  const [feedback, setFeedback] = useState({ type: '', message: '' });

  const refreshList = async () => {
    const data = await getPendingOrganizations();
    setPendingOrgs(data || []);
  };

  useEffect(() => {
    let active = true;
    getPendingOrganizations()
      .then((data) => {
        if (active) {
          setPendingOrgs(data || []);
          setFeedback({ type: '', message: '' });
        }
      })
      .catch((err) => {
        if (active) {
          setFeedback({ type: 'error', message: err.message || 'Failed to load verification requests.' });
        }
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => { active = false; };
  }, []);

  const handleVerify = async (org, status) => {
    setBusyId(org.userId);
    setFeedback({ type: '', message: '' });
    try {
      await verifyOrganizationStatus(org.userId, status);
      await refreshList();
      onChanged?.();
      setFeedback({
        type: 'success',
        message: `${org.organizationName || 'Organization'} has been ${status.toLowerCase()}.`,
      });
    } catch (error) {
      setFeedback({
        type: 'error',
        message: error.message || 'Failed to update organization status.',
      });
    } finally {
      setBusyId(null);
    }
  };

  if (loading) return <div className="empty-state">Loading...</div>;

  return (
    <>
      <div className="page-header">
        <div className="header-titles">
          <h1>Verification Requests</h1>
          <p>Review and approve new healthcare organizations.</p>
        </div>
      </div>

      {feedback.message && (
        <div className={`admin-alert ${feedback.type}`}>{feedback.message}</div>
      )}
      <div className="chart-card">
        <table className="data-table">
          <thead>
            <tr>
              <th>Organization Name</th>
              <th>Type</th>
              <th>Address</th>
              <th>License</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {pendingOrgs.length === 0 ? (
              <tr><td colSpan="5" className="empty-state">No pending requests.</td></tr>
            ) : (
              pendingOrgs.map((org) => (
                <tr key={org.userId}>
                  <td className="td-bold">{org.organizationName}</td>
                  <td>{org.organizerType}</td>
                  <td>{org.address}</td>
                  <td>
                    <a href={org.licenseDocumentUrl} target="_blank" rel="noreferrer" className="doc-link">
                      View Document
                    </a>
                  </td>
                  <td className="action-buttons">
                    <button
                      type="button"
                      disabled={busyId === org.userId}
                      onClick={() => handleVerify(org, 'Approved')}
                      className="action-btn btn-accept"
                    >
                      <CheckCircle size={14} /> Accept
                    </button>
                    <button
                      type="button"
                      disabled={busyId === org.userId}
                      onClick={() => handleVerify(org, 'Rejected')}
                      className="action-btn btn-reject"
                    >
                      <XCircle size={14} /> Reject
                    </button>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </>
  );
}