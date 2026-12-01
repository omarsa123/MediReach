import { useEffect, useMemo, useState } from 'react';
import { Building2, ExternalLink, Info, Search, X } from 'lucide-react';
import Modal from '../../components/common/Modal';
import { getAllOrganizations } from '../../services/adminService';

const ORG_TYPE_LABELS = {
  Hospital: 'Hospital',
  Clinic: 'Clinic',
  Lab: 'Lab',
  PhysiotherapyCenter: 'Physio Center',
};

export default function Organizations({ initialType = '', initialStatus = '' }) {
  const [orgs, setOrgs] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [search, setSearch] = useState('');
  const [typeFilter, setTypeFilter] = useState(initialType);
  const [statusFilter, setStatusFilter] = useState(initialStatus);
  const [selectedOrg, setSelectedOrg] = useState(null);

  useEffect(() => {
    let active = true;
    getAllOrganizations()
      .then((data) => {
        if (active) {
          setOrgs(Array.isArray(data) ? data : []);
          setError('');
        }
      })
      .catch((err) => {
        if (active) setError(err.message || 'Failed to load organizations.');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => { active = false; };
  }, []);

  const filteredOrgs = useMemo(() => {
    const query = search.trim().toLowerCase();
    return orgs.filter((org) => {
      if (typeFilter && org.organizerType !== typeFilter) return false;
      if (statusFilter && org.verificationStatus !== statusFilter) return false;
      if (!query) return true;
      return [
        org.organizationName,
        org.organizerType,
        ORG_TYPE_LABELS[org.organizerType],
        org.email,
        org.phone,
        org.address,
      ]
        .filter(Boolean)
        .some((val) => String(val).toLowerCase().includes(query));
    });
  }, [orgs, search, typeFilter, statusFilter]);

  const hasFilters = Boolean(search.trim() || typeFilter || statusFilter);
  const clearFilters = () => {
    setSearch('');
    setTypeFilter('');
    setStatusFilter('');
  };

  if (loading) return <div className="empty-state">Loading...</div>;

  return (
    <>
      <div className="page-header">
        <div className="header-titles">
          <h1>Organizations</h1>
          <p>All hospitals, clinics, labs and physiotherapy centers.</p>
        </div>
      </div>

      <div className="chart-card org-filter-card">
        <div className="org-filter-bar">
          <div className="org-search-wrap">
            <Search size={16} className="org-search-icon" />
            <input
              aria-label="Search organizations"
              className="org-search-input"
              placeholder="Search by name, email, phone or address"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
          </div>
          <select
            aria-label="Filter by organization type"
            className="org-filter-select"
            value={typeFilter}
            onChange={(e) => setTypeFilter(e.target.value)}
          >
            <option value="">All types</option>
            <option value="Hospital">Hospital</option>
            <option value="Clinic">Clinic</option>
            <option value="Lab">Lab</option>
            <option value="PhysiotherapyCenter">Physio Center</option>
          </select>
          <select
            aria-label="Filter by verification status"
            className="org-filter-select"
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
          >
            <option value="">All statuses</option>
            <option value="Approved">Approved</option>
            <option value="Pending">Pending</option>
            <option value="Rejected">Rejected</option>
          </select>
          {hasFilters && (
            <button type="button" className="action-btn" onClick={clearFilters}>
              <X size={14} /> Clear
            </button>
          )}
        </div>
        <div className="org-filter-summary">
          Showing {filteredOrgs.length} of {orgs.length} organizations
        </div>
      </div>

      {error && <div className="alert error">{error}</div>}
      <div className="chart-card">
        <table className="data-table">
          <thead>
            <tr>
              <th>Name</th>
              <th>Type</th>
              <th>Email</th>
              <th>Address</th>
              <th>Verification</th>
            </tr>
          </thead>
          <tbody>
            {filteredOrgs.length === 0 ? (
              <tr><td colSpan="5" className="empty-state">No organizations match these filters.</td></tr>
            ) : (
              filteredOrgs.map((org) => (
                <tr
                  key={org.userId}
                  className="org-row-clickable"
                  tabIndex={0}
                  onClick={() => setSelectedOrg(org)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.preventDefault();
                      setSelectedOrg(org);
                    }
                  }}
                >
                  <td className="td-bold">{org.organizationName}</td>
                  <td>{ORG_TYPE_LABELS[org.organizerType] || org.organizerType}</td>
                  <td>{org.email}</td>
                  <td>{org.address}</td>
                  <td>
                    <span className={`status-badge ${org.verificationStatus === 'Approved' ? 'status-active' : 'status-suspended'}`}>
                      {org.verificationStatus}
                    </span>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <Modal
        isOpen={Boolean(selectedOrg)}
        title={selectedOrg?.organizationName || 'Organization Details'}
        onClose={() => setSelectedOrg(null)}
        footer={
          <button type="button" className="action-btn" onClick={() => setSelectedOrg(null)}>
            Close
          </button>
        }
      >
        {selectedOrg && (
          <div className="org-detail-modal">
            <div className="org-detail-header">
              <div className="org-detail-badge">
                <Building2 size={16} />
                <span>{ORG_TYPE_LABELS[selectedOrg.organizerType] || selectedOrg.organizerType}</span>
              </div>
              <span className={`status-badge ${selectedOrg.verificationStatus === 'Approved' ? 'status-active' : 'status-suspended'}`}>
                {selectedOrg.verificationStatus}
              </span>
            </div>

            <dl className="org-detail-grid">
              <div>
                <dt>Email</dt>
                <dd>{selectedOrg.email || '—'}</dd>
              </div>
              <div>
                <dt>Phone</dt>
                <dd>{selectedOrg.phone || '—'}</dd>
              </div>
              <div>
                <dt>Account Status</dt>
                <dd>{selectedOrg.status || '—'}</dd>
              </div>
              <div>
                <dt>Address</dt>
                <dd>{selectedOrg.address || '—'}</dd>
              </div>
              {selectedOrg.licenseDocumentUrl && (
                <div>
                  <dt>License</dt>
                  <dd>
                    <a
                      href={selectedOrg.licenseDocumentUrl}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="org-license-link"
                    >
                      View license document <ExternalLink size={13} />
                    </a>
                  </dd>
                </div>
              )}
            </dl>

            <div className="org-providers-section">
              <h4>Assigned Providers</h4>
              <div className="org-providers-notice">
                <Info size={16} />
                <span>
                  Organization providers cannot be displayed yet because the backend has no admin endpoint returning providers assigned to a specific organization.
                </span>
              </div>
            </div>
          </div>
        )}
      </Modal>
    </>
  );
}